extends "res://testes/base_operacoes.gd"
## Perseguição com cada desfecho, cerco, ROCAM e quem fura a blitz.

const Regras := preload("res://operacoes/regras.gd")
const Perseguicao := preload("res://operacoes/perseguicao.gd")

var resultado := {}


func teste_risco_e_aborto() -> void:
	igual(Regras.avaliar_risco({"vel_kmh": 50, "pedestres": 0, "hora": 2}).nivel, "baixo", "madrugada vazia")
	igual(Regras.avaliar_risco({"vel_kmh": 100, "pedestres": 3, "contramao": true, "hora": 18}).nivel, "alto", "pico na contramão")
	var a: float = Regras.avaliar_risco({"vel_kmh": 70, "pedestres": 1, "hora": 10}).valor
	var b: float = Regras.avaliar_risco({"vel_kmh": 70, "pedestres": 1, "hora": 18}).valor
	conferir(b > a, "horário de pico aumenta o risco")
	conferir(Regras.avaliar_aborto("alto", false).correto and Regras.avaliar_aborto("alto", true).pontos > 0, "abortar no alto vale ponto")
	conferir(not Regras.avaliar_aborto("baixo", true).correto, "abortar sem risco não vale")
	conferir(Perseguicao.chance_queda(80, 5) > Perseguicao.chance_queda(80, 20), "apertar aumenta a queda")
	igual(Perseguicao.chance_queda(25, 30), 0.0, "devagar não cai")


func _perseguicao_nova(modelo: String = "moto") -> Node:
	await _na_rua(SEXTA + 23 * 60)
	Carreira.ocorrencias_atendidas = 20
	var malha: Variant = Veiculos.rota(Vector3(-100, 0, 2), Vector3(-10, 0, 2))
	var de: Vector3 = malha[0]
	var rumo: Vector3 = (malha[1] - malha[0]).slide(Vector3.UP).normalized()
	var ficha: Dictionary = Veiculos.nova_ficha(modelo)
	ficha.situacao = "roubado"
	Veiculos.registro[ficha.placa] = ficha
	var t := Transform3D(Basis.looking_at(rumo), de + Vector3.UP * 0.1)
	var minha: Node3D = Veiculos.criar("moto_rocam", t)
	var alvo: Node3D = Veiculos.criar(modelo, t.translated(rumo * 14.0), ficha)
	resultado = {}
	_correr(alvo, minha)
	await quadros(3)
	return Operacoes.perseguicao()


func _correr(alvo: Node3D, minha: Node3D) -> void:
	resultado = await Operacoes.perseguir(alvo, minha, {"motivo": "Moto roubada", "natureza": "Receptação", "roubado": true, "condutor": null})


func teste_perseguicao_foge_pelas_ruas() -> void:
	var p: Node = await _perseguicao_nova()
	conferir(p != null and Operacoes.em_perseguicao(), "em perseguição")
	igual(Jogo.jogador.veiculo, p.viatura, "jogador na moto")
	p.moto = false # sem quedas: aqui interessa só o caminho
	var maior := 0.0
	var andou := 0.0
	var parado := 0.0
	var mais_parado := 0.0
	var fora := 0
	var cruzamentos := 0
	var no: Vector2i = p._nos[0]
	var antes: Vector3 = p.fugitivo.global_position
	for i in 60 * 45:
		await get_tree().physics_frame
		if not Operacoes.em_perseguicao():
			break
		p._perdido = 0.0
		p.pressao = 20.0
		var aqui: Vector3 = p.fugitivo.global_position
		var vel: float = p.fugitivo.velocidade_kmh()
		maior = maxf(maior, vel)
		andou += antes.distance_to(aqui)
		antes = aqui
		parado = parado + 1.0 / 60.0 if vel < 5.0 else 0.0
		mais_parado = maxf(mais_parado, parado)
		fora += int(aqui.y > 0.12)
		if p._nos[0] != no:
			no = p._nos[0]
			cruzamentos += 1
	print("       fuga: %.0f m, máx %.0f km/h, %d cruzamentos, parado %.1f s, na calçada %.1f s, desfecho '%s'" % [andou, maior, cruzamentos, mais_parado, fora / 60.0, p.desfecho])
	conferir(maior > 45.0, "correu: %.0f km/h" % maior)
	conferir(andou > 300.0, "andou %.0f m" % andou)
	conferir(cruzamentos >= 3, "passou por %d cruzamentos" % cruzamentos)
	conferir(mais_parado < 5.0, "ficou %.1f s parado" % mais_parado)
	Operacoes._limpar()
	igual(resultado.get("desfecho", ""), "cancelada", "limpar avisa quem esperava")


