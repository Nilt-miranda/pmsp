extends "res://testes/caso.gd"

const Planta := preload("res://mundo/planta.gd")
const Quadras := preload("res://mundo/quadras.gd")
const Mobiliario := preload("res://mundo/mobiliario.gd")
const Lugares := preload("res://mundo/lugares.gd")
const CHAPA_PARE := Vector3(0.36, 0.36, 0.0105) ## Meia medida; no modelo o meio dela fica a 2,45 m do chão e 4,55 cm à frente do poste.


## Só a rua e o jogador, sem depender dos outros sistemas.
func _rua() -> void:
	var p: Node = load("res://cenas/principal.tscn").instantiate()
	add_child(p)
	await p.montar_partida(true)
	Jogo.estado = Jogo.Estado.JOGANDO
	Mundo.sair_interior()
	await quadros(3)


func _raio(pos: Vector3, altura := 40.0) -> Dictionary:
	var e: PhysicsDirectSpaceState3D = Jogo.principal.get_world_3d().direct_space_state
	return e.intersect_ray(PhysicsRayQueryParameters3D.create(pos + Vector3.UP * altura, pos + Vector3.DOWN * 5.0, 1))


func teste_malha_do_mapa() -> void:
	for lista in [Planta.ns().map(func(r): return r.x), Planta.lo().map(func(r): return r.z)]:
		igual(lista, [-240.0, -120.0, 0.0, 120.0, 240.0], "o asfalto pintado por shader supõe eixos a cada 120 m")


func teste_piso() -> void:
	await _rua()
	for p in [Vector3(0, 0, 60), Vector3(-120, 0, -60), Vector3(240, 0, 240), Vector3(92, 0, -34), Vector3(92, 0, -9.5)]:
		var r := _raio(p)
		conferir(not r.is_empty() and absf(r.position.y) < 0.03, "piso em y=0 em %s: %s" % [p, r.get("position", "nada")])
	igual(_raio(Vector3(-96, 0, 62), 1.8).collider.get_meta("chao", ""), "grama", "piso da praça")
	igual(_raio(Vector3(-60, 0, 100), 1.8).collider.get_meta("chao", ""), "asfalto", "caminho da praça")
	igual([Vector3(-96, 0.15, 62), Vector3(-60, 0.17, 100), Vector3(0, 0, 60)].map(func(p): return Mundo.tipo_piso(p)), ["grama", "calcada", "asfalto"], "tipo de piso")
	for id in Dados.mapa().lugares:
		var l := Dados.lugar(id)
		var p := Dados.vetor(l.porta) + Dados.vetor(l.frente) * 1.2
		var r := _raio(p, 1.8)
		conferir(not r.is_empty() and absf(r.position.y - 0.15) < 0.05, "calçada livre na porta de " + id)


func teste_portas() -> void:
	await _rua()
	for id in Dados.mapa().lugares:
		if not Dados.lugar(id).interior:
			continue
		Mundo.entrar_interior(id)
		await quadros(2)
		igual(Mundo.interior_atual, id, "entrou")
		Mundo.sair_interior()
		await quadros(20)
		var porta := Dados.vetor(Dados.lugar(id).porta)
		conferir(Jogo.jogador.global_position.distance_to(porta) < 2.5, "saiu na porta de " + id)
		var achou := get_tree().get_nodes_in_group("interativo").any(func(n):
			return Jogo.principal.exterior.is_ancestor_of(n) and n.global_position.distance_to(porta) < 1.6 and n.pode_interagir(Jogo.jogador))
		conferir(achou, "porta de fora interage: " + id)


