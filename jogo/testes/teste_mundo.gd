extends "res://testes/caso.gd"

const Planta := preload("res://mundo/planta.gd")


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