func teste_perseguicao_rendicao() -> void:
	var p: Node = await _perseguicao_nova()
	p.pressao = 100.0
	conferir(await ate(func() -> bool: return p.fase == "captura", 2.0), "rendeu")
	igual(p.desfecho, "rendicao", "desfecho")
	conferir(is_instance_valid(p.condutor), "condutor desceu")
	conferir(await ate(func() -> bool: return Jogo.jogador.veiculo.parado(), 8.0), "minha moto parou")
	Jogo.jogador.veiculo.sair(Jogo.jogador)
	await quadros(5)
	Jogo.jogador.teleportar(Transform3D(Basis.IDENTITY, p.condutor.global_position + Vector3(1.6, 0.1, 0)))
	await quadros(5)
	conferir(Operacoes.usar_tecla_abordar(), "F prende")
	conferir(await ate(func() -> bool: return not resultado.is_empty(), 60.0), "terminou")
	igual(resultado.get("desfecho", ""), "rendicao", "resultado")
	igual(Operacoes.perseguicao(), null, "acabou")
	Operacoes._limpar()


func teste_perseguicao_queda() -> void:
	var p: Node = await _perseguicao_nova()
	p._concluir("queda")
	igual(p.fase, "captura", "captura depois da queda")
	conferir(is_instance_valid(p.condutor), "condutor no chão")
	await quadros(60)
	Jogo.jogador.veiculo.sair(Jogo.jogador)
	await quadros(5)
	Jogo.jogador.teleportar(Transform3D(Basis.IDENTITY, p.condutor.global_position + Vector3(1.6, 0.1, 0)))
	await quadros(3)
	conferir(Operacoes.usar_tecla_abordar(), "F atende o ferido")
	conferir(await ate(func() -> bool: return not resultado.is_empty(), 20.0), "terminou")
	conferir(resultado.get("socorreu", false) and resultado.preso and resultado.boa_decisao, "socorro primeiro: %s" % resultado)
	Operacoes._limpar()


func teste_perseguicao_fuga_e_aborto() -> void:
	var p: Node = await _perseguicao_nova()
	p.moto = false # a queda na curva é sorteada e tem teste próprio; aqui interessa só perder de vista
	p._ve = false
	p._t_visao = 1000.0
	conferir(await ate(func() -> bool: return not resultado.is_empty(), 15.0), "perdeu de vista (%s, %s, travado %.1f, pressão %.0f)" % [p.fase, p.desfecho, p._travado, p.pressao] if is_instance_valid(p) else "perdeu de vista")
	igual(resultado.get("desfecho", ""), "fuga", "fuga")
	Operacoes._limpar()
	await quadros(3)
	p = await _perseguicao_nova()
	p._t_risco = 1000.0
	p.risco = {"valor": 90.0, "nivel": "alto", "motivos": ["contramão"]}
	var pontos: int = Carreira.pontos
	p.abortar()
	await quadros(3)
	igual(resultado.get("desfecho", ""), "abortada", "abortou")
	conferir(resultado.boa_decisao and Carreira.pontos > pontos, "abortar com risco alto vale ponto")
	Operacoes._limpar()
	await quadros(3)
	igual(_sobras(), [], "nada sobrou")


func teste_cerco() -> void:
	var p: Node = await _perseguicao_nova()
	p.qth_em = -999.0
	p.pedir_cerco()
	igual(p.cerco, "", "sem QTH não há cerco")
	p.passar_qth()
	p.pedir_cerco()
	igual(p.cerco, "pedido", "cerco a caminho")
	p.falta_cerco = 0.0
	await quadros(3)
	igual(p.cerco, "armado", "cerco armado")
	p.resolver_cerco(0.0)
	igual(p.desfecho, "rendicao", "parou no cerco")
	Operacoes._limpar()
	conferir(Perseguicao.demora_cerco(2) >= 18.0 and Perseguicao.demora_cerco(10) <= 18.0, "de noite demora mais")


func teste_rocam() -> void:
	await _na_rua(SEXTA + 10 * 60)
	Operacoes.iniciar_rocam()
	igual(Operacoes.atual, "", "sem curso não entra na ROCAM")
	Carreira.pontos = 5000
	Carreira.funcao = "encarregado"
	Carreira.cursos.rocam = true
	conferir(Carreira.pode_rocam(), "habilitado")
	var malha: Variant = Veiculos.rota(Vector3(-100, 0, 2), Vector3(-10, 0, 2))
	var minha: Node3D = Veiculos.criar("moto_rocam", Transform3D(Basis.looking_at((malha[1] - malha[0]).slide(Vector3.UP)), malha[0] + Vector3.UP * 0.1))
	Quartel.patrulha.viatura = minha
	minha.entrar(Jogo.jogador, "motorista")
	Operacoes.iniciar_rocam()
	igual(Operacoes.atual, "rocam", "patrulha começou")
	var r: Node = Operacoes.controle()
	conferir(is_instance_valid(r._moto_parceiro) and is_instance_valid(r._parceiro), "parceiro de moto")
	var alvo: Node3D = r.avisar("roubada")
	conferir(is_instance_valid(alvo), "moto roubada na rua")
	igual(r.fase, "busca", "busca")
	igual(alvo.ficha.placa, r.ficha_procurada.placa, "placa informada é a dela")
	Eventos.servico_encerrado.emit({})
	igual(Operacoes.atual, "", "fim do turno encerra")
	await quadros(3)
	igual(_sobras(), [], "nada sobrou")
	conferir(is_instance_valid(minha), "a moto do quartel fica")


