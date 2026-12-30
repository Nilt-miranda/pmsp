extends "res://testes/caso.gd"
## Contrato de veículos: criar, dirigir, entrar e sair, placas, roubados, IA, trânsito e salvamento.

const RETA := Vector3(-4, 0.05, 60) # avenida norte-sul, faixa que desce (sul)


func _na_rua() -> void:
	await iniciar_partida()
	Veiculos.transito.ligado = false
	Mundo.sair_interior()
	for v in Veiculos.lista():
		if v.reciclavel:
			Veiculos.remover(v)
	await quadros(5)


func _sul(pos: Vector3) -> Transform3D:
	return Transform3D(Basis.looking_at(Vector3(0, 0, 1)), pos)


func _segurar(acao: String, tempo: int) -> void:
	Input.action_press(acao)
	await quadros(tempo)
	Input.action_release(acao)


func teste_malha() -> void:
	var m = Veiculos.malha
	var l: Dictionary = m.localizar(Vector3(4, 0, 180), Vector3(0, 0, -1))
	igual(l.rumo, 3, "blitz da av. sul: rumo norte")
	conferir((l.ponto as Vector3).distance_to(Vector3(4, 0, 180)) < 0.1, "faixa da direita na avenida")
	seed(7)
	for i in 60:
		var a := Vector3(randf_range(-240, 240), 0, randf_range(-240, 240))
		var b := Vector3(randf_range(-240, 240), 0, randf_range(-240, 240))
		var r: PackedVector3Array = Veiculos.rota(a, b)
		conferir(r[r.size() - 1].distance_to(b) < 62.0, "rota termina perto do destino")
		for k in range(1, r.size()):
			if r[k].distance_to(r[k - 1]) > 90.0:
				conferir(false, "buraco na rota de %s a %s" % [a, b])
				break
		for k in range(2, r.size()):
			var d1 := (r[k - 1] - r[k - 2]).normalized()
			var d2 := (r[k] - r[k - 1]).normalized()
			if r[k].distance_to(a) > 62.0 and d1.dot(d2) < 0.3:
				conferir(false, "rota faz bico em %s (%s a %s)" % [r[k], a, b])
				break


func teste_fichas_e_placas() -> void:
	await _na_rua()
	var padrao := RegEx.create_from_string("^[A-Z]{3}[0-9][A-Z][0-9]{2}$")
	for i in 50:
		conferir(padrao.search(Veiculos.nova_placa()) != null, "formato da placa")
	var v: Node3D = Veiculos.criar("sedan", _sul(RETA), {"cor": "azul", "extra": 5})
	igual(v.ficha.extra, 5, "chave extra mantida")
	igual(Veiculos.consultar_placa(v.ficha.placa).cor, "azul", "placa registrada")
	igual(Veiculos.consultar_placa("ZZZ0Z00"), {}, "placa inexistente")
	for i in 30:
		Veiculos.sortear_roubados()
		var n: int = Veiculos.roubados_do_dia().size()
		conferir(n >= 3 and n <= 10, "3 a 10 roubados, veio %d" % n)
	var p: String = Veiculos.roubados_do_dia()[0].placa
	Veiculos.marcar_recuperado(p)
	igual(Veiculos.consultar_placa(p).situacao, "regular", "recuperado")