func teste_malha_pedestres() -> void:
	await _rua()
	var m: Dictionary = Mundo.malha_pedestres()
	conferir(m.pontos.size() > 300, "pontos suficientes")
	var vistos := {0: true}
	var fila := [0]
	while not fila.is_empty():
		var a: int = fila.pop_back()
		for b in m.ligacoes[a]:
			if not vistos.has(b):
				vistos[b] = true
				fila.append(b)
	igual(vistos.size(), m.pontos.size(), "malha toda ligada")
	conferir(m.travessia.size() >= 48, "faixas de pedestre")
	var ruins := []
	for p in m.pontos:
		var r := _raio(p, 1.9)
		if r.is_empty() or absf(r.position.y - p.y) > 0.3:
			ruins.append("%s -> %s" % [p, r.get("position", "nada")])
	conferir(ruins.is_empty(), "%d pontos fora do piso: %s" % [ruins.size(), ruins.slice(0, 6)])
	var e: PhysicsDirectSpaceState3D = Jogo.principal.get_world_3d().direct_space_state
	var presos := []
	for a in m.pontos.size():
		for b in m.ligacoes[a]:
			if a < b:
				var h := e.intersect_ray(PhysicsRayQueryParameters3D.create(m.pontos[a] + Vector3.UP, m.pontos[b] + Vector3.UP, 1))
				if not h.is_empty():
					presos.append("%s-%s em %s" % [m.pontos[a], m.pontos[b], h.position])
	conferir(presos.is_empty(), "%d trechos bloqueados: %s" % [presos.size(), presos.slice(0, 6)])
	var rota: PackedVector3Array = Mundo.rota_a_pe(Vector3(-180, 0, 116), Vector3(180, 0, 180))
	conferir(rota.size() > 5, "rota a pé até a comunidade")


func teste_semaforo() -> void:
	igual(Mundo.sinal(Vector2i(0, 0), true), "", "cruzamento sem semáforo")
	conferir(Mundo.sinal_aberto(Vector2i(0, 0), true), "sem semáforo é livre")
	var vistos := {}
	for i in 80:
		var a: String = Mundo.sinal(Vector2i(2, 2), true)
		var b: String = Mundo.sinal(Vector2i(2, 2), false)
		conferir(a == "vermelho" or b == "vermelho", "nunca abre para os dois lados")
		vistos[a] = true
		Mundo._tempo_sinais += 0.5
	igual(vistos.size(), 3, "passa por verde, amarelo e vermelho")


func teste_bairro_mudou() -> void:
	await _rua()
	var vistos := []
	var f := func(id): vistos.append(id)
	Eventos.bairro_mudou.connect(f)
	Mundo.bairro_atual = ""
	await quadros(40)
	Jogo.jogador.teleportar(Transform3D(Basis.IDENTITY, Vector3(130, 0.3, -9.5)))
	await quadros(40)
	Eventos.bairro_mudou.disconnect(f)
	igual(vistos, ["jardim_palmeiras", "centro"], "avisos de bairro")


