extends "res://testes/ocorrencias_viva_comum.gd"
## Rua viva: flagrante, roubado parado, câmera e o ritmo do turno.

const FLAGRANTES := ["roubo_pedestre", "furto_comercio", "briga_bar"]


## Flagrante montado a 60 m, já acontecendo. O convite do rádio aparece e fica sem resposta.
func _flagrante(tipo: String, dist := 60.0) -> bool:
	_zerar()
	Copom.automatico = false
	Interface.responder_teste = Callable()
	_ir(Mundo.calcada_perto(PONTO))
	await quadros(3)
	var pos: Vector3 = Mundo.calcada_perto(Jogo.jogador.global_position + Vector3(0, 0, dist))
	if not Ocorrencias.rua.forcar("flagrante", {"ocorrencia": tipo, "pos": pos, "ja": true}):
		erros.append(tipo + ": não começou")
		return false
	await quadros(30)
	Interface.responder_teste = _responder
	igual(_comecos, ["flagrante"], tipo + ": sinal")
	igual(Ocorrencias.ativa, {}, tipo + ": ainda não é do jogador")
	return true


func teste_flagrante_assumido() -> void:
	if not await _rua():
		return
	for tipo: String in FLAGRANTES:
		if not await _flagrante(tipo):
			continue
		var gente: Array = Ocorrencias.rua._ensaio.atores.values().map(func(a: Dictionary) -> Node3D: return a.no)
		_ir(Ocorrencias.rua.atual().pos + Vector3(8, 0, 2))
		conferir(await ate(func(): return Ocorrencias.ativa.get("estado", "") == "no_local", 3.0), tipo + ": virou ocorrência")
		igual(_fins, [["flagrante", "ocorrencia"]], tipo + ": fim do acontecimento")
		if Ocorrencias.roteiro == null:
			erros.append(tipo + ": sem cena")
			continue
		igual(Ocorrencias.roteiro.atores.values().map(func(a: Dictionary) -> Node3D: return a.no), gente, tipo + ": as mesmas pessoas")
		igual(Ocorrencias.ativa.dados.origem, "flagrante", tipo + ": origem")
		if await _jogar_cena(tipo):
			await _terminar(tipo)
			print("       %s nota %s" % [tipo, _ultimo.get("r", {}).get("nota")])
			conferir(_ultimo.r.nota >= 50, tipo + ": bom atendimento vale nota")


func teste_flagrante_ignorado() -> void:
	if not await _rua():
		return
	for tipo: String in FLAGRANTES:
		# De longe, até o fim.
		if await _flagrante(tipo):
			Relogio.avancar(23)
			await quadros(5)
			igual(Ocorrencias.rua.atual().get("fase"), "fim", tipo + ": o autor vai embora")
			Relogio.avancar(9)
			await quadros(5)
			igual(_fins, [["flagrante", "ignorado"]], tipo + ": de longe, sem cobrança")
			_limpo(tipo)
		# Visto de perto e largado.
		if await _flagrante(tipo):
			Ocorrencias.rua._ev.visto = true
			Ocorrencias.rua._ev.mais_perto = 30.0
			_ir(Mundo.calcada_perto(PONTO + Vector3(-120, 0, 60)))
			await ate(func(): return not _fins.is_empty(), 3.0)
			igual(_fins, [["flagrante", "abandonado"]], tipo + ": largado de perto")
			_limpo(tipo)


## Chegar depois de o autor correr ainda dá em ocorrência com fim.
func teste_flagrante_tarde() -> void:
	if not await _rua():
		return
	for tipo: String in FLAGRANTES:
		if not await _flagrante(tipo):
			continue
		Relogio.avancar(23)
		await quadros(60)
		_ir(Ocorrencias.rua.atual().pos + Vector3(4, 0, 1))
		conferir(await ate(func(): return Ocorrencias.ativa.get("estado", "") == "no_local", 3.0), tipo + ": virou ocorrência")
		if Ocorrencias.roteiro != null and await _jogar_cena(tipo + " tarde"):
			await _terminar(tipo + " tarde")


func teste_flagrante_comunicado() -> void:
	if not await _rua():
		return
	if await _flagrante("briga_bar"):
		conferir(Ocorrencias.pode_comunicar(), "dá para comunicar o que está à vista")
		Copom.automatico = true
		conferir(await Ocorrencias.comunicar(), "comunicou")
		igual(Ocorrencias.ativa.get("tipo"), "briga_bar", "comunicar assume")
		conferir(Ocorrencias.ativa.dados.comunicada and not Ocorrencias.pode_comunicar(), "uma vez só")
		Ocorrencias.encerrar({"exito": true, "nota": 80})
		await quadros(3)
		_limpo("comunicado")