func teste_dirigir_entrar_sair() -> void:
	await _na_rua()
	for tipo: String in Dados.ler("res://veiculos/dados/tipos.json"):
		var v: Node3D = Veiculos.criar(tipo, _sul(RETA))
		v.trancado = false
		await quadros(60)
		conferir(absf(v.global_position.y) < 0.06, "%s assenta no chão (y=%.3f)" % [tipo, v.global_position.y])
		conferir(v.sleeping, tipo + " dorme parado")
		var j := Jogo.jogador
		j.teleportar(Transform3D(Basis.IDENTITY, v.ponto_porta("motorista") + Vector3.UP * 0.05))
		conferir(v.pode_entrar(j, "motorista"), tipo + " porta aberta")
		conferir(v.entrar(j, "motorista"), tipo + " entrou")
		igual(j.veiculo, v, "jogador.veiculo")
		igual(j.assento, "motorista", "jogador.assento")
		var antes: Vector3 = v.global_position
		await _segurar("mover_frente", 180)
		var kmh: float = v.velocidade_kmh()
		conferir(kmh > 26.0 and kmh < 90.0, "%s acelera (%.0f km/h em 3 s)" % [tipo, kmh])
		conferir(v.global_position.z > antes.z + 8.0, tipo + " anda para a frente")
		conferir(absf(v.global_position.x - antes.x) < 0.6, "%s anda reto (desvio %.2f)" % [tipo, v.global_position.x - antes.x])
		await _segurar("mover_tras", 150)
		await _segurar("pular", 30)
		conferir(j.global_position.distance_to(v.global_position) < 3.0, "jogador vai junto")
		await _segurar("mover_tras", 90)
		conferir(v.velocidade_longa < -1.0, "%s dá ré (%.1f)" % [tipo, v.velocidade_longa])
		await _segurar("pular", 120)
		conferir(v.parado(), "%s para no freio de mão (%.1f km/h)" % [tipo, v.velocidade_kmh()])
		v.sair(j)
		await quadros(10)
		igual(j.veiculo, null, "fora do veículo")
		conferir(j.global_position.distance_to(v.global_position) < 4.5 and absf(j.global_position.y) < 0.4, tipo + " saiu ao lado, no chão")
		Veiculos.remover(v)
		await quadros(3)


func teste_curva_nao_capota() -> void:
	await _na_rua()
	for tipo: String in ["hatch", "suv", "van", "viatura_sw4", "moto_rocam"]:
		var v: Node3D = Veiculos.criar(tipo, _sul(Vector3(-4, 0.05, 30)))
		v.entrar(Jogo.jogador, "motorista")
		Input.action_press("mover_frente")
		await quadros(170)
		var rumo: float = v.rotation.y
		Input.action_press("mover_esquerda")
		var pior := 1.0
		for i in 60:
			await quadros(1)
			pior = minf(pior, v.global_basis.y.y)
		Input.action_release("mover_esquerda")
		Input.action_release("mover_frente")
		conferir(pior > 0.9, "%s não capota (inclinou até %.2f)" % [tipo, pior])
		conferir(angle_difference(rumo, v.rotation.y) > 0.2, "%s virou à esquerda (%.2f)" % [tipo, angle_difference(rumo, v.rotation.y)])
		v.sair(Jogo.jogador)
		Veiculos.remover(v)
		await quadros(3)


func teste_ocupantes() -> void:
	await _na_rua()
	var v: Node3D = Veiculos.criar("viatura_sw4", _sul(RETA), {"prefixo": "M-57204"})
	await quadros(20)
	var gente := []
	for a: String in ["encarregado", "P2", "P3", "preso"]:
		var n: Node3D = Populacao.criar(Populacao.nova_ficha("civil"), RETA + Vector3(3, 0, 0), "teste")
		gente.append(n)
		conferir(v.entrar(n, a), "NPC entra em " + a)
	igual(v.assento_de(gente[1]), "tras_esq", "apelido P2")
	igual(v.ocupantes.size(), 4, "ocupantes")
	conferir(not v.entrar(Jogo.jogador, "P3"), "assento ocupado recusa")
	igual(Veiculos.por_prefixo("M-57204"), v, "acha pelo prefixo")
	conferir(not v.pode_entrar(Jogo.jogador, "motorista"), "viatura trancada")
	v.sair(gente[3])
	conferir(gente[3].global_position.distance_to(v.global_position) < 5.0, "preso desceu perto")
	gente[0].queue_free()
	await quadros(3)
	igual(v.ocupantes.size(), 2, "ocupante apagado é esquecido")
	Veiculos.remover(v)
	await quadros(3)
	conferir(is_instance_valid(gente[1]) and gente[1].veiculo == null, "quem estava dentro sobrevive à remoção")