func teste_furou_a_blitz_e_perseguiu() -> void:
	await _na_rua(SEXTA + 22 * 60)
	Operacoes.iniciar_blitz("av_sul")
	var b: Node = Operacoes.controle()
	Jogo.jogador.teleportar(Transform3D(Basis.IDENTITY, b.local(-6, 5, 0.3)))
	await quadros(5)
	for item in b._faltam.duplicate():
		item.alvo.interagir(Jogo.jogador)
	b._proximo = 1 << 40
	preferir = {"Furou a blitz!": "Perseguir"}
	var c: Dictionary = b.criar_carro(Casos.criar("fura"))
	conferir(await ate(func() -> bool: return b.candidato == c, 40.0), "entrou na zona")
	conferir(Operacoes.usar_tecla_abordar(), "mandou encostar")
	conferir(await ate(func() -> bool: return Operacoes.em_perseguicao(), 5.0), "perseguição começou")
	var p: Node = Operacoes.perseguicao()
	if p == null:
		return
	igual(Jogo.jogador.assento, "passageiro", "novato vai no banco do passageiro, a IA dirige")
	# Uma batida forte no trânsito encerra a fuga ali mesmo; aqui interessa a viatura ir longe e voltar.
	Eventos.colisao_veiculo.disconnect(p._ao_colidir)
	var de: Vector3 = p.viatura.global_position
	# Ela espera o carro passar antes de sair atrás.
	conferir(await ate(func() -> bool: return p.viatura.global_position.distance_to(de) > 15.0, 10.0),
		"viatura andou %.0f m" % p.viatura.global_position.distance_to(de))
	conferir(Interface.get("respostas_teste").is_empty(), "sem perguntas presas")
	p._ve = true
	conferir(await ate(func() -> bool:
		p._perdido = 0.0
		p.pressao = 0.0
		return b.dist_plana(p.viatura.global_position, b._base) > 100.0, 40.0), "a perseguição saiu de perto da blitz (%s, %s, travado %.1f, a %.0f m)" % [p.fase, p.desfecho, p._travado, b.dist_plana(p.viatura.global_position, b._base)])
	p.abortar()
	conferir(await ate(func() -> bool: return not b.ocupado, 5.0), "voltou para a blitz")
	conferir(await ate(func() -> bool: return b.dist_plana(Jogo.jogador.global_position, b._base) < 60.0, 90.0),
		"a viatura traz o jogador de volta: a %.0f m" % b.dist_plana(Jogo.jogador.global_position, b._base))
	igual(Operacoes.atual, "blitz", "blitz segue")
	igual(b.contas.furaram, 1, "contou quem furou")
	Operacoes.encerrar()
	await quadros(3)
	igual(_sobras(), [], "nada sobrou")
	igual(Jogo.jogador.veiculo, null, "jogador fora da viatura da blitz")


func teste_encurralado_se_entrega() -> void:
	var p: Node = await _perseguicao_nova("sedan")
	p.fugitivo.linear_velocity = Vector3.ZERO
	p.fugitivo.freeze = true
	conferir(await ate(func() -> bool: return p.fase == "captura", 8.0), "parado com a polícia perto, acabou")
	igual(p.desfecho, "rendicao", "desfecho")
	Operacoes._limpar()


func teste_viatura_so_persegue_com_o_jogador() -> void:
	await _na_rua(SEXTA + 23 * 60)
	var malha: Variant = Veiculos.rota(Vector3(-100, 0, 2), Vector3(-10, 0, 2))
	var rumo: Vector3 = (malha[1] - malha[0]).slide(Vector3.UP).normalized()
	var t := Transform3D(Basis.looking_at(rumo), malha[0] + Vector3.UP * 0.1)
	var minha: Node3D = Veiculos.criar("viatura_duster", t)
	var alvo: Node3D = Veiculos.criar("sedan", t.translated(rumo * 14.0))
	var colega: Node3D = Populacao.criar(Populacao.nova_ficha("policial"), t.origin + Vector3(3, 0, 0), "teste")
	conferir(minha.entrar(colega, "passageiro"), "colega no banco do passageiro")
	var j: Node3D = Jogo.jogador
	resultado = {}
	_correr(alvo, minha)
	await quadros(3)
	igual(j.veiculo, minha, "banco ocupado: vai em outro")
	conferir(j.assento in ["tras_esq", "tras_dir"], "sentou atrás: %s" % j.assento)
	igual(minha.ia.modo, "seguir", "viatura acompanha")
	minha.ligar_sirene(true)
	minha.sair(j)
	await quadros(3)
	igual(minha.ia.modo, "", "sem o jogador a viatura não persegue")
	conferir(not minha.sirene, "sirene não fica presa")
	minha.entrar(j, "tras_esq")
	await quadros(3)
	igual(minha.ia.modo, "seguir", "voltou, retoma")
	Operacoes._limpar()
	await quadros(3)
	igual(minha.ia.modo, "", "acabou, a viatura para")
