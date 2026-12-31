extends "res://testes/caso.gd"

const Fonetico := preload("res://copom/fonetico.gd")
const Efetivo := preload("res://copom/efetivo.gd")


func _init() -> void:
	limite_segundos = 60.0


## Partida na rua, de serviço, relógio parado para o teste mandar no tempo.
func _de_servico(hora: int = 10) -> void:
	await iniciar_partida()
	Mundo.sair_interior()
	Relogio.reiniciar(hora, 0)
	Relogio.correndo = false
	Quartel.em_servico = true
	Quartel.turno_atual = {"inicio": 0, "fim": 100000, "posto": "patrulha", "viatura": "M-57210"}
	Eventos.servico_iniciado.emit(Quartel.turno_atual)
	Copom.automatico = false
	Copom.experiencia = 0
	await quadros(2)


func _oc(prioridade: int = 2) -> Dictionary:
	return {"id": 77, "tipo": "furto", "natureza": "furto em comércio", "pos": Vector3(60, 0, 4), "endereco": "Rua X, nº 10",
		"bairro": "centro", "prioridade": prioridade, "estado": "nova", "dados": {}}


func _responder(lista: Array[int]) -> void:
	Interface.respostas_teste.assign(lista)


## Deixa passar minutos de jogo um a um, dando quadros para a cena andar.
func _minutos(n: int) -> void:
	for i in n:
		Relogio.avancar(1)
		await quadros(1)


func teste_fonetico() -> void:
	igual(Copom.fonetico("ABC1D23"), "Alfa Bravo Charlie uno Delta dois três", "placa Mercosul")
	igual(Copom.fonetico("wxy-6j90"), "Whiskey X-ray Yankee meia Juliett nove zero", "minúsculas, hífen e meia")
	igual(Copom.fonetico("KQZ4578"), "Kilo Quebec Zulu quatro cinco sete oito", "placa antiga")


func teste_transcricoes_erradas() -> void:
	for nivel in 4:
		for i in 60:
			var placa := ["ABC1D23", "MNM6A66", "AAA1A11", "SFZ0Q99"][i % 4] as String
			var lista := Fonetico.erradas(placa, 3, nivel)
			igual(lista.size(), 3, "três erradas para %s" % placa)
			var textos := {Fonetico.falar(placa): true}
			for e in lista:
				conferir(not textos.has(e.texto), "repetida: %s" % e.texto)
				textos[e.texto] = true


func teste_dialogos_completos() -> void:
	var d: Dictionary = Dados.ler("res://copom/dados/dialogos.json")
	for id in d.falas:
		var f: Dictionary = d.falas[id]
		conferir(f.certas.size() >= 1, "certa em " + id)
		conferir(f.erradas.filter(func(e: Dictionary) -> bool: return int(e.n) <= 1).size() >= 2, "duas erradas de novato em " + id)
		for e in f.erradas:
			conferir(e.has("t") and e.has("c"), "errada com correção em " + id)
			conferir(not f.certas.has(e.t), "errada igual à certa em " + id)
	for chave in d.copom:
		for t in d.copom[chave]:
			conferir(t.length() < 175, "não cabe no visor: " + t)


func teste_efetivo_por_hora_e_reforco() -> void:
	var ef := Efetivo.new()
	conferir(ef.total(8) > ef.total(20) and ef.total(20) > ef.total(3), "manhã > noite > madrugada")
	Relogio.reiniciar(9, 0)
	var antes: Dictionary = ef.distribuicao()
	igual(antes.values().reduce(func(a: int, b: int) -> int: return a + b), ef.total(9), "soma do efetivo")
	for i in 4:
		ef.registrar_crime({"tipo": "roubo", "natureza": "roubo a pedestre", "bairro": "centro", "endereco": "Rua %d" % i})
	ef.registrar_crime({"tipo": "roubo", "natureza": "roubo a pedestre", "bairro": "centro", "endereco": "Rua 1"})
	igual(ef.roubos[Relogio.dia()].centro, 4, "a mesma ocorrência não conta duas vezes")
	ef.registrar_crime({"tipo": "perturbacao", "natureza": "som alto", "bairro": "vila_aurora"})
	Relogio.minutos += 1440
	ef.virar_dia(Relogio.dia())
	conferir(ef.reforcos.has("centro") and not ef.reforcos.has("vila_aurora"), "só o centro ganha reforço")
	igual(ef.distribuicao().centro, antes.centro + 2, "duas viaturas a mais")
	var volta := Efetivo.new()
	volta.importar(JSON.parse_string(JSON.stringify(ef.exportar())))
	igual(volta.distribuicao(), ef.distribuicao(), "reforço sobrevive ao save")
	igual(volta.roubos.keys(), ef.roubos.keys(), "dias como número")
	Relogio.minutos += 3 * 1440
	ef.virar_dia(Relogio.dia())
	conferir(ef.reforcos.is_empty(), "reforço acaba")


