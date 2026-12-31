extends "res://testes/quartel_base.gd"
## O que irritava o diretor: viatura indo embora sem ele, sirene sem fim, colega grudado e colega enroscado no carro.


func _na_rua_com_equipe() -> bool:
	await iniciar_partida()
	Relogio.correndo = false
	Mundo.sair_interior()
	await _assumir()
	if not Quartel.em_servico:
		return false
	Veiculos.transito.ligado = false
	Ocorrencias._proxima = 1 << 40
	return true


func teste_viatura_espera_o_jogador() -> void:
	if not await _na_rua_com_equipe():
		return
	var vtr: Node3D = Quartel.viatura
	vtr.entrar(Jogo.jogador, Quartel.assento_do_jogador())
	conferir(await ate(func(): return vtr.velocidade_kmh() > 5.0, 40.0), "saiu")
	# Desce com a viatura ainda rodando devagar: era aqui que ela ia embora.
	conferir(await ate(func(): return vtr.velocidade_kmh() > 4.0 and vtr.velocidade_kmh() < 11.0, 60.0), "devagar")
	vtr.sair(Jogo.jogador)
	conferir(await ate(func(): return vtr.parado(), 6.0), "parou quando o jogador desceu")
	var onde: Vector3 = vtr.global_position
	await quadros(900)
	conferir(vtr.global_position.distance_to(onde) < 1.0, "15 s depois continua ali")
	conferir(Quartel.corpos_da_equipe().all(func(n): return n.veiculo == vtr), "equipe a bordo")
	# Largado longe: a tecla C chama a viatura.
	Jogo.jogador.teleportar(Transform3D(Basis.IDENTITY, Mundo.calcada_perto(Vector3(30, 0, 60)) + Vector3.UP * 0.2))
	await quadros(10)
	_menu({"Equipe": "Chamar"})
	await Quartel.fazer(Quartel.patrulha.menu)
	conferir(await ate(func(): return vtr.global_position.distance_to(Jogo.jogador.global_position) < 25.0 and vtr.parado(), 90.0),
		"veio buscar (parou a %.0f m)" % vtr.global_position.distance_to(Jogo.jogador.global_position))


func teste_sirene_e_do_jogador() -> void:
	if not await _na_rua_com_equipe():
		return
	var vtr: Node3D = Quartel.viatura
	vtr.entrar(Jogo.jogador, Quartel.assento_do_jogador())
	igual(Jogo.jogador.assento, "tras_dir", "banco do P3")
	Quartel.patrulha.ir(Vector3(-60, 0, 120), "pedido", true)
	await quadros(30)
	conferir(not vtr.sirene, "o colega não liga a sirene sozinho")
	conferir(vtr.giroflex, "só o giroflex")
	for esperado: bool in [true, false, true]:
		Input.action_press("sirene")
		await quadros(2)
		Input.action_release("sirene")
		await quadros(2)
		igual(vtr.sirene, esperado, "tecla G do banco de trás")
	conferir(await ate(func(): return vtr.velocidade_kmh() < 11.0, 60.0), "devagar para descer")
	vtr.sair(Jogo.jogador)
	conferir(not vtr.sirene, "sirene não fica tocando depois que o jogador desce")


func teste_colega_da_espaco_e_contorna_carro() -> void:
	if not await _na_rua_com_equipe():
		return
	var vtr: Node3D = Quartel.viatura
	var rua := Transform3D(Basis.looking_at(Vector3(0, 0, -1)), Vector3(4, 0.05, 60))
	vtr.teleportar(rua)
	vtr.entrar(Jogo.jogador, Quartel.assento_do_jogador())
	await quadros(5)
	vtr.parar_ia()
	Ocorrencias.ativa = {"id": 1, "tipo": "perturbacao", "pos": vtr.global_position, "bairro": "centro", "prioridade": 1,
		"estado": "no_local", "natureza": "", "endereco": "", "criada": 0, "prazo": 99999, "dados": {}}
	vtr.sair(Jogo.jogador)
	await quadros(5)
	var guarda: Array = Quartel.corpos_da_equipe().filter(func(n): return n.estado == "seguindo")
	igual(guarda.size(), 2, "dois dão cobertura")
	# Do outro lado da viatura: a linha reta passa por dentro dela.
	Jogo.jogador.teleportar(Transform3D(Basis.IDENTITY, Vector3(-1.5, 0.1, 60)))
	for n in guarda:
		n.global_position = Vector3(7.4, 0.1, 60.0 + randf())
	conferir(await ate(func(): return guarda.all(func(n): return n.global_position.distance_to(Jogo.jogador.global_position) < 5.4), 15.0),
		"contornaram a viatura (%s)" % [guarda.map(func(n): return n.global_position.round())])
	await quadros(120)
	for n in guarda:
		conferir(n.global_position.distance_to(Jogo.jogador.global_position) > 1.4, "não gruda (%.1f m)" % n.global_position.distance_to(Jogo.jogador.global_position))
	var antes: Vector3 = Jogo.jogador.global_position
	# Colega parado no caminho não segura o jogador.
	guarda[0].parar()
	guarda[0].global_position = antes + Vector3(0, 0, -0.9)
	Jogo.jogador.virar_para(antes + Vector3(0, 1, -5))
	Input.action_press("mover_frente")
	await quadros(150)
	Input.action_release("mover_frente")
	conferir(Jogo.jogador.global_position.z < antes.z - 2.0, "passa pelo colega (andou %.1f m)" % (antes.z - Jogo.jogador.global_position.z))
	# Acabou: cada um volta para o seu banco sem precisar mandar.
	Ocorrencias.ativa = {}
	Quartel.patrulha._recolher_equipe()
	conferir(await ate(func(): return Quartel.corpos_da_equipe().all(func(n): return n.veiculo == vtr), 20.0), "voltaram para a viatura")