## Nenhuma chapa (nome de rua, letreiro de loja, PARE) encosta em poste, em outra peça da rua ou em outra chapa.
func teste_placas_sem_atravessar() -> void:
	var quadras := Quadras.new()
	quadras.planejar()
	var mob := Mobiliario.new()
	mob.planejar(quadras)
	var kit: RefCounted = quadras.kit
	var pecas: Array[Dictionary] = []
	var chapas: Array[Dictionary] = [] ## {nome, t, meia, cruz}
	var postes := {}
	for chave: String in kit._lotes:
		var peca := chave.get_slice("|", 0)
		for item: Array in kit._lotes[chave]:
			for malha: String in [peca, peca + "_folhas"]:
				if kit._malhas.has(malha):
					pecas.append({"nome": malha, "t": item[0], "caixa": (item[0] as Transform3D) * (kit._malhas[malha] as Mesh).get_aabb()})
			if peca == "pare":
				chapas.append({"nome": "PARE", "t": (item[0] as Transform3D) * Transform3D(Basis.IDENTITY, Vector3(0, 2.45, 0.0455)), "meia": CHAPA_PARE})
			elif peca == "poste_placa":
				postes[item[0].origin] = 0
	var por_cruz := {}
	for p: Dictionary in mob._placas:
		var c := {"nome": "rua" if p.has("cruz") else "letreiro", "t": p.t, "meia": Vector3(p.l / 2.0, p.a / 2.0, Mobiliario.PLACA_MEIA_ESPESSURA)}
		chapas.append(c)
		if p.has("cruz"):
			if not por_cruz.has(p.cruz):
				por_cruz[p.cruz] = {}
			por_cruz[p.cruz][p.celula] = true
			for o: Vector3 in postes:
				if Vector2(o.x - p.t.origin.x, o.z - p.t.origin.z).length() < 0.6:
					postes[o] += 1
	var com_letreiro: Array = mob._placas.filter(func(p: Dictionary) -> bool: return not p.has("cruz")).map(func(p: Dictionary) -> Vector3: return p.t.origin)
	var esperados: Array = quadras.letreiros.filter(func(l: Dictionary) -> bool: return l.origem != Quadras.Origem.SAIU).map(func(l: Dictionary) -> Vector3: return l.t.origin)
	com_letreiro.sort()
	esperados.sort()
	igual(com_letreiro, esperados, "toda loja e todo galpão com letreiro")
	conferir(com_letreiro.any(func(o: Vector3) -> bool: return o.x > 246.0) and com_letreiro.any(func(o: Vector3) -> bool: return o.z > 246.0), "letreiros também do lado de fora do distrito")
	igual(por_cruz.size(), 25, "cruzamentos com placa de rua")
	conferir(por_cruz.values().all(func(nomes: Dictionary) -> bool: return nomes.size() == 2), "cada cruzamento anuncia as duas ruas")
	conferir(postes.values().all(func(n: int) -> bool: return n == 2), "cada poste segura duas chapas: %s" % [postes])
	var faces := {}
	var ruins: Array[String] = []
	for i in chapas.size():
		var a := chapas[i]
		var caixa: AABB = _caixa(a)
		for k in range(i + 1, chapas.size()):
			if caixa.intersects(_caixa(chapas[k])) and _tocam(a, _triangulos(chapas[k])):
				ruins.append("%s em %s com %s" % [a.nome, a.t.origin, chapas[k].nome])
		for p in pecas:
			if not caixa.intersects(p.caixa):
				continue
			if not faces.has(p.nome):
				faces[p.nome] = (kit._malhas[p.nome] as Mesh).get_faces()
			var pontos: PackedVector3Array = (p.t as Transform3D) * (faces[p.nome] as PackedVector3Array)
			if a.nome == "PARE" and p.nome == "pare" and (p.t.origin as Vector3).distance_to(a.t.origin) < 2.5:
				continue # A chapa faz parte do próprio modelo.
			if _tocam(a, pontos):
				ruins.append("%s em %s com %s" % [a.nome, a.t.origin, p.nome])
	conferir(ruins.is_empty(), "%d de %d chapas atravessadas: %s" % [ruins.size(), chapas.size(), ruins.slice(0, 12)])
	# A medida precisa enxergar o defeito antigo: a mesma chapa centrada no poste.
	var torta: Dictionary = chapas.filter(func(c: Dictionary) -> bool: return c.nome == "rua")[0].duplicate()
	var poste: Dictionary = pecas.filter(func(p: Dictionary) -> bool: return p.nome == "poste_placa" and p.t.origin.distance_to(torta.t.origin) < 3.2)[0]
	torta.t.origin = Vector3(poste.t.origin.x, torta.t.origin.y, poste.t.origin.z)
	conferir(_tocam(torta, (poste.t as Transform3D) * (faces.poste_placa as PackedVector3Array)), "a medida acusa chapa atravessada pelo poste")


func _caixa(c: Dictionary) -> AABB:
	return (c.t as Transform3D) * AABB(-c.meia, c.meia * 2.0)


## Os 12 triângulos da chapa, no mundo.
func _triangulos(c: Dictionary) -> PackedVector3Array:
	var caixa := BoxMesh.new()
	caixa.size = c.meia * 2.0
	return (c.t as Transform3D) * caixa.get_faces()


## Algum triângulo entra na chapa? 1 mm de folga, para encostar não contar.
func _tocam(c: Dictionary, triangulos: PackedVector3Array) -> bool:
	var meia: Vector3 = c.meia - Vector3.ONE * 0.001
	var pontos: PackedVector3Array = (c.t as Transform3D).affine_inverse() * triangulos
	for i in range(0, pontos.size(), 3):
		var tri := pontos.slice(i, i + 3)
		for eixo in 3:
			for lado: float in [1.0, -1.0]:
				var normal := Vector3.ZERO
				normal[eixo] = lado
				if not tri.is_empty():
					tri = Geometry3D.clip_polygon(tri, Plane(normal, meia[eixo]))
		if not tri.is_empty():
			return true
	return false


