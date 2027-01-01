extends "res://testes/caso.gd"
## Combustível das viaturas: gasta pela distância, avisa na reserva, nunca para o veículo e vai no save.

const PARTIDA := Vector3(-4, 0.05, -200) # avenida norte-sul, faixa que desce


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


func teste_gasta_pela_distancia() -> void:
	await _na_rua()
	for tipo: String in ["viatura_sw4", "viatura_duster", "moto_rocam", "hatch"]:
		var v: Node3D = Veiculos.criar(tipo, _sul(PARTIDA))
		if v.eh_viatura():
			conferir(v.combustivel >= 0.6 and v.combustivel <= 1.0, "%s nova sai com tanque razoável (%.2f)" % [tipo, v.combustivel])
		v.combustivel = 0.8 if v.eh_viatura() else 1.0
		var antes: float = v.combustivel
		await quadros(120)
		igual(v.combustivel, antes, tipo + " parada não gasta")
		v.seguir_rota(PackedVector3Array([PARTIDA, PARTIDA + Vector3(0, 0, 150)]), 50.0, {"ignorar_semaforo": true})
		await quadros(480)
		var andou: float = v.global_position.distance_to(PARTIDA)
		conferir(andou > 50.0, "%s andou %.0f m" % [tipo, andou])
		if v.eh_viatura():
			var esperado: float = andou / v.AUTONOMIA
			conferir(absf(antes - v.combustivel - esperado) < esperado * 0.05, "%s gastou %.5f, esperado %.5f" % [tipo, antes - v.combustivel, esperado])
		else:
			igual(v.combustivel, 1.0, "carro comum não gasta")
		Veiculos.remover(v)
		await quadros(2)


func teste_vazio_anda_igual_e_avisa_uma_vez() -> void:
	await _na_rua()
	var v: Node3D = Veiculos.viatura_para_servico("viatura_duster", {"prefixo": "M-57222"})
	var distancias := []
	for tanque: float in [1.0, 0.0]:
		v.parar_ia()
		v.teleportar(_sul(PARTIDA))
		v.combustivel = tanque
		await quadros(30)
		v.seguir_rota(PackedVector3Array([PARTIDA, PARTIDA + Vector3(0, 0, 300)]), 60.0, {"ignorar_semaforo": true})
		await quadros(360)
		distancias.append(v.global_position.distance_to(PARTIDA))
		conferir(v.combustivel >= 0.0, "nunca negativo")
	conferir(distancias[1] > 40.0 and absf(distancias[0] - distancias[1]) < 2.0, "vazia anda igual à cheia (%s)" % [distancias])
	v.parar_ia()
	v.tem_condutor = false
	v.teleportar(_sul(PARTIDA))
	v.combustivel = v.RESERVA + 0.0005 # acaba em uns 9 m
	Interface.ultimo_aviso = ""
	conferir(v.entrar(Jogo.jogador, "passageiro"), "jogador embarcou")
	igual(Interface.ultimo_aviso, "", "acima da reserva não avisa")
	v.seguir_rota(PackedVector3Array([PARTIDA, PARTIDA + Vector3(0, 0, 100)]), 40.0, {"ignorar_semaforo": true})
	conferir(await ate(func(): return v.na_reserva(), 10.0), "entrou na reserva")
	conferir(Interface.ultimo_aviso.contains("reserva"), "avisou: " + Interface.ultimo_aviso)
	Interface.ultimo_aviso = ""
	await quadros(180)
	igual(Interface.ultimo_aviso, "", "não repete o aviso andando")
	conferir(v.velocidade_kmh() > 5.0 or v.global_position.distance_to(PARTIDA) > 80.0, "na reserva continua andando")
	conferir(Veiculos.abastecer(v), "abasteceu")
	igual(v.combustivel, 1.0, "tanque cheio")
	var civil: Node3D = Veiculos.criar("hatch", _sul(Vector3(-4, 0.05, 150)))
	igual(Veiculos.abastecer(civil), false, "carro comum não abastece como viatura")


func teste_tanque_no_save_e_no_patio() -> void:
	await _na_rua()
	var v: Node3D = Veiculos.viatura_para_servico("viatura_sw4", {"prefixo": "M-57231"})
	v.combustivel = 0.37
	await quadros(3)
	conferir(await Jogo.restaurar(Salvamento.capturar()), "restaurou")
	await quadros(5)
	v = Veiculos.por_prefixo("M-57231")
	conferir(v != null and absf(v.combustivel - 0.37) < 0.001, "o tanque volta igual")
	# Save da 0.3, sem tanque: ganha um valor razoável.
	var d: Dictionary = Salvamento.capturar()
	for s: Dictionary in d.sistemas.Veiculos.salvos:
		s.ficha.erase("combustivel")
	conferir(await Jogo.restaurar(d), "restaurou save antigo")
	await quadros(5)
	v = Veiculos.por_prefixo("M-57231")
	conferir(v != null and v.combustivel >= 0.6, "save antigo ganha tanque")
	if v == null:
		return
	# Devolvida na reserva: continua assim até virar o dia, para o próximo turno poder comentar.
	v.combustivel = 0.05
	Veiculos.devolver_viatura(v)
	conferir(v.na_reserva(), "devolver não enche o tanque")
	Veiculos._virar_o_dia()
	conferir(v.combustivel >= 0.6, "no dia seguinte outra equipe já abasteceu")
