extends "res://testes/caso.gd"
## Rua viva: quem chama a polícia na calçada, quem pode ser chamado e a reação de quem está em volta de um crime.


func _calcada() -> Vector3:
	await iniciar_partida()
	Relogio.reiniciar(10, 0)
	Mundo.sair_interior()
	Veiculos.transito.ligado = false
	Populacao.pedestres_ligados = false
	for v in Veiculos.lista():
		if v.reciclavel:
			Veiculos.remover(v)
	var p := Mundo.calcada_perto(Vector3(-60, 0, 9.5))
	Jogo.jogador.teleportar(Transform3D(Basis(), p + Vector3(12, 0.1, 0)))
	await quadros(5)
	for n in get_tree().get_nodes_in_group("npc"):
		n.queue_free()
	await quadros(2)
	return p


func _acabou() -> void:
	Populacao.pedestres_ligados = true
	Veiculos.transito.ligado = true
	for n in get_tree().get_nodes_in_group("npc"):
		n.queue_free()
	await quadros(2)


func _pedestre(onde: Vector3, d: Dictionary = {}) -> Node3D:
	return Populacao.criar({"papel": "civil", "idade": 35, "temperamento": "calmo", "procurado": false, "armado": "", "embriaguez": 0.0, "itens": []}.merged(d, true), onde)


func teste_chamar_ate_ser_atendido() -> void:
	var p := await _calcada()
	var n := _pedestre(p)
	var saiu := [0]
	n.desistiu.connect(func(): saiu[0] += 1)
	n.passear()
	n.chamar(Jogo.jogador, "Policial! Aqui!", 30.0)
	conferir(n.chamando() and n.estado == "parado", "parou para chamar")
	await quadros(90)
	igual(n.corpo.atual, "chamar", "acena com o braço no alto")
	var ate_ele: Vector3 = (Jogo.jogador.global_position - n.global_position).slide(Vector3.UP).normalized()
	conferir((-n.global_basis.z).dot(ate_ele) > 0.95, "de frente para o policial")
	Jogo.jogador.teleportar(Transform3D(Basis(), p + Vector3(-12, 0.1, 0)))
	await quadros(90)
	ate_ele = (Jogo.jogador.global_position - n.global_position).slide(Vector3.UP).normalized()
	conferir((-n.global_basis.z).dot(ate_ele) > 0.95, "acompanha quem passa")
	igual(n._como_aparece() in ["Homem", "Mulher"], true, "a legenda não entrega o nome")
	n.parar_de_chamar()
	await quadros(5)
	conferir(not n.chamando() and n.corpo.atual != "chamar", "abaixou o braço")
	igual(saiu[0], 0, "atendido não desiste")
	conferir(await ate(func(): return n.passeando(), 12.0), "depois segue a vida")
	await _acabou()


func teste_chamar_desiste() -> void:
	var p := await _calcada()
	var saiu := {}
	var gente := {"tempo": _pedestre(p), "fuga": _pedestre(p + Vector3(2, 0, 0)), "caiu": _pedestre(p + Vector3(4, 0, 0)), "parado_por_ordem": _pedestre(p + Vector3(6, 0, 0), {"reacao_forcada": "obedeceu"})}
	for k: String in gente:
		saiu[k] = 0
		gente[k].desistiu.connect(func(): saiu[k] += 1)
		gente[k].chamar(Jogo.jogador, "", 3.0 if k == "tempo" else 60.0)
	await quadros(30)
	gente.fuga.fugir_de(Jogo.jogador)
	gente.caiu.levar_dano(200, "soco", null)
	gente.parado_por_ordem.mandar_parar(Jogo.jogador)
	conferir(await ate(func(): return saiu.tempo == 1, 6.0), "acabou o tempo, desistiu")
	conferir(await ate(func(): return gente.tempo.passeando(), 12.0), "e foi embora andando")
	igual(saiu, {"tempo": 1, "fuga": 1, "caiu": 1, "parado_por_ordem": 0}, "desistiu uma vez só, e não quando é atendido")
	conferir(not gente.values().any(func(n): return n.chamando()), "ninguém ficou chamando")
	await _acabou()