## Vagas e pontos dos lugares novos: quantidade, dentro do terreno, sem um carro em cima do outro.
func teste_lugares_contrato() -> void:
	igual(["posto", "estacionamento", "quadra", "farmacia", "bar"].map(func(id: String) -> int: return Mundo.vagas_do_lugar(id).size()), [4, 14, 0, 0, 0], "vagas")
	var nomes := {"posto": ["caixa", "bomba_1", "bomba_2", "entrada", "saida"], "estacionamento": ["guarita", "entrada"],
		"quadra": ["centro", "gol_a", "gol_b", "arquibancada", "portao"], "farmacia": ["porta"], "bar": []}
	for id: String in nomes:
		var pontos: Dictionary = Mundo.pontos_do_lugar(id)
		igual(pontos.keys(), nomes[id], "pontos de " + id)
		var t := Planta.terreno(id)
		for n: String in pontos:
			var p := Vector2(pontos[n].x, pontos[n].z)
			if n in ["entrada", "saida"] or id == "farmacia":
				conferir(not t.has_point(p) and t.grow(3.0).has_point(p), "%s de %s na calçada do lugar" % [n, id])
			else:
				conferir(t.has_point(p), "%s dentro de %s" % [n, id])
		var caixas: Array[Rect2] = []
		for v: Transform3D in Mundo.vagas_do_lugar(id):
			var de_lado := absf(v.basis.z.x) > 0.5
			var tamanho := Vector2(4.9, 2.1) if de_lado else Vector2(2.1, 4.9)
			var c := Rect2(Vector2(v.origin.x, v.origin.z) - tamanho / 2.0, tamanho)
			conferir(t.encloses(c), "vaga dentro do terreno de %s: %s" % [id, c])
			conferir(not caixas.any(func(o: Rect2) -> bool: return o.grow(0.25).intersects(c)), "vagas com folga em " + id)
			for n: String in pontos:
				conferir(not c.has_point(Vector2(pontos[n].x, pontos[n].z)), "%s de %s fora das vagas" % [n, id])
			caixas.append(c)


## Tudo que a cidade põe na rua, em texto: peça, posição e cor.
func _cidade() -> Dictionary:
	var q := Quadras.new()
	q.planejar()
	var m := Mobiliario.new()
	m.planejar(q)
	var s := {}
	for chave: String in q.kit._lotes:
		for l: Array in q.kit._lotes[chave]:
			s["%s %s %s" % [chave.get_slice("|", 0), l[0], l[1]]] = (l[0] as Transform3D).origin
	for p: Dictionary in m._placas:
		s["placa %s %s" % [p.t, p.celula]] = (p.t as Transform3D).origin
	return s


## Os lugares novos só trocam o que havia no terreno deles e logo ao lado; o resto do distrito continua igual.
func teste_cidade_em_volta_nao_muda() -> void:
	var com := _cidade()
	var lugares: Dictionary = Dados.mapa().lugares
	var guardados := {}
	for id in Lugares.NOVOS:
		guardados[id] = lugares[id]
		lugares.erase(id)
	var sem := _cidade()
	lugares.merge(guardados)
	var longe: Array[String] = []
	var trocas := 0
	for par: Array in [[com, sem], [sem, com]]:
		for chave: String in par[0]:
			if par[1].has(chave):
				continue
			trocas += 1
			var p: Vector3 = par[0][chave]
			if not Lugares.NOVOS.any(func(id: String) -> bool: return Planta.terreno(id).grow(12.0).has_point(Vector2(p.x, p.z))):
				longe.append(chave)
	conferir(longe.is_empty(), "%d mudanças longe dos lugares novos: %s" % [longe.size(), longe.slice(0, 5)])
	conferir(trocas > 10 and trocas < 60, "trocas só nos quatro terrenos: %d" % trocas)