func teste_ia_vai_ate_o_ponto() -> void:
	await _na_rua()
	for caso: Array in [["viatura_duster", Vector3(-120, 0, -70), true, 70.0], ["hatch", Vector3(-60, 0, 120), false, 90.0], ["moto_rocam", Vector3(120, 0, 60), true, 70.0]]:
		var partida: Transform3D = Veiculos.ponto_de_partida(caso[1], 170.0)
		var v: Node3D = Veiculos.criar(caso[0], partida)
		var chegou := [false]
		v.chegou.connect(func(): chegou[0] = true)
		v.dirigir_ate(caso[1], {"urgente": caso[2]})
		var pior := 0.0
		for i in int(caso[3] * 60.0):
			await quadros(1)
			if chegou[0]:
				break
			pior = maxf(pior, v.dano)
		conferir(chegou[0], "%s chegou (parou em %s, a %.0f m)" % [caso[0], v.global_position, v.global_position.distance_to(caso[1])])
		conferir(v.global_position.distance_to(caso[1]) < 16.0, "%s perto do destino: %.1f m" % [caso[0], v.global_position.distance_to(caso[1])])
		conferir(pior < 1.0, "%s sem bater (dano %.0f)" % [caso[0], pior])
		Veiculos.remover(v)
		await quadros(3)


func teste_sair_do_patio() -> void:
	await _na_rua()
	var v: Node3D = Veiculos.viatura_para_servico("viatura_sw4", {"prefixo": "M-57210", "dona": "quartel"})
	igual(v.ficha.dona, "quartel", "chaves do quartel")
	conferir(not v.trancado, "destrancada")
	var chegou := [false]
	v.chegou.connect(func(): chegou[0] = true)
	v.dirigir_ate(Vector3(0, 0, 60))
	for i in 4800:
		await quadros(1)
		if chegou[0]:
			break
	conferir(chegou[0], "saiu do pátio e chegou (está em %s)" % v.global_position)
	conferir(v.dano < 1.0, "sem bater no portão (dano %.0f)" % v.dano)
	chegou[0] = false
	v.dirigir_ate(Dados.vetor(Dados.lugar("batalhao").patio.centro), {"encostar": false})
	for i in 6000:
		await quadros(1)
		if chegou[0]:
			break
	conferir(chegou[0] and v.global_position.distance_to(Vector3(92, 0, -28)) < 6.0, "voltou ao pátio (está em %s)" % v.global_position)
	Veiculos.devolver_viatura(v)
	conferir(v.trancado, "trancada de novo")


func teste_encostar_e_fugir() -> void:
	await _na_rua()
	Jogo.jogador.teleportar(Transform3D(Basis.IDENTITY, Vector3(-10, 0.2, 60)))
	Jogo.jogador.fardado = true
	var v: Node3D = Veiculos.criar("hatch", _sul(Vector3(-4, 0.05, 30)), {"resposta": "obedeceu"})
	v.circular(40.0)
	await quadros(170)
	conferir(v.velocidade_kmh() > 20.0, "circula (%.0f)" % v.velocidade_kmh())
	var parou := [false]
	v.encostou.connect(func(): parou[0] = true)
	igual(v.mandar_encostar(), "obedeceu", "obedece")
	for i in 900:
		await quadros(1)
		if parou[0]:
			break
	conferir(parou[0] and v.parado(), "encostou: sinal %s, modo '%s' em %s a %.2f m/s, i=%d fim=%d resta %.2f alvo %.2f gas %.2f freio %.2f" % [parou[0], v.ia.modo, v.global_position, v.velocidade_longa, v.ia._i, v.ia._fim_i, v.ia._comprimento_ate(v.ia._fim_i), v.ia._vel_alvo, v.gas, v.freio])
	conferir(v.global_position.x < -5.2, "junto da guia (x=%.1f)" % v.global_position.x)
	var npc: Node3D = v.fazer_descer()
	conferir(npc != null and not v.tem_condutor, "condutor desceu")
	v.liberar_abordagem()
	await quadros(180)
	conferir(v.velocidade_kmh() > 10.0, "voltou a circular")
	var f: Node3D = Veiculos.criar("sedan", _sul(Vector3(-4, 0.05, 90)), {"resposta": "fugiu", "situacao": "roubado"})
	f.circular(40.0)
	await quadros(60)
	var fim := [""]
	f.fuga_encerrada.connect(func(c): fim[0] = c)
	igual(f.mandar_encostar(), "fugiu", "foge")
	conferir(f.em_fuga, "em fuga")
	var maior := 0.0
	for i in 3600:
		await quadros(1)
		maior = maxf(maior, f.velocidade_kmh())
		if fim[0] != "":
			break
	conferir(maior > 60.0, "corre na fuga (%.0f km/h)" % maior)
	igual(fim[0], "escapou", "sem ninguém atrás, escapa")