## Pego no meio da rua, vai primeiro para a calçada; e não volta ao asfalto enquanto chama.
func teste_chama_da_calcada() -> void:
	var p := await _calcada()
	var rua := Vector3.INF
	for d: Vector3 in [Vector3(0, 0, 3.5), Vector3(0, 0, -3.5), Vector3(3.5, 0, 0), Vector3(-3.5, 0, 0)]:
		if Mundo.altura_piso(p + d) < 0.08:
			rua = p + d
	conferir(rua != Vector3.INF, "achou o asfalto")
	var n := _pedestre(rua + Vector3.UP * 0.1)
	n.chamar(Jogo.jogador, "", 40.0)
	conferir(await ate(func(): return Mundo.altura_piso(n.global_position) > 0.08 and n.velocity.length() < 0.1, 8.0), "subiu na calçada (%s)" % n.global_position)
	for i in 40:
		await quadros(10)
		if Mundo.altura_piso(n.global_position) < 0.08:
			conferir(false, "voltou para a rua")
			break
	var para_a_rua := INF
	for d: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]:
		for k in 12:
			if Mundo.altura_piso(n.global_position + d * k * 0.25) < 0.08:
				para_a_rua = minf(para_a_rua, k * 0.25)
	conferir(para_a_rua < 1.6, "chama da beira, onde dá para ver (a %.1f m do meio-fio)" % para_a_rua)
	conferir(n.chamando(), "continua chamando")
	await _acabou()


## Em todas as quadras: o ponto escolhido fica na calçada, na beira, a 1 m de tudo e à vista de quem vem pela rua.
func teste_beira_livre_de_estorvo() -> void:
	limite_segundos = 120.0
	var v: Node3D = null
	await _calcada()
	var t0 := Time.get_ticks_usec()
	var planta: RefCounted = Populacao.Estorvos.new()
	print("PLANTA DOS ESTORVOS %.0f ms, %d peças" % [(Time.get_ticks_usec() - t0) / 1000.0, planta.lista.size()])
	for peca in ["lixeira", "saco_lixo", "orelhao", "poste", "arvore_a", "ponto_onibus", "semaforo"]:
		conferir(planta.lista.any(func(e): return e.peca == peca), "a planta tem " + peca)
	var alvo := Node3D.new()
	Jogo.principal.add_child(alvo)
	var total := 0
	var escondidos := 0
	var pior := INF
	var gasto := 0
	for e: Dictionary in planta.lista: # começa o mais difícil possível: em cima de cada estorvo da calçada
		if e.peca in ["banco_praca", "poste_praca", "arvore_b"] or total >= 400:
			continue
		var de := Mundo.calcada_perto(Vector3(e.c.x, 0, e.c.y))
		if Vector2(de.x, de.z).distance_to(e.c) > 3.0:
			continue
		var no_x := Mundo.altura_piso(de + Vector3(0, 0, 3.0)) < 0.08 or Mundo.altura_piso(de - Vector3(0, 0, 3.0)) < 0.08
		var fora := 1.0 if Mundo.altura_piso(de + (Vector3(0, 0, 3.0) if no_x else Vector3(3.0, 0, 0))) < 0.08 else -1.0
		alvo.global_position = de + (Vector3(30, 0, 4 * fora) if no_x else Vector3(4 * fora, 0, 30))
		t0 = Time.get_ticks_usec()
		var p: Vector3 = Populacao.beira_para_chamar(de, alvo)[-1]
		var durou := Time.get_ticks_usec() - t0
		# Com o PC ocupado, outro programa pode ter interrompido a conta: escolha cara de verdade é cara sempre.
		for vez in 3:
			if durou < 16000:
				break
			t0 = Time.get_ticks_usec()
			Populacao.beira_para_chamar(de, alvo)
			durou = mini(durou, Time.get_ticks_usec() - t0)
		gasto = maxi(gasto, durou)
		total += 1
		var perto: Array[Dictionary] = planta.perto(p, 60.0)
		var folga: float = Populacao.Estorvos.folga(perto, p)
		pior = minf(pior, folga)
		if folga < 0.95:
			conferir(false, "perto demais (%.2f m) em %s, saindo de %s" % [folga, p, e.peca])
		if Mundo.altura_piso(p) < 0.08:
			conferir(false, "no asfalto em %s" % p)
		if Populacao.Estorvos.na_linha(perto, alvo.global_position, p):
			escondidos += 1
	print("BEIRA %d pontos, menor folga %.2f m, %d escondidos a 30 m, no máximo %.1f ms por escolha" % [total, pior, escondidos, gasto / 1000.0])
	conferir(gasto < 16000, "escolher não dá tranco: %.1f ms" % (gasto / 1000.0))
	conferir(total > 150, "conferiu muitas quadras: %d" % total)
	conferir(escondidos < total * 0.1, "quase todos à vista: %d de %d escondidos" % [escondidos, total])
	# Carro parado bem na frente: sai de trás dele.
	var guia := Mundo.calcada_perto(Vector3(-60, 0, 9.5))
	alvo.global_position = guia + Vector3(30, 0, 0)
	var antes: Vector3 = Populacao.beira_para_chamar(guia, alvo)[-1]
	var rua := (antes - guia).slide(Vector3.UP).project(Vector3.BACK).normalized()
	v = Veiculos.criar("hatch", Transform3D(Basis.looking_at(Vector3.RIGHT), antes + rua * 1.9 - Vector3.UP * 0.1))
	await quadros(30)
	var depois: Vector3 = Populacao.beira_para_chamar(guia, alvo)[-1]
	var do_carro: Array[Dictionary] = [Populacao.Estorvos.do_veiculo(v)]
	conferir(Populacao.Estorvos.folga(do_carro, depois) >= 0.95, "longe do carro parado: %.2f m" % Populacao.Estorvos.folga(do_carro, depois))
	# E a pessoa de verdade chega lá.
	var n := _pedestre(guia)
	n.chamar(alvo, "", 60.0)
	conferir(await ate(func(): return n._na_beira and n.corpo.atual == "chamar", 15.0), "chegou e acenou")
	conferir(n.global_position.distance_to(depois) < 0.7, "no ponto escolhido (a %.2f m)" % n.global_position.distance_to(depois))
	Veiculos.remover(v)
	alvo.queue_free()
	await _acabou()


