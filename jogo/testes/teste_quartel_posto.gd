extends "res://testes/quartel_base.gd"
## Posto: abastecer parado na bomba, sugestão do colega, entrega na reserva e os lugares novos no cartão.

const Lugares := ["posto", "estacionamento", "quadra", "farmacia"]

var _vtr: Node3D


func _turno(funcao: String) -> bool:
	await iniciar_partida()
	Relogio.correndo = false
	Mundo.sair_interior()
	Carreira.funcao = funcao
	if funcao == "rocam":
		Carreira.pontos = 700
		Carreira.cursos.rocam = true
	await _assumir()
	if not Quartel.em_servico:
		return false
	Veiculos.transito.ligado = false
	Ocorrencias._proxima = 1 << 40
	_vtr = Quartel.viatura
	igual(Quartel.turno_atual.funcao, funcao, "função do turno")
	return true


func _perguntas(comeco: String) -> int:
	return _menus.filter(func(m: String) -> bool: return m.begins_with(comeco)).size()


func _na_vaga() -> void:
	# Carro do posto parado ali por acaso sai da frente.
	for v: Node3D in Veiculos.perto(Mundo.vagas_do_lugar("posto")[1].origin, 14.0):
		if v != _vtr:
			Veiculos.remover(v)
	_vtr.parar_ia()
	_vtr.teleportar(Mundo.vagas_do_lugar("posto")[1].translated(Vector3.UP * 0.1))
	_vtr.freio_mao = true


func _abastece(funcao: String) -> void:
	if not await _turno(funcao):
		return
	_vtr.entrar(Jogo.jogador, Quartel.assento_do_jogador())
	_na_vaga()
	_vtr.combustivel = 0.5
	await quadros(60)
	conferir(Quartel.patrulha.na_bomba() and _vtr.parado(), funcao + ": parada na bomba")
	_menus.clear()
	# Quem dirige recebe a pergunta ao parar; com colega ao volante, ele já veio para isso.
	if Quartel.turno_atual.funcao in ["motorista", "rocam"]:
		_menu({"Posto Sabiá": "Agora não"})
		for i in 2:
			Quartel.patrulha.minuto(Relogio.minutos)
			await quadros(5)
		igual(_perguntas("Posto Sabiá"), 1, funcao + ": pergunta uma vez por parada")
		conferir(_vtr.combustivel < 0.6, funcao + ": recusou, não encheu")
		Quartel.patrulha._ofereceu_bomba = false
		_menu({"Posto Sabiá": "Abastecer"})
	else:
		Quartel.patrulha.rumo = {"tipo": "posto", "pos": [-96, 0, -18], "urgente": false, "ate": 0}
	var antes := Relogio.minutos
	var onde: Vector3 = _vtr.global_position
	Quartel.patrulha.minuto(Relogio.minutos)
	conferir(await ate(func(): return _vtr.combustivel > 0.99, 10.0), funcao + ": tanque cheio")
	igual(Relogio.minutos - antes, 5, funcao + ": cinco minutos")
	conferir(_vtr.global_position.distance_to(onde) < 1.0, funcao + ": parada enquanto enche")


func teste_abastece_motorista() -> void:
	await _abastece("motorista")


func teste_abastece_encarregado() -> void:
	await _abastece("encarregado")


func teste_abastece_patrulheiro() -> void:
	await _abastece("P3")


## Moto da ROCAM: sem tecla C e com a operação aberta o turno todo, a pergunta aparece ao parar na bomba.
func teste_abastece_rocam() -> void:
	await _abastece("rocam")