## Por onde entra carro não há poste, árvore, lixeira nem ponto de ônibus, e a guia está baixa.
func teste_entradas_de_carro_livres() -> void:
	await _rua()
	for id: String in ["posto", "estacionamento"]:
		var pontos: Dictionary = Mundo.pontos_do_lugar(id)
		for n: String in pontos:
			if not n in ["entrada", "saida"]:
				continue
			var p: Vector3 = pontos[n]
			var chao := _raio(p, 1.8)
			conferir(not chao.is_empty() and absf(chao.position.y - p.y) < 0.03, "guia baixa em %s de %s: %s" % [n, id, chao.get("position", "nada")])
			# Do meio-fio para dentro, no sentido em que o carro cruza a calçada.
			var dentro := Vector3.FORWARD if n == "entrada" else Vector3.RIGHT
			var forma := BoxShape3D.new()
			forma.size = Vector3(5.0, 2.2, 6.0)
			var c := PhysicsShapeQueryParameters3D.new()
			c.shape = forma
			c.transform = Transform3D(Basis.looking_at(dentro), p + dentro * 2.0 + Vector3.UP * 1.5)
			c.collision_mask = 1
			var batidas: Array = Jogo.principal.get_world_3d().direct_space_state.intersect_shape(c)
			conferir(batidas.is_empty(), "%s de %s livre: %s" % [n, id, batidas.map(func(b: Dictionary) -> String: return b.collider.name)])


## Dentro dos lugares novos: piso no nível certo, vagas e pontos sem nada em cima, cerca que fecha e portão que passa.
func teste_lugares_por_dentro() -> void:
	await _rua()
	var e: PhysicsDirectSpaceState3D = Jogo.principal.get_world_3d().direct_space_state
	for id: String in Lugares.NOVOS:
		conferir(not Jogo.principal.exterior.find_children("lugar_%s_*" % id, "MultiMeshInstance3D", true, false).is_empty(), "modelo de " + id)
		var formas: Array[Array] = []
		var corpo := CapsuleShape3D.new()
		corpo.radius = 0.3
		corpo.height = 1.7
		var carro := BoxShape3D.new()
		carro.size = Vector3(2.0, 1.5, 4.8)
		var pontos: Dictionary = Mundo.pontos_do_lugar(id)
		for n: String in pontos:
			formas.append([n, corpo, Transform3D(Basis.IDENTITY, pontos[n] + Vector3.UP * 1.05)])
			var r := _raio(pontos[n], 1.8)
			conferir(not r.is_empty() and absf(r.position.y - pontos[n].y) < 0.04, "piso em %s de %s: %s" % [n, id, r.get("position", "nada")])
		for v: Transform3D in Mundo.vagas_do_lugar(id):
			formas.append(["vaga", carro, v.translated(Vector3.UP * 0.95)])
		for f in formas:
			var c := PhysicsShapeQueryParameters3D.new()
			c.shape = f[1]
			c.transform = f[2]
			c.collision_mask = 1
			conferir(e.intersect_shape(c).is_empty(), "%s de %s livre em %s" % [f[0], id, f[2].origin])
	var centro: Vector3 = Mundo.pontos_do_lugar("quadra").centro
	var fora := Vector3(centro.x, centro.y, 113.6)
	var passa := func(a: Vector3, b: Vector3) -> bool: return e.intersect_ray(PhysicsRayQueryParameters3D.create(a + Vector3.UP, b + Vector3.UP, 1)).is_empty()
	conferir(passa.call(fora, centro), "portão da quadra aberto")
	for d: Vector3 in [Vector3(-6, 0, 0), Vector3(6, 0, 0)]:
		conferir(not passa.call(fora + d, centro + d), "alambrado fecha a frente da quadra")
	# A pé se entra pela passagem, não pela cerca.
	for id: String in ["quadra", "estacionamento"]:
		var alvo: Vector3 = Mundo.pontos_do_lugar(id).get("gol_a", Mundo.vagas_do_lugar("estacionamento")[0].origin)
		for rota: PackedVector3Array in [Mundo.rota_a_pe(Vector3(-20, 0.15, -6), alvo), Mundo.rota_a_pe(alvo, Vector3(-20, 0.15, -6))]:
			var presos := 0
			for k in rota.size() - 1:
				presos += int(not passa.call(rota[k], rota[k + 1]))
			igual(presos, 0, "rota a pé de e para %s sem atravessar nada" % id)