func teste_quem_esta_perto() -> void:
	var p := await _calcada()
	var longe := _pedestre(p + Vector3(9, 0, 0))
	var comum := _pedestre(p + Vector3(3, 0, 0))
	var fora := [_pedestre(p + Vector3(1, 0, 0), {"procurado": true}), _pedestre(p + Vector3(2, 0, 0), {"itens": ["porcao_consumo"]}),
		_pedestre(p + Vector3(4, 0, 0), {"embriaguez": 0.9}), _pedestre(p + Vector3(5, 0, 0), {"papel": "policial"}), _pedestre(p + Vector3(30, 0, 0))]
	for n: Node3D in [longe, comum] + fora:
		n.passear()
		n._passeio = true
	var com_dono := _pedestre(p)
	com_dono.passear()
	com_dono.dono = "teste"
	var total := get_tree().get_nodes_in_group("npc").size()
	igual(Populacao.quem_esta_perto(p, 15.0), [comum, longe], "só os comuns, do mais perto ao mais longe")
	igual(get_tree().get_nodes_in_group("npc").size(), total, "não cria ninguém")
	comum.chamar(Jogo.jogador, "", 20.0)
	igual(Populacao.quem_esta_perto(p, 15.0), [longe], "quem já está chamando não conta")
	await _acabou()


## Crime na calçada com a rua cheia: ninguém fica em cima, alguém olha, no máximo dois apontam, e depois tudo volta ao normal.
func teste_em_volta_do_flagrante() -> void:
	limite_segundos = 170.0
	await iniciar_partida()
	Relogio.reiniciar(11, 0)
	Mundo.sair_interior()
	Veiculos.transito.ligado = false
	Jogo.jogador.teleportar(Transform3D(Basis(), Vector3(-60, 0.2, 9.5)))
	var c: RefCounted = Populacao.calcadas()
	var a: int = c.mais_perto(Vector3(-60, 0.2, 9.5))
	var foco: Vector3 = c.pontos[a]
	Populacao._encher = true
	await quadros(30)
	for i in 6: # gente garantida em volta
		var b: int = c.ligacoes[a][i % c.ligacoes[a].size()]
		_pedestre(c.pontos[a].lerp(c.pontos[b], 0.1 + 0.12 * i)).passear(a, b)
	await quadros(5)
	Populacao.alertar(foco, 60.0)
	var viram: Array = Populacao._focos[0].vistos.keys().map(func(id): return instance_from_id(id))
	conferir(viram.size() >= 5, "notaram: %d" % viram.size())
	var olhando := 0
	var apontando := 0
	for i in 50:
		await quadros(12)
		var agora := viram.filter(func(n): return is_instance_valid(n) and n._foco != Vector3.INF and n._freio == 0.0)
		olhando = maxi(olhando, agora.size())
		apontando = maxi(apontando, get_tree().get_nodes_in_group("npc").filter(func(n): return n.corpo.atual == "apontar").size())
		for n in agora:
			if Mundo.altura_piso(n.global_position) < 0.08 and not c.e_travessia(n._no_antes, n._no):
				conferir(false, "parado no asfalto em %s" % n.global_position)
	var colados := viram.filter(func(n): return is_instance_valid(n) and n.global_position.distance_to(foco) < 8.0)
	igual(colados.size(), 0, "ninguém ficou em cima da cena")
	conferir(olhando >= 2, "pararam para olhar: %d" % olhando)
	conferir(apontando >= 1 and apontando <= 2, "apontaram: %d" % apontando)
	Populacao.acalmar()
	conferir(Populacao._focos.is_empty(), "acabou")
	await quadros(260)
	conferir(not get_tree().get_nodes_in_group("npc").any(func(n): return n._foco != Vector3.INF or n.corpo.atual == "apontar"), "todos voltaram ao normal")
	Populacao.alertar(foco, 60.0)
	Mundo.entrar_interior("batalhao")
	conferir(Populacao._focos.is_empty(), "entrar num lugar limpa a confusão")
	Mundo.sair_interior()
	await _acabou()