func teste_sugestao_uma_vez() -> void:
	if not await _turno("P3"):
		return
	_vtr.entrar(Jogo.jogador, Quartel.assento_do_jogador())
	_vtr.combustivel = 0.3
	_menu({"Menos de um quarto": "Depois"})
	_menus.clear()
	Quartel.patrulha.minuto(Relogio.minutos)
	await quadros(5)
	igual(_perguntas("Menos de um quarto"), 0, "acima de um quarto não fala")
	_vtr.combustivel = 0.2
	for i in 3:
		Quartel.patrulha.minuto(Relogio.minutos)
		await quadros(5)
	igual(_perguntas("Menos de um quarto"), 1, "sugere uma vez por turno")
	conferir(Quartel.patrulha.rumo.get("tipo", "") != "posto", "recusou: segue a patrulha")


## Posto sem como chegar: a patrulha não fica presa esperando.
func teste_desiste_do_posto() -> void:
	if not await _turno("P2"):
		return
	_vtr.entrar(Jogo.jogador, Quartel.assento_do_jogador())
	conferir(await ate(func(): return Quartel.patrulha._embarcando.is_empty(), 15.0), "equipe a bordo")
	Quartel.patrulha._ir_ao_posto()
	_vtr.freeze = true
	await quadros(3)
	for i in Quartel.patrulha.ESPERA_NO_POSTO + 2:
		Quartel.patrulha.minuto(Relogio.minutos)
	conferir(Quartel.patrulha.rumo.get("tipo", "") == "cartao", "voltou ao cartão")
	_vtr.freeze = false
	# Chega perto e sempre para fora da bomba: também larga.
	Quartel.patrulha._ir_ao_posto()
	for i in Quartel.patrulha.TENTATIVAS_NO_POSTO + 2:
		_vtr.parar_ia()
		_vtr.linear_velocity = Vector3.ZERO
		Quartel.patrulha.minuto(Relogio.minutos)
	conferir(Quartel.patrulha.rumo.get("tipo", "") == "cartao", "não fica rodando atrás da bomba")


func teste_entrega_na_reserva() -> void:
	if not await _turno("P3"):
		return
	_vtr.combustivel = 0.05
	Quartel.patrulha.recolher()
	conferir(Quartel.entregou_na_reserva, "anotou a reserva na devolução")
	var d: Dictionary = Quartel.exportar()
	Quartel.entregou_na_reserva = false
	Quartel.importar(d)
	conferir(Quartel.entregou_na_reserva, "vai no save")
	d.erase("entregou_na_reserva")
	Quartel.importar(d)
	conferir(not Quartel.entregou_na_reserva, "save antigo carrega")
	for s: String in ["tanque_vazio", "sugere_posto", "abasteceu", "posto_cheio"]:
		conferir(Quartel.convivio.fala(s, "prado") != "", "há fala de " + s)


func teste_proximo_turno_comenta_uma_vez() -> void:
	await iniciar_partida()
	Quartel.entregou_na_reserva = true
	Carreira.funcao = "P3"
	var pontos: float = Carreira.pontos
	await _assumir()
	conferir(not Quartel.entregou_na_reserva, "comentou e esqueceu")
	igual(Carreira.pontos, pontos, "sem punição")


func teste_cartao_usa_os_lugares() -> void:
	await iniciar_partida()
	var vistos := {}
	for area: String in Dados.mapa().bairros:
		for n in 12:
			var t := {"posto": "patrulha", "area": area, "inicio": 1440 * n + 420, "fim": 1440 * n + 1140}
			var usados := []
			for m: Dictionary in Quartel.patrulha.criar_metas(t):
				igual(m.lugares.size(), m.pontos.size(), "um nome por ponto")
				for i in m.pontos.size():
					if m.lugares[i] == "":
						continue
					var l: String = m.lugares[i]
					conferir(not usados.has(l), "%s uma vez por turno" % l)
					usados.append(l)
					vistos[l] = true
					var p := Dados.vetor(m.pontos[i])
					conferir(Veiculos.na_rua(p), l + ": ponto na rua")
					var longe := p.distance_to(Dados.vetor(Dados.lugar(l).porta))
					conferir(longe < 12.0, "%s: ponto a %.0f m da porta" % [l, longe])
	for l: String in Lugares:
		conferir(vistos.has(l), l + " aparece no cartão")
