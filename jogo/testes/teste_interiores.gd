extends "res://testes/caso.gd"
## Cada interior: pontos do contrato existem, no chão, dentro da sala, com espaço livre e alcançáveis a pé desde a Entrada.

const PONTOS := {
	"casa": ["cama", "geladeira", "fogao", "guarda_roupa", "tv", "chuveiro", "mesa"],
	"academia": ["supino", "esteira", "agachamento", "saco", "tatame", "recepcao"],
	"batalhao": ["vestiario", "armaria", "prelecao", "escala", "comando", "rancho", "saida_patio", "cadeia"],
	"delegacia": ["balcao", "entrega_preso", "cela"],
	"padaria": ["balcao", "mesa_1", "mesa_2", "caixa"],
	"bar": ["balcao", "sinuca", "mesa_1", "mesa_2"],
	"mercado": ["caixa", "prateleiras"],
	"hospital": ["recepcao", "leito"],
	"farmacia": ["balcao", "caixa", "gondolas", "gerente"],
}
const PASSO := 0.2
const MUNDO := 1


func teste_pontos_e_caminhos() -> void:
	var altura := -500.0
	for id: String in PONTOS:
		var cena: Node3D = load("res://interiores/%s.tscn" % id).instantiate()
		cena.position.y = altura
		add_child(cena)
		await quadros(3)
		var espaco := cena.get_world_3d().direct_space_state
		var entrada: Marker3D = cena.get_node("Entrada")
		_conferir_ponto(espaco, id, entrada)
		conferir(cena.get_node("Porta").global_position.distance_to(entrada.global_position) < 2.0, id + ": entrada longe da porta")
		var alcance := _alcancavel(espaco, entrada.global_position)
		for nome: String in PONTOS[id]:
			var m: Marker3D = cena.get_node_or_null("Pontos/" + nome)
			conferir(m != null, "%s: falta o ponto %s" % [id, nome])
			if m == null:
				continue
			_conferir_ponto(espaco, id, m)
			conferir(_perto_de(alcance, m.global_position), "%s/%s: não dá para chegar andando" % [id, nome])
			# olhando para algo: um raio à altura da mão bate em até 1,9 m
			var o := m.global_position + Vector3.UP * 0.75
			var bate := false
			for y: float in [-0.45, -0.2, 0.0, 0.4, 0.65]:
				var q := PhysicsRayQueryParameters3D.create(o + Vector3.UP * y, o + Vector3.UP * y - m.global_basis.z * 1.9, MUNDO)
				bate = bate or not espaco.intersect_ray(q).is_empty()
			if nome not in ["tatame", "tv", "saida_patio"]:
				conferir(bate, "%s/%s: não olha para objeto nenhum" % [id, nome])
		for m: Marker3D in cena.get_node("Pontos").get_children():
			if m.name not in PONTOS[id] and not m.name.ends_with("_uso"):
				_conferir_ponto(espaco, id, m)
		if id == "academia": # o jogador leva estas barras na mão durante o treino
			for nome: String in ["barra_supino", "barra_agachamento"]:
				conferir(cena.get_node_or_null("Modelo/" + nome) is MeshInstance3D, "academia: falta " + nome)
		if id == "casa":
			var folhinha: Label3D = cena.get("_folhinha")
			var linhas := folhinha.text.split("\n")
			igual(linhas[2].find("1") / 3, linhas[1].find("T") / 3, "folhinha: 1º de janeiro de 2030 é terça")
			igual(folhinha.autowrap_trim_flags, 0, "folhinha: sem cortar os espaços do começo da linha")
		cena.queue_free()
		await quadros(2)


func teste_entrar_e_sair() -> void:
	await iniciar_partida()
	var ambiente := get_viewport().find_world_3d().environment
	for id: String in PONTOS:
		Mundo.entrar_interior(id)
		await quadros(20)
		igual(Mundo.interior_atual, id, "entrou")
		conferir(absf(Jogo.jogador.global_position.y + 500.0) < 0.3, id + ": jogador fora do chão")
		conferir(get_viewport().find_world_3d().environment.has_meta("interior"), id + ": ambiente do interior")
		if id == "delegacia": # troca direta entre dois interiores não pode perder o ambiente da rua
			continue
		var porta: Node = Jogo.principal.interior.get_children().back().get_node("Porta")
		conferir(porta.pode_interagir(Jogo.jogador), id + ": porta")
		porta.interagir(Jogo.jogador)
		await quadros(3)
		igual(Mundo.interior_atual, "", "saiu de " + id)
		var agora := get_viewport().find_world_3d().environment
		conferir(agora == null or not agora.has_meta("interior"), id + ": devolveu o ambiente da rua")
	conferir(ambiente != null, "havia ambiente")


func _forma(raio: float) -> CapsuleShape3D:
	var c := CapsuleShape3D.new()
	c.radius = raio
	c.height = 1.75
	return c


func _livre(espaco: PhysicsDirectSpaceState3D, pos: Vector3, raio := 0.27) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _forma(raio)
	q.collision_mask = MUNDO
	q.transform.origin = pos + Vector3.UP * 0.93
	return espaco.intersect_shape(q, 1).is_empty()


func _conferir_ponto(espaco: PhysicsDirectSpaceState3D, id: String, m: Marker3D) -> void:
	var p := m.global_position
	var chao := espaco.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.5, p + Vector3.DOWN * 0.5, MUNDO))
	conferir(not chao.is_empty() and absf(chao.position.y - p.y) < 0.03, "%s/%s: não está sobre o chão" % [id, m.name])
	var teto := espaco.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.5, p + Vector3.UP * 5.0, MUNDO))
	conferir(not teto.is_empty(), "%s/%s: fora da sala (sem teto)" % [id, m.name])
	conferir(_livre(espaco, p), "%s/%s: sem espaço livre" % [id, m.name])


## Enche a planta a partir da entrada, em passos de 20 cm.
func _alcancavel(espaco: PhysicsDirectSpaceState3D, origem: Vector3) -> Array[Vector3]:
	var vistos := {Vector2i.ZERO: true}
	var fila: Array[Vector2i] = [Vector2i.ZERO]
	var r: Array[Vector3] = []
	while not fila.is_empty() and r.size() < 20000:
		var c: Vector2i = fila.pop_back()
		var p := origem + Vector3(c.x, 0, c.y) * PASSO
		r.append(p)
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var v := c + d
			if not vistos.has(v):
				vistos[v] = true
				if _livre(espaco, origem + Vector3(v.x, 0, v.y) * PASSO):
					fila.append(v)
	return r


func _perto_de(lugares: Array[Vector3], p: Vector3) -> bool:
	return lugares.any(func(l: Vector3) -> bool: return l.distance_to(p) < PASSO * 1.5)