func teste_apoio_depende_de_efetivo() -> void:
	Relogio.reiniciar(3, 0)
	var ef := Efetivo.new()
	var todas := ef.viaturas()
	conferir(not ef.escolher(Vector3.ZERO, 1).viaturas.is_empty(), "com efetivo livre, vai")
	for v in todas:
		ef.empenhadas[v.prefixo] = Relogio.minutos + 60
	var r := ef.escolher(Vector3.ZERO, 2)
	conferir(r.viaturas.is_empty() and r.espera, "normal espera")
	r = ef.escolher(Vector3.ZERO, 1)
	conferir(r.viaturas.is_empty() and not r.espera, "baixa é negada")
	Relogio.minutos += 61
	igual(ef.escolher(Vector3.ZERO, 3).viaturas.size(), 2, "urgente leva duas quando liberam")
	conferir(ef.tempo(400, 1) > ef.tempo(400, 3) and ef.tempo(400, 3) > ef.tempo(50, 3), "prioridade e distância mudam o tempo")


func teste_despacho_aceito() -> void:
	await _de_servico()
	_responder([0, 0])
	var oc := _oc()
	conferir(await Copom.despachar(oc), "aceitou")
	igual(Copom.nota, 100, "sem desconto")
	igual(oc.dados.nota_radio, 100, "nota da ocorrência")
	igual(Copom.resumo_turno().aceitas, 1, "contou")
	conferir(not Copom.radio_aberto(), "guardou o rádio")


func teste_despacho_codigo_errado_desconta() -> void:
	await _de_servico()
	_responder([1, 2])
	var oc := _oc()
	conferir(await Copom.despachar(oc), "código errado ainda aceita")
	igual(Copom.nota, 90, "100, 95, 90")
	igual(Copom.erros.chamada, 1, "erro na chamada")
	igual(Copom.erros.codigo, 1, "erro de código")
	igual(oc.dados.nota_radio, 70, "pesa na ocorrência")


func teste_despacho_recusas() -> void:
	await _de_servico()
	_responder([0, 3, 0])
	conferir(not await Copom.despachar(_oc()), "recusou")
	igual(Copom.nota, 90, "motivo falso desconta")
	Quartel.turno_atual.fim = Relogio.minutos + 20
	_responder([0, 3, 2])
	conferir(not await Copom.despachar(_oc()), "recusou no fim do turno")
	igual(Copom.nota, 90, "motivo verdadeiro não desconta")
	igual(Copom.resumo_turno().recusadas, 2, "duas recusas")
	igual(Copom.resumo_turno().recusas_sem_motivo, 1, "uma sem motivo")


func teste_despacho_perdido_por_demora() -> void:
	await _de_servico()
	Engine.time_scale = 12.0
	var aceitou: bool = await Copom.despachar(_oc())
	Engine.time_scale = 1.0
	conferir(not aceitou, "ninguém respondeu")
	igual(Copom.perdidas, 1, "perdida")
	igual(Copom.erros.demora, 2, "duas chamadas sem resposta")


func teste_fora_de_servico() -> void:
	await _de_servico()
	Quartel.em_servico = false
	conferir(not await Copom.despachar(_oc()), "sem despacho de folga")
	Copom.abrir_radio()
	conferir(not Copom.radio_aberto(), "sem rádio de folga")