## Nasce escondido e só acontece quando o jogador pode ver.
func teste_flagrante_nasce_escondido() -> void:
	if not await _rua():
		return
	var tentou := 0
	while not Ocorrencias.rua.forcar("flagrante") and tentou < 12:
		tentou += 1
		_ir(Mundo.calcada_perto(PONTO + Vector3(12.0 * tentou, 0, 0)))
		await quadros(10)
	conferir(not Ocorrencias.rua.atual().is_empty(), "achou lugar depois de %d" % tentou)
	if Ocorrencias.rua.atual().is_empty():
		return
	igual(Ocorrencias.rua.atual().fase, "preparo", "à espera")
	igual(_comecos, [], "sem sinal antes de ser visto")
	for a: Dictionary in Ocorrencias.rua._ensaio.atores.values():
		conferir(Ocorrencias.rua.escondido(a.no.global_position), "ninguém nasce à vista: " + a.id)
	Ocorrencias.rua.encerrar()
	igual(_fins, [], "o que ninguém viu acaba calado")
	_limpo("preparo")


func teste_roubado_parado() -> void:
	if not await _rua():
		return
	var v: Node3D = null
	for i in 10:
		if Ocorrencias.rua.forcar("roubado_parado"):
			v = Ocorrencias.rua.atual().veiculo
			break
		_ir(Mundo.calcada_perto(PONTO + Vector3(15.0 * i, 0, 0)))
		await quadros(10)
	conferir(v != null, "estacionou")
	if v == null:
		return
	igual(_comecos, [], "ninguém avisa")
	_ir(v.global_position + v.global_basis.x * 2.5)
	await quadros(5)
	await Copom.consultar_placa(v.ficha.placa)
	conferir(await ate(func(): return Ocorrencias.ativa.get("estado", "") == "no_local", 4.0), "a placa abriu a ocorrência")
	igual(_fins, [["roubado_parado", "ocorrencia"]], "fim do acontecimento")
	if Ocorrencias.roteiro == null:
		return
	igual(Ocorrencias.ativa.dados.origem, "patrulha", "origem")
	igual(Ocorrencias.roteiro.atores.carro.no, v, "o mesmo carro")
	igual(Veiculos.lista().filter(func(x: Node3D) -> bool: return x.ficha.placa == v.ficha.placa).size(), 1, "um carro só")
	# Save no meio: volta com a mesma placa.
	var placa: String = v.ficha.placa
	var d: Dictionary = JSON.parse_string(JSON.stringify(Ocorrencias.exportar()))
	igual(d.ativa.dados.placa, placa, "placa no save")
	if await _jogar_cena("roubado parado"):
		await _terminar("roubado parado")
	igual(Veiculos.consultar_placa(placa).situacao, "regular", "baixa na queixa")
	conferir(_ultimo.r.nota >= 60, "nota %s" % _ultimo.r.nota)


func teste_camera() -> void:
	if not await _rua():
		return
	conferir(Ocorrencias.rua.forcar("camera"), "soltou o carro")
	await quadros(5)
	var ev: Dictionary = Ocorrencias.rua.atual()
	igual(ev.get("fase"), "busca", "procurando")
	var d: float = ev.pos.distance_to(Jogo.jogador.global_position)
	conferir(d > 100.0 and d < 400.0, "a %.0f m" % d)
	Relogio.avancar(61)
	await quadros(5)
	igual(_fins, [["camera", "perdido"]], "prazo")
	_limpo("prazo")
	_zerar()
	conferir(Ocorrencias.rua.forcar("camera"), "de novo")
	await quadros(5)
	var v: Node3D = Ocorrencias.rua.atual().veiculo
	Eventos.abordagem_iniciada.emit(v)
	igual(_fins, [["camera", "achado"]], "parou o carro certo")
	conferir(is_instance_valid(v) and Ocorrencias.rua.veio_da_camera(v.ficha.placa), "a prisão sai com a origem da câmera")
	Eventos.abordagem_encerrada.emit(v, {})
	# Recusar não custa nada.
	_zerar()
	Copom.automatico = false
	Interface.responder_teste = func(_t: String, _x: String, ops: Array) -> int: return ops.size() - 1
	if Ocorrencias.rua.forcar("camera"):
		await ate(func(): return not _fins.is_empty(), 40.0)
		igual(_fins, [["camera", "recusado"]], "recusou")
		_limpo("recusa")