func teste_batida_e_atropelamento() -> void:
	await _na_rua()
	var a: Node3D = Veiculos.criar("sedan", _sul(Vector3(-4, 0.05, 30)))
	var b: Node3D = Veiculos.criar("hatch", _sul(Vector3(-4, 0.05, 52)))
	await quadros(30)
	var batidas := []
	var ouvir := func(v, com, f): batidas.append([v, com, f])
	Eventos.colisao_veiculo.connect(ouvir)
	a.linear_velocity = Vector3(0, 0, 16)
	await quadros(120)
	conferir(batidas.any(func(x): return x[0] == a and x[1] == b and x[2] > 10.0), "colisão avisada")
	conferir(a.dano > 0.0 and b.global_position.z > 52.5, "dano %.0f e o outro foi empurrado" % a.dano)
	batidas.clear()
	var n: Node3D = Populacao.criar(Populacao.nova_ficha("civil"), Vector3(4, 0.1, 40), "teste")
	var c: Node3D = Veiculos.criar("hatch", _sul(Vector3(4, 0.05, 28)))
	await quadros(10)
	n.global_position = Vector3(4, 0.1, 40)
	var saude: float = n.saude
	c.linear_velocity = Vector3(0, 0, 11)
	await quadros(90)
	Eventos.colisao_veiculo.disconnect(ouvir)
	conferir(batidas.any(func(x): return x[1] == n), "atropelamento avisado")
	conferir(not is_instance_valid(n) or n.saude < saude, "pedestre ferido")


func teste_salvar_na_viatura() -> void:
	await _na_rua()
	var v: Node3D = Veiculos.viatura_para_servico("viatura_duster", {"prefixo": "M-57222"})
	v.teleportar(_sul(Vector3(-4, 0.05, 150)))
	v.entrar(Jogo.jogador, "passageiro")
	v.definir_dano(20.0)
	var roubados: int = Veiculos.roubados_do_dia().size()
	await quadros(10)
	conferir(Salvamento.salvar(8), "salvou")
	conferir(await Jogo.carregar_jogo(8), "carregou")
	await quadros(10)
	v = Veiculos.por_prefixo("M-57222")
	conferir(v != null and v.global_position.distance_to(Vector3(-4, 0, 150)) < 1.0, "viatura no lugar")
	if v:
		igual(v.quem_esta("passageiro"), Jogo.jogador, "jogador no banco")
		conferir(absf(v.dano - 20.0) < 0.1, "dano guardado")
	igual(Veiculos.lista().filter(func(x): return not x.reciclavel).size(), 6, "frota sem duplicar")
	igual(Veiculos.roubados_do_dia().size(), roubados, "roubados guardados")
	DirAccess.remove_absolute(Salvamento.caminho(8))