func teste_placa() -> void:
	await _de_servico()
	Veiculos.registro["ABC1D23"] = {"placa": "ABC1D23", "modelo": "hatch", "cor": "prata", "ano": 2019, "situacao": "roubado"}
	var vistas := []
	var ouvir := func(p: String, r: Dictionary) -> void: vistas.append([p, r.consta])
	Eventos.placa_consultada.connect(ouvir)
	_responder([0, 0])
	var r: Dictionary = await Copom.consultar_placa("abc1d23")
	igual(r.get("situacao"), "roubado", "situação")
	igual(Copom.nota, 100, "leitura certa")
	igual(Copom.contatos, 1, "conta como contato")
	conferir(Copom.historico[-1].texto.contains("roubo"), "COPOM avisou: " + Copom.historico[-1].texto)
	# Leitura errada (índice 2 = outra placa) e depois a certa. O contato já está aberto.
	_responder([2, 0])
	r = await Copom.consultar_placa("ABC1D23")
	Eventos.placa_consultada.disconnect(ouvir)
	conferir(r.consta, "acertou na segunda")
	igual(Copom.erros.placa, 1, "leitura errada desconta")
	igual(vistas.size(), 3, "três consultas anunciadas")
	igual(vistas[1][1], false, "a errada não consta")
	conferir(not Veiculos.registro["ABC1D23"].has("consta"), "não suja o registro")


func teste_apoio_chega_de_verdade() -> void:
	await _de_servico()
	var pedidos := []
	var ouvir := func(p: Dictionary) -> void: pedidos.append(p)
	Eventos.apoio_chegou.connect(ouvir)
	_responder([0, 0])
	await Copom.pedir_apoio("reforço no local", 2)
	igual(Copom.apoio.pedidos.size(), 1, "pedido na fila")
	var p: Dictionary = Copom.apoio.pedidos[0]
	igual(p.estado, "a_caminho", "a caminho")
	conferir(p.chega_em > Relogio.minutos, "leva tempo")
	for i in 60:
		if not pedidos.is_empty():
			break
		await _minutos(1)
		await quadros(20)
	Eventos.apoio_chegou.disconnect(ouvir)
	conferir(not pedidos.is_empty(), "chegou")
	if pedidos.is_empty():
		return
	igual(pedidos[0].motivo, "reforço no local", "motivo preservado")
	igual(pedidos[0].pms.size(), 2, "dois PMs")
	conferir(pedidos[0].pms.all(func(n: Node) -> bool: return n.ficha.papel == "policial"), "são policiais")
	if Veiculos.has_method("ponto_de_partida"):
		igual(pedidos[0].carros.size(), 1, "uma viatura na rua")
	Copom.apoio.dispensar()
	igual(Copom.apoio.pedidos.size(), 0, "dispensado")


func teste_qth_errado_e_correcao() -> void:
	await _de_servico()
	_responder([0, 1])
	await Copom.pedir_apoio("reforço no local", 2)
	igual(Copom.erros.qth, 1, "QTH errado")
	igual(Copom.nota, 90, "desconta 10")
	var p: Dictionary = Copom.apoio.pedidos[0]
	conferir(p.pos.distance_to(Copom.posicao_jogador()) > 40.0, "apoio indo para o lugar errado")
	for i in 80:
		if p.estado == "perdido":
			break
		await _minutos(1)
		await quadros(10)
	igual(p.estado, "perdido", "ninguém no local")
	# Q, "Informar QTH" (2ª linha), certo, encerrar (1ª linha), certo.
	_responder([1, 0, 0, 0])
	Copom.abrir_radio()
	conferir(await ate(func() -> bool: return not Copom.em_conversa(), 8.0), "menu terminou")
	igual(p.estado, "a_caminho", "corrigiu a rota")
	conferir(p.pos.distance_to(Copom.posicao_jogador()) < 5.0, "agora para cá")


func teste_menu_sem_qap_desconta() -> void:
	await _de_servico()
	# Informar situação sem chamar; depois encerrar certo.
	_responder([4, 0, 0, 0])
	Copom.abrir_radio()
	conferir(await ate(func() -> bool: return not Copom.em_conversa(), 8.0), "menu terminou")
	igual(Copom.nota, 95, "sem QAP: 100 para 95")
	igual(Copom.erros.chamada, 1, "erro de chamada")


func teste_partida_acaba_no_meio() -> void:
	await _de_servico()
	var fim := {"valor": null}
	var f := func() -> void: fim.valor = await Copom.despachar(_oc())
	f.call()
	await quadros(90)
	conferir(Copom.radio_aberto(), "COPOM chamando")
	Eventos.fim_de_jogo.emit("teste")
	await quadros(5)
	igual(fim.valor, false, "despacho saiu limpo")
	conferir(not Copom.radio_aberto() and not Copom.em_conversa(), "canal livre")