## Um dia inteiro de patrulha, minuto a minuto, sem atender nada.
func teste_ritmo() -> void:
	if not await _rua():
		return
	_escolha = ""
	Copom.automatico = false
	var r: Node = Ocorrencias.rua
	r._proximo = Relogio.minutos + 60
	var inicios: Array = []
	var anotar := func(ev: Dictionary) -> void: inicios.append([Relogio.minutos, ev.tipo])
	r.comecou.connect(anotar)
	for i in 1100:
		Relogio.avancar(1)
		Jogo.estado = Jogo.Estado.JOGANDO
		if i % 4 == 0:
			await quadros(1)
	r.comecou.disconnect(anotar)
	r.encerrar("cancelado")
	print("       em 1100 min: ", inicios.map(func(x: Array) -> String: return "%s+%d" % [x[1], x[0] - inicios[0][0]]))
	# Parado 18 h no mesmo lugar saem de 3 a 7, conforme o sorteio. O ritmo com a viatura rodando é do turno_vivo.
	conferir(inicios.size() >= 2 and inicios.size() <= 18, "%d acontecimentos" % inicios.size())
	for i in range(1, inicios.size()):
		conferir(inicios[i][0] - inicios[i - 1][0] >= 55, "intervalo de %d min" % (inicios[i][0] - inicios[i - 1][0]))
	_limpo("ritmo")


## O que ninguém viu mantém a vez; o que aconteceu passa a vez.
func teste_quem_nao_foi_visto_tenta_de_novo() -> void:
	if not await _rua():
		return
	_escolha = ""
	var r: Node = Ocorrencias.rua
	r._vez = "denuncia"
	r._tentou = 0
	conferir(r.forcar("flagrante") or r.atual().is_empty(), "montou ou não achou lugar")
	r._ultimo_tipo = ""
	r.encerrar()
	igual(r._ultimo_tipo, "", "cena que ninguém viu não conta como a última")
	igual(r._vez, "denuncia", "nem gasta a vez")
	r._proximo = Relogio.minutos
	r.minuto()
	if not r.atual().is_empty():
		igual(r.atual().tipo, "denuncia", "a vez é do sorteado")
		igual(r._vez, "", "aconteceu: a vez passa")
		r.encerrar("ignorado")
	# Depois de três tentativas em branco há outro sorteio.
	r._vez = "camera"
	r._tentou = r.TENTATIVAS
	r._ultimo_tipo = "camera"
	r._proximo = Relogio.minutos
	r.minuto()
	conferir(r._vez != "camera" and r.atual().get("tipo", "") != "camera", "sorteou outro")
	r.encerrar("cancelado")


## Preso ao volante do roubado: queixa baixada, carro recolhido longe dos olhos, BO igual.
func teste_prisao_recupera_o_carro() -> void:
	if not await _rua():
		return
	var ficha: Dictionary = Veiculos.roubado_fora_de_cena()
	var v: Node3D = Veiculos.estacionar_perto(ficha, Jogo.jogador.global_position)
	conferir(v != null, "carro em cena")
	if v == null:
		return
	var preso: Node3D = Populacao.criar(Populacao.nova_ficha("suspeito"), Jogo.jogador.global_position + Vector3(1.5, 0, 0), "teste")
	conferir(Ocorrencias.conduzir_ao_dp(preso, "receptação", "Condutor de carro com queixa.", {"placa": ficha.placa}), "conduz")
	igual(Veiculos.consultar_placa(ficha.placa).situacao, "regular", "baixa na queixa")
	conferir(not Veiculos.roubados_do_dia().any(func(f: Dictionary) -> bool: return f.placa == ficha.placa), "fora da lista do dia")
	igual(Ocorrencias.ativa.dados.fatos.natureza, "receptação", "o BO continua sendo de receptação")
	await quadros(40)
	conferir(is_instance_valid(v), "não some com a equipe ao lado")
	_ir(Mundo.calcada_perto(PONTO + Vector3(0, 0, 160)))
	conferir(await ate(func(): return Veiculos.por_placa(ficha.placa) == null, 3.0), "recolhido depois que a equipe saiu")
	await _terminar("prisão no roubado")