func teste_tecla_responde_e_consome() -> void:
	await _de_servico()
	Copom.abrir_radio()
	await quadros(20)
	conferir(Copom.radio_aberto(), "abriu")
	conferir(Jogo.controle_livre(), "não trava o jogador")
	var e := InputEventKey.new()
	e.physical_keycode = KEY_Q
	e.pressed = true
	Input.parse_input_event(e)
	conferir(await ate(func() -> bool: return not Copom.radio_aberto(), 3.0), "Q guarda")
	igual(Copom.nota, 100, "abrir e guardar sem falar não custa")
	igual(Copom.contatos, 0, "nem conta como contato")


func teste_salvar_carregar() -> void:
	await _de_servico()
	_responder([0, 1])
	await Copom.pedir_apoio("reforço no local", 2)
	var d: Dictionary = JSON.parse_string(JSON.stringify(Copom.exportar()))
	Copom.novo_jogo()
	igual(Copom.nota, 100, "zerou")
	Copom.importar(d)
	igual(Copom.nota, 90, "nota voltou")
	igual(Copom.erros.qth, 1, "erros voltaram")
	igual(Copom.apoio.pedidos.size(), 1, "apoio a caminho voltou")
	conferir(Copom.apoio.pedidos[0].pos is Vector3, "posição restaurada")


func teste_rede_de_fundo() -> void:
	await _de_servico()
	var vistas := {}
	for i in 22:
		var falas: Array = Copom._rede.sortear()
		conferir(falas.size() >= 1, "tem fala")
		for f in falas:
			conferir(not (f[0] + f[1]).contains("{"), "sobrou lacuna: " + f[1])
		vistas[falas[0][1] + str(falas.size())] = true
	conferir(vistas.size() >= 18, "variada: %d" % vistas.size())


func teste_190_de_folga() -> void:
	await _de_servico()
	Quartel.em_servico = false
	var p: Dictionary = await Copom.ligar_190("briga em via pública", Copom.posicao_jogador())
	conferir(p.estado in ["a_caminho", "espera"], "chamado registrado")
	igual(Copom.nota, 100, "telefone não mexe na nota do rádio")
	var app: Control = load("res://copom/app_190.gd").new()
	add_child(app)
	await quadros(2)
	conferir(app.get_child_count() >= 6, "app com opções")


func teste_responde_por_texto() -> void:
	await _de_servico()
	Interface.respostas_teste.clear()
	Interface.responder_teste = func(_titulo: String, _texto: String, opcoes: Array) -> int:
		for i in opcoes.size():
			if opcoes[i].texto.begins_with("QSL") or opcoes[i].texto.begins_with("QAP"):
				return i
		return -1
	var inicio := Time.get_ticks_msec()
	var aceitou: bool = await Copom.despachar(_oc())
	Interface.responder_teste = Callable()
	conferir(aceitou, "aceitou pelo texto")
	conferir(Time.get_ticks_msec() - inicio < 8000, "sem esperar o tempo do rádio")


## Ocorrência de verdade: gerador -> rádio respondido pelo jogador -> ocorrência ativa -> apoio com viatura e PMs reais.
func teste_ocorrencia_real_pelo_radio() -> void:
	await _de_servico()
	_responder([0, 0])
	var oc: Dictionary = Ocorrencias.criar("roubo_pedestre", Mundo.calcada_perto(Vector3(-60, 0, -60)))
	conferir(await ate(func() -> bool: return not Ocorrencias.ativa.is_empty(), 20.0), "ficou ativa pelo rádio")
	igual(oc.get("estado"), "aceita", "aceita")
	conferir(Copom.historico.any(func(h: Dictionary) -> bool: return h.texto.contains(oc.endereco)), "COPOM passou o endereço")
	conferir(Copom.historico.any(func(h: Dictionary) -> bool: return h.texto.to_lower().contains(oc.dados.despacho.to_lower().substr(0, 20))), "COPOM passou os detalhes")
	igual(oc.dados.nota_radio, 100, "nota do rádio na ocorrência")
	_responder([0, 0])
	await Copom.pedir_apoio("condução de detido", 2)
	conferir(Copom.apoio.a_caminho("condução de detido"), "apoio pedido com ocorrência aberta")
	Ocorrencias.abandonar()


func teste_roubos_de_fundo_contam() -> void:
	await _de_servico()
	for i in 2:
		Ocorrencias._registrar_fundo("roubo_pedestre", "vila_operaria", "Rua %d" % i)
	Copom.efetivo.contar_fundo()
	Copom.efetivo.contar_fundo()
	igual(Copom.efetivo.roubos[Relogio.dia()].vila_operaria, 2, "dois roubos, uma vez cada")
