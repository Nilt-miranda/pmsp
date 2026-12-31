extends Node
## CONTRATO do agente `copom`: rádio, códigos Q, consulta de placa, apoio, despacho.
## despachar, consultar_placa e consultar_pessoa são corrotinas: chame com await.
## prioridade: 1 = pode esperar, 2 = normal, 3 = urgente.
## Modo simples (padrão): o jogador decide O QUE fazer e o policial fala certo sozinho. O modo completo, com a escolha
## de cada fala e código Q, liga nas opções ("radio_completo"). No simples a conversa também é curta: sem chamada antes
## do assunto, sem o COPOM perguntar o que o policial já pode dizer, e o rádio se guarda sozinho no fim.
## Em teste: `Copom.automatico = true` responde tudo certo na hora, sem tela. Com
## Interface.respostas_teste preenchido, cada pergunta do rádio consome um índice e a opção 0 é a certa.

## Pedido de apoio que não será atendido (sem efetivo, ou QTH nunca confirmado).
signal apoio_negado(pedido: Dictionary)

const Radio := preload("res://copom/radio.gd")
const Efetivo := preload("res://copom/efetivo.gd")
const Apoio := preload("res://copom/apoio.gd")
const Rede := preload("res://copom/rede.gd")
const Fonetico := preload("res://copom/fonetico.gd")
const Tira := preload("res://copom/tira.gd")
const App190 := preload("res://copom/app_190.gd")

const DESCONTO := {"chamada": 5, "codigo": 5, "demora": 5, "qth": 10, "placa": 5, "situacao": 5}
## Segundos reais em que o contato segue aberto com o rádio guardado.
const SEGUNDOS_CONTATO := 25.0
const HISTORICO_MAX := 60
## Segundos reais em que o convite para comunicar fica na tela. Depois disso o assunto segue no menu do rádio.
const SEGUNDOS_COMUNICAR := 25.0
## Se ninguém encerrar o aviso da câmera, ele vence sozinho (minutos de jogo).
const MINUTOS_CAMERA := 60

var automatico := false
## [{"hora", "quem", "texto"}], do mais antigo ao mais novo.
var historico: Array = []
## Nota da comunicação no turno: começa em 100 e só cai.
var nota := 100
var erros := {}
var contatos := 0
var aceitas := 0
var recusadas := 0
var recusas_sem_motivo := 0
var perdidas := 0
## Contatos de toda a carreira: decide a dificuldade.
var experiencia := 0

var efetivo := Efetivo.new()
var apoio: Node
var _radio: CanvasLayer
var _rede: Node
## Muda quando a partida acaba, recomeça ou o turno termina: await antigo percebe e sai.
var _geracao := 0
var _ocupado := false
var _menu_ocioso := false
var _interrompido := false
var _exige_livre := false
var _contato := 0.0
## Respiro depois de guardar o rádio: o COPOM não chama em cima da conversa que acabou.
var _silencio := 0.0
var _erros_no_contato := 0
var _falou := false
var _contatos_ruins := 0
var _ultimo_qth := {}
var _chegada_informada := true
var _encerrada_pendente := false
var _oc_despacho := {}
## Ocorrência com o convite "Q comunica" na tela. Vazio = nenhum.
var _a_comunicar := {}
var _apertou_comunicar := false
## O jogador já escolheu comunicar no menu do Q: o próximo comunicar() não convida de novo.
var _escolheu_comunicar := false
var _tira_comunicar := Tira.new("Q")
## Aviso de câmera que o jogador aceitou procurar: {"placa", "ate"}.
var _camera := {}
var _tira_camera := Tira.new()


func _ready() -> void:
	_zerar_turno()
	_radio = Radio.new()
	_radio.pode_ler = _pode_mostrar
	add_child(_radio)
	apoio = Apoio.new()
	add_child(apoio)
	_rede = Rede.new()
	add_child(_rede)
	Eventos.jogo_iniciado.connect(func(_novo: bool) -> void: _interromper())
	Eventos.fim_de_jogo.connect(func(_motivo: String) -> void: _interromper())
	Eventos.servico_iniciado.connect(func(_turno: Dictionary) -> void: _interromper(); _zerar_turno())
	Eventos.servico_encerrado.connect(func(_resumo: Dictionary) -> void: _interromper())
	Eventos.ocorrencia_criada.connect(efetivo.registrar_crime)
	Eventos.ocorrencia_aceita.connect(func(_oc: Dictionary) -> void: _chegada_informada = true; _encerrada_pendente = false)
	Eventos.ocorrencia_chegada.connect(_ao_chegar_ocorrencia)
	Eventos.ocorrencia_encerrada.connect(_ao_encerrar_ocorrencia)
	Relogio.dia_passou.connect(efetivo.virar_dia)
	Relogio.minuto_passou.connect(func(m: int) -> void: if m % 30 == 0: efetivo.contar_fundo())
	Relogio.minuto_passou.connect(_conferir_camera)
	Interface.registrar_hud("copom_camera", _tira_camera, "inf_dir")
	Interface.registrar_hud("copom_comunicar", _tira_comunicar, "inf_dir")
	Interface.registrar_app("190", "190", func() -> Control: return App190.new())


func _process(delta: float) -> void:
	if Jogo.estado == Jogo.Estado.MENU and _ocupado:
		_interromper()
	if _contato > 0.0 and not _ocupado:
		_contato -= delta
	_silencio = maxf(0.0, _silencio - delta)


func _unhandled_input(evento: InputEvent) -> void:
	if evento.is_action_pressed("radio") and not evento.is_echo() and Jogo.controle_livre():
		get_viewport().set_input_as_handled()
		if not _a_comunicar.is_empty() and not _ocupado:
			_apertou_comunicar = true
		else:
			abrir_radio()


# ---------- contrato ----------

## Fala no rádio com registro no histórico e legenda. quem: "COPOM", prefixo da viatura...
func transmitir(quem: String, texto: String) -> void:
	if quem in ["Viatura", Jogo.nome_guerra, str(Quartel.turno_atual.get("viatura", ""))]:
		quem = vtr() # os outros sistemas falam pela viatura do jogador
	historico.append({"hora": Relogio.texto_hora(), "quem": quem, "texto": texto})
	if historico.size() > HISTORICO_MAX:
		historico.pop_front()
	_falou = _falou or (_ocupado and quem == vtr())
	_radio.mostrar_fala(quem, texto, quem == vtr())
	Eventos.radio_transmitido.emit(quem, texto)


## Oferece a ocorrência ao jogador pelo rádio; devolve true se aceitou (QSL).
## false: fora de serviço, recusou, não respondeu ou estava ocupado demais para ser chamado.
func despachar(oc: Dictionary) -> bool:
	if not Quartel.em_servico or Jogo.jogador == null:
		return false
	var dados: Dictionary = oc.get_or_add("dados", {})
	if automatico:
		aceitas += 1
		dados["nota_radio"] = 100
		return true
	var g := _geracao
	if not await _pegar_canal(40.0, true):
		return false
	_oc_despacho = oc
	dados["nota_radio"] = 100
	Audio.tocar("radio_chamada")
	var aceitou := await _conversa_despacho(oc, g)
	_oc_despacho = {}
	if g != _geracao:
		return false
	await _guardar_radio()
	return aceitou and g == _geracao


## Abre a tela do rádio (tecla Q).
func abrir_radio() -> void:
	if _ocupado or Jogo.jogador == null:
		return
	if not Quartel.em_servico:
		Interface.notificar("O HT fica no batalhão. De folga, use o 190 no celular.", "radio")
		return
	_ocupado = true
	_exige_livre = true
	_interrompido = false
	_radio.estado_rede = _texto_estado()
	_radio.abrir()
	Audio.tocar("radio_abre")
	_gesto("radio")
	await _menu(_geracao)


## Pede apoio. Demora conforme distância, efetivo, horário e qualidade do QTH informado.
func pedir_apoio(motivo: String, prioridade: int = 1) -> void:
	if Jogo.jogador == null:
		return
	if not Quartel.em_servico:
		await ligar_190(motivo, posicao_jogador())
		return
	if automatico:
		apoio.pedir(motivo, prioridade, qth_atual())
		return
	var g := _geracao
	if not await _pegar_canal(20.0, false):
		return
	if await _garantir_contato(g):
		await _conversa_apoio(motivo, prioridade, g)
	if g == _geracao:
		await _guardar_radio()


## Consulta falada: resultado também sai por Eventos.placa_consultada.
## Devolve a ficha da placa FALADA, com "placa_falada" e "consta". {} = desistiu ou não teve resposta.
func consultar_placa(placa: String) -> Dictionary:
	if automatico:
		return _resultado_placa(placa)
	if not Quartel.em_servico:
		return await _placa_por_telefone(placa)
	var g := _geracao
	if not await _pegar_canal(20.0, false):
		return {}
	var r := {}
	if await _garantir_contato(g):
		r = await _conversa_placa(placa, "", g)
	if g == _geracao:
		await _guardar_radio()
	return r


## O jogador informa ao COPOM o que encontrou na rua. Mostra "Q comunica" por uns segundos, sem abrir o rádio nem prender
## as teclas das armas. No modo simples, Q resolve tudo; no completo, abre a escolha da fala.
## true: o COPOM ficou sabendo (oc.dados.comunicada). false: não quis ou não deu tempo; não custa nada e o assunto fica no menu do Q.
## direto = true pula o convite: use quando o jogador já escolheu comunicar numa conversa.
## oc.dados.repassar = true: não é o jogador que vai atender, o COPOM manda outra viatura.
func comunicar(oc: Dictionary, direto: bool = false) -> bool:
	if oc.is_empty() or not Quartel.em_servico or Jogo.jogador == null:
		return false
	var dados: Dictionary = oc.get_or_add("dados", {})
	if dados.get("comunicada", false):
		return true
	if automatico:
		dados["comunicada"] = true
		dados.get_or_add("nota_radio", 100)
		return true
	var g := _geracao
	direto = direto or _escolheu_comunicar
	_escolheu_comunicar = false
	if not direto and not _testando() and not await _convidar(oc, g):
		return g == _geracao and dados.get("comunicada", false)
	if simples():
		return await _comunicar_sem_tela(oc, g)
	if not await _pegar_canal(20.0, false):
		return false
	var foi := false
	if await _garantir_contato(g):
		foi = await _conversa_comunicar(oc, g)
	if g == _geracao:
		await _guardar_radio()
	return foi


## Câmera pegou um roubado rodando. ficha: a do veículo; endereco: onde passou; sentido: "norte", "Vila Aurora"...
## true se o jogador vai procurar: a placa fica no canto da tela até encerrar_camera(). Recusar ou não responder não custa nada.
func avisar_camera(ficha: Dictionary, endereco: String, sentido: String) -> bool:
	if not Quartel.em_servico or Jogo.jogador == null or str(ficha.get("placa", "")) == "":
		return false
	if automatico:
		_ligar_camera(ficha, endereco, sentido)
		return true
	var g := _geracao
	if not await _pegar_canal(40.0, true):
		return false
	Audio.tocar("radio_chamada")
	var vai := await _conversa_camera(ficha, endereco, sentido, g)
	if g != _geracao:
		return false
	if vai:
		_ligar_camera(ficha, endereco, sentido)
	await _guardar_radio()
	return vai and g == _geracao


## O acontecimento da câmera acabou (achou, perdeu ou venceu o prazo): tira a placa da tela.
func encerrar_camera() -> void:
	_camera = {}
	_tira_camera.visible = false
	_radio.lembrete = ""


## "ABC1D23" -> "Alfa Bravo Charlie uno Delta dois três"
func fonetico(placa: String) -> String:
	return Fonetico.falar(placa)


# ---------- extras usados por outros sistemas ----------

## Consulta de pessoa. ficha = {} quando o nome dado não existe.
func consultar_pessoa(nome: String, documento: String, ficha: Dictionary) -> Dictionary:
	var r := {"encontrado": not ficha.is_empty(), "procurado": ficha.get("procurado", false),
		"motivo": ficha.get("motivo_procurado", ""), "antecedentes": ficha.get("antecedentes", [])}
	if automatico or Jogo.jogador == null or not Quartel.em_servico:
		return r
	var g := _geracao
	if not await _pegar_canal(20.0, false):
		return r
	if await _garantir_contato(g):
		var dita := documento if documento != "" else "não apresentado"
		transmitir(vtr(), str(_d().jogador.pessoa).format({"nome": nome, "documento": dita}))
		await _consulta_demora(5.0, g)
		if g == _geracao:
			var chave := "pessoa_nada"
			if not r.encontrado:
				chave = "pessoa_nao_existe"
			elif r.procurado:
				chave = "pessoa_procurado"
			elif not r.antecedentes.is_empty():
				chave = "pessoa_antecedentes"
			await _copom(chave, {"motivo": r.motivo, "antecedentes": str(r.antecedentes[0] if not r.antecedentes.is_empty() else "").to_lower()}, g)
	if g == _geracao:
		await _guardar_radio()
	return r


## Jogador à paisana chama a PM pelo telefone. Quem liga já diz onde está.
func ligar_190(motivo: String, pos: Vector3, prioridade: int = 2) -> Dictionary:
	var g := _geracao
	var qth := {"pos": pos, "endereco": Mundo.endereco_em(pos), "certo": true, "atraso": 2}
	if not automatico:
		Interface.legenda("190", "Polícia Militar, emergência. Qual o endereço?", 3.0)
		await _esperar(1.8, g)
		if g != _geracao:
			return {}
	var pedido: Dictionary = apoio.pedir(motivo, prioridade, qth, "190")
	var texto := "Viatura a caminho de %s. Uns %d minutos." % [qth.endereco, apoio.falta(pedido)]
	if pedido.estado == "espera":
		texto = "Registrado. Sem viatura agora; mando assim que liberar uma."
	elif pedido.estado == "negado":
		texto = "Registrado, mas não tenho viatura para isso agora. Se piorar, ligue de novo."
	Interface.legenda("190", texto, 5.0)
	return pedido


func radio_aberto() -> bool:
	return _radio != null and _radio.aberto


func reforcos_ativos() -> Array:
	var saida := []
	for b in efetivo.reforcos:
		saida.append({"bairro": b, "nome": Dados.mapa().bairros[b].nome, "viaturas": int(efetivo.reforcos[b].viaturas), "ate": int(efetivo.reforcos[b].ate)})
	return saida


func distribuicao() -> Dictionary:
	return efetivo.distribuicao()


## Comunicação do turno atual ou, depois de encerrado, do último.
func resumo_turno() -> Dictionary:
	return {"nota": nota, "contatos": contatos, "erros": erros.duplicate(), "aceitas": aceitas, "recusadas": recusadas,
		"recusas_sem_motivo": recusas_sem_motivo, "perdidas": perdidas}


## Prefixo falado da viatura do jogador: "57210".
func vtr() -> String:
	return curto(str(Quartel.turno_atual.get("viatura", "M-57210")))


func curto(prefixo: String) -> String:
	if prefixo == "":
		return "57210"
	return prefixo.get_slice("-", prefixo.get_slice_count("-") - 1)


## Onde o jogador está na rua (dentro de um interior, a porta dele).
func posicao_jogador() -> Vector3:
	if Jogo.jogador == null:
		return Vector3.ZERO
	if Mundo.em_interior():
		return Dados.vetor(Dados.lugar(Mundo.interior_atual).porta)
	return Jogo.jogador.global_position


func qth_atual() -> Dictionary:
	var p := posicao_jogador()
	return {"pos": p, "endereco": Mundo.endereco_em(p), "certo": true, "atraso": 0}


## Fala de outro posto da rede, sem conversa com o jogador. chave: ver dialogos.json, "copom".
func na_rede(quem: String, chave: String, ctx: Dictionary = {}) -> void:
	transmitir(quem, _formatar(str(_d().copom[chave].pick_random()), ctx))


## 0 novato a 3 veterano. Dois contatos ruins seguidos aliviam um nível.
func nivel() -> int:
	var xp: int = experiencia + int(Carreira.ocorrencias_atendidas) * 2
	var n := 0
	for corte in [8, 25, 60]:
		n += int(xp >= corte)
	return maxi(0, n - int(_contatos_ruins >= 2))


# ---------- conversa ----------

func _d() -> Dictionary:
	return Dados.ler("res://copom/dados/dialogos.json")


func _formatar(texto: String, ctx: Dictionary = {}) -> String:
	var outras: Array = Dados.ler(Efetivo.ARQUIVO).viaturas
	var base := {"vtr": vtr(), "hora": Relogio.texto_hora(), "outra": curto(outras[Relogio.minutos % 4])}
	base.merge(ctx, true)
	return texto.format(base)


## Resposta do COPOM, com o tempo de apertar o PTT do lado de lá.
func _copom(chave: String, ctx: Dictionary, g: int) -> void:
	await _copom_diz(str(_d().copom[chave].pick_random()), ctx, g)


func _copom_diz(texto: String, ctx: Dictionary, g: int) -> void:
	await _esperar(randf_range(0.5, 0.9), g)
	if g == _geracao:
		Audio.tocar("radio_fecha")
		transmitir("COPOM", _formatar(texto, ctx))


## Espera segundos reais de jogo (para na pausa, sai se a partida acabar).
func _esperar(segundos: float, g: int) -> void:
	if _testando():
		segundos = 0.05
	var falta := segundos
	while falta > 0.0 and g == _geracao:
		await get_tree().process_frame
		if not get_tree().paused:
			falta -= get_process_delta_time()


## Teste respondendo no lugar do jogador: sem sorteio de ordem (a certa é a 0) e sem esperas.
func _testando() -> bool:
	return not Interface.respostas_teste.is_empty() or Interface.responder_teste.is_valid()


## Modo simples: nada de prova de código Q.
func simples() -> bool:
	return not _testando() and not Interface.opcao("radio_completo")


func _errar(tipo: String, sonoro: bool = true) -> void:
	var pontos: int = DESCONTO[tipo]
	nota = maxi(0, nota - pontos)
	erros[tipo] = int(erros.get(tipo, 0)) + 1
	_erros_no_contato += 1
	if sonoro:
		Audio.tocar("radio_erro")
	for oc in [_oc_despacho, Ocorrencias.ativa]:
		if not oc.is_empty() and oc.get("dados") is Dictionary:
			oc.dados["nota_radio"] = maxi(0, int(oc.dados.get("nota_radio", 100)) - pontos * 3)
			break


## Pergunta com uma certa, erradas [{"t", ...}] e fixas no fim. Devolve {"tipo", "t", "fixa", "dados"}.
## tipo: "certa", "errada", "fixa", "tempo", "cancelou". rotulo: o que se lê no lugar da fala certa no modo simples.
func _perguntar(titulo: String, certa: String, erradas: Array, fixas: Array, cancelavel: bool, destaque: String = "", rotulo: String = "") -> Dictionary:
	var lista := [{"tipo": "certa", "t": certa}]
	if simples():
		if fixas.is_empty():
			await _esperar(0.7, _geracao)
			return lista[0]
		erradas = []
	for e in erradas:
		lista.append({"tipo": "errada", "t": e.t, "dados": e})
	if not _testando():
		lista.shuffle()
	for i in fixas.size():
		lista.append({"tipo": "fixa", "t": fixas[i], "fixa": i})
	var textos := lista.map(func(o: Dictionary) -> String: return o.t)
	if simples() and rotulo != "":
		textos[lista.find_custom(func(o: Dictionary) -> bool: return o.tipo == "certa")] = rotulo
	# Tempo: o de ler as opções mais uma folga que encolhe com a prática.
	var letras := 0
	for t in textos:
		letras += t.length()
	var segundos: float = 30.0 if simples() else [13.0, 10.0, 8.0, 6.5][nivel()] + letras / 32.0 + Vida.atributo("comunicacao") / 25.0
	var i := await _responder(titulo, textos, segundos, cancelavel, destaque)
	if i < 0:
		return {"tipo": "tempo" if i == Radio.TEMPO else "cancelou"}
	return lista[mini(i, lista.size() - 1)]


func _responder(titulo: String, textos: Array, segundos: float, cancelavel: bool, destaque: String = "") -> int:
	if not Interface.respostas_teste.is_empty():
		await get_tree().process_frame
		return Interface.respostas_teste.pop_front() if not Interface.respostas_teste.is_empty() else Radio.CANCELOU
	if Interface.responder_teste.is_valid():
		await get_tree().process_frame
		return int(Interface.responder_teste.call(titulo, str(historico[-1].texto) if not historico.is_empty() else "",
			textos.map(func(t: String) -> Dictionary: return {"texto": t})))
	var cola: Array = _d().cola if not simples() and nivel() == 0 and Jogo.preferencias.get("tutorial", true) else []
	return await _radio.perguntar(titulo, textos, segundos, cancelavel, destaque, cola)


func _sortear_erradas(lista: Array) -> Array:
	var n := nivel()
	var cabem := lista.filter(func(e: Dictionary) -> bool: return int(e.get("n", 0)) <= n + 1)
	cabem.shuffle()
	# Veterano recebe primeiro as mais parecidas com a certa.
	if n >= 2:
		cabem.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return int(x.get("n", 0)) > int(y.get("n", 0)))
	return cabem.slice(0, 2 if n == 0 else 3)


## Uma fala do jogador (id em dialogos.json, "falas"), com correção do operador e segunda chance por demora.
## Devolve "certa", "errada", "tempo", "cancelou" ou "fixa".
## opc: "ctx" (lacunas das falas), "destaque", "rotulo", "resposta" (no lugar da de dialogos.json) e
## "livre" (não responder não custa nada e não tem segunda chamada).
func _falar(id: String, titulo: String, g: int, opc: Dictionary = {}) -> String:
	var f: Dictionary = _d().falas[id]
	var ctx: Dictionary = opc.get("ctx", {})
	var formatar := func(e: Dictionary) -> Dictionary:
		var c := e.duplicate()
		c.t = _formatar(e.t, ctx)
		return c
	for tentativa in 2:
		var r := await _perguntar(titulo, _formatar(str(f.certas.pick_random()), ctx), _sortear_erradas(f.erradas).map(formatar),
			opc.get("fixas", []), opc.get("cancelavel", false), opc.get("destaque", ""), opc.get("rotulo", ""))
		if g != _geracao:
			return "cancelou"
		match r.tipo:
			"cancelou", "fixa":
				return r.tipo
			"certa", "errada":
				_contato = SEGUNDOS_CONTATO
				Audio.tocar("radio_abre")
				transmitir(vtr(), r.t)
				if r.tipo == "errada":
					_errar("chamada" if id in ["chamada", "atende"] else "codigo")
					await _copom_diz(r.dados.c, ctx, g)
				elif opc.has("resposta") or f.has("resposta"):
					await _copom_diz(str(opc.get("resposta", f.get("resposta")).pick_random()), ctx, g)
				return r.tipo if g == _geracao else "cancelou"
		if opc.get("livre", false):
			break
		_errar("demora")
		if tentativa == 0:
			await _copom("na_escuta", {}, g)
			if g != _geracao:
				return "cancelou"
	await _copom(opc.get("sem_contato", "sem_resposta"), {}, g)
	return "tempo" if g == _geracao else "cancelou"


## Abre contato com "QAP, COPOM" se ainda não houver um aberto.
func _garantir_contato(g: int) -> bool:
	if _contato > 0.0 or simples():
		return true
	var r := await _falar("chamada", "Chame o COPOM", g, {"cancelavel": true})
	return g == _geracao and (r == "certa" or r == "errada")


func _conversa_despacho(oc: Dictionary, g: int) -> bool:
	var r := "certa"
	if not simples():
		await _copom("chama", {}, g)
		if g != _geracao:
			return false
		r = await _falar("atende", "COPOM chamando", g, {"sem_contato": "perdida"})
	if r == "tempo":
		perdidas += 1
	if r != "certa" and r != "errada":
		return false
	var d: Dictionary = oc.dados
	var detalhe := " ".join(PackedStringArray([_frase(d.get("despacho", "")), _frase(d.get("caracteristicas", ""))])).strip_edges()
	var natureza := str(oc.get("natureza", "Averiguação"))
	natureza = _maiuscula(natureza)
	var endereco := str(oc.get("endereco", Mundo.endereco_em(oc.pos)))
	await _copom("despacho_urgente" if int(oc.get("prioridade", 1)) >= 3 else "despacho", {"natureza": natureza, "endereco": endereco}, g)
	if detalhe != "":
		# No simples o talão repete natureza e endereço: não precisa segurar a fala.
		await _esperar(1.2 if simples() else 0.8 + str(historico[-1].texto).length() / 30.0, g)
		await _copom("detalhe", {"detalhe": detalhe}, g)
	if g != _geracao:
		return false
	r = await _falar("aceite", "%s\n%s" % [natureza, endereco], g, {"sem_contato": "perdida", "fixas": [_d().simples.recusar if simples() else _d().recusar],
		"rotulo": _d().simples.aceitar})
	match r:
		"certa", "errada":
			aceitas += 1
			return true
		"tempo":
			perdidas += 1
		"fixa":
			await _conversa_recusa(oc, g)
	return false


## Convite na tela. true se o jogador apertou Q a tempo.
func _convidar(oc: Dictionary, g: int) -> bool:
	_ouvir_rua()
	_a_comunicar = oc
	_apertou_comunicar = false
	var era_ativa := _e_ativa(oc)
	_tira_comunicar.mostrar("Comunicar ao COPOM", _maiuscula(str(oc.get("natureza", "Averiguação"))))
	var falta := SEGUNDOS_COMUNICAR
	while falta > 0.0 and not _apertou_comunicar:
		await get_tree().process_frame
		if g != _geracao or not is_same(_a_comunicar, oc):
			return false # turno acabou ou outro convite tomou o lugar
		if oc.dados.get("comunicada", false) or (era_ativa and not _e_ativa(oc)):
			break
		if not get_tree().paused and not _ocupado:
			falta -= get_process_delta_time()
	_a_comunicar = {}
	_tira_comunicar.visible = false
	return _apertou_comunicar


## Modo simples: fala e resposta saem como legenda, com o HT guardado e as mãos livres para a arma.
func _comunicar_sem_tela(oc: Dictionary, g: int) -> bool:
	while _ocupado:
		await get_tree().process_frame
		if g != _geracao:
			return false
	if oc.dados.get("comunicada", false):
		return true
	_ocupado = true
	var foi := await _conversa_comunicar(oc, g)
	if g != _geracao:
		return false
	_ocupado = false
	_silencio = 3.0
	_contar_contato()
	return foi


func _conversa_comunicar(oc: Dictionary, g: int) -> bool:
	var dados: Dictionary = oc.dados
	var natureza := _maiuscula(str(oc.get("natureza", "Averiguação")))
	var ctx := {"origem": _d().origens.get(dados.get("origem", ""), _d().origens.patrulha), "natureza": natureza.substr(0, 1).to_lower() + natureza.substr(1),
		"endereco": str(oc.get("endereco", Mundo.endereco_em(oc.get("pos", posicao_jogador()))))}
	var opc := {"ctx": ctx, "livre": true, "cancelavel": true}
	if dados.get("repassar", false):
		opc["resposta"] = _d().copom.repassa
	dados.get_or_add("nota_radio", 100)
	_oc_despacho = oc
	var r := await _falar("comunica", "Comunicar ao COPOM\n%s" % natureza, g, opc)
	if g != _geracao:
		return false
	_oc_despacho = {}
	if r != "certa" and r != "errada":
		return false
	dados["comunicada"] = true
	return true


func _e_ativa(oc: Dictionary) -> bool:
	return not Ocorrencias.ativa.is_empty() and Ocorrencias.ativa.get("id") == oc.get("id")


## O COPOM já sabe desta ocorrência? O que não veio do rádio só chega a ele pela boca do jogador.
func _copom_sabe(oc: Dictionary) -> bool:
	var dados: Dictionary = oc.get("dados", {})
	return dados.get("comunicada", false) or dados.get("origem", "radio") == "radio"


func _falta_comunicar() -> bool:
	if Ocorrencias.has_method("pode_comunicar"):
		return Ocorrencias.call("pode_comunicar")
	return not Ocorrencias.ativa.is_empty() and not _copom_sabe(Ocorrencias.ativa)


## Escolhido no menu: guarda o rádio e deixa `ocorrencias` conduzir (um flagrante à vista vira ocorrência do jogador).
func _comunicar_pelo_menu() -> void:
	_soltar_canal()
	_escolheu_comunicar = true
	if Ocorrencias.has_method("comunicar"):
		await Ocorrencias.call("comunicar")
	else:
		await comunicar(Ocorrencias.ativa)
	_escolheu_comunicar = false


func _conversa_camera(ficha: Dictionary, endereco: String, sentido: String, g: int) -> bool:
	var ctx := {"veiculo": descrever(ficha), "queixa": _queixa(ficha), "queixa_inicio": _maiuscula(_queixa(ficha)), "placa": _placa_escrita(ficha), "endereco": endereco, "sentido": sentido}
	await _copom("camera", ctx, g)
	if g != _geracao:
		return false
	var r := await _falar("camera", "{veiculo}, {queixa}\n{endereco}, sentido {sentido}".format(ctx), g, {"ctx": ctx, "livre": true,
		"destaque": ctx.placa, "rotulo": _d().simples.procurar, "fixas": [_d().simples.nao_procurar], "sem_contato": "camera_sem_resposta"})
	if g == _geracao and r == "fixa":
		Audio.tocar("radio_abre")
		transmitir(vtr(), str(_d().jogador.camera_nao))
		await _copom("camera_recusada", {}, g)
	return g == _geracao and (r == "certa" or r == "errada")


func _ligar_camera(ficha: Dictionary, endereco: String, sentido: String) -> void:
	_camera = {"placa": str(ficha.placa).to_upper().replace("-", ""), "ate": Relogio.minutos + MINUTOS_CAMERA}
	_tira_camera.mostrar(_placa_escrita(ficha), "%s, %s. %s, sentido %s." % [descrever(ficha), _queixa(ficha), endereco, sentido])
	_radio.lembrete = "Câmera: " + _placa_escrita(ficha)
	_ouvir_rua()


func _ouvir_rua() -> void:
	var rua: Variant = Ocorrencias.get("rua")
	if rua is Object and rua.has_signal("terminou") and not rua.is_connected("terminou", _ao_terminar_rua):
		rua.connect("terminou", _ao_terminar_rua)


func _ao_terminar_rua(evento: Dictionary, _como: String) -> void:
	if evento.get("tipo") == "camera":
		encerrar_camera()
	elif not _a_comunicar.is_empty() and not _e_ativa(_a_comunicar):
		# O flagrante acabou sem virar ocorrência: não há mais o que comunicar.
		_a_comunicar = {}
		_tira_comunicar.visible = false


func _conferir_camera(_minuto: int) -> void:
	if not _camera.is_empty() and (Relogio.minutos >= _camera.ate or Veiculos.consultar_placa(_camera.placa).get("situacao") == "regular"):
		encerrar_camera()


func _placa_escrita(ficha: Dictionary) -> String:
	return str(ficha.placa).to_upper().replace("-", "").insert(3, " ")


## "roubado"/"furtado" concordando: "Motocicleta azul, roubada".
func _queixa(ficha: Dictionary) -> String:
	var q := "furtado" if ficha.get("situacao") == "furtado" else "roubado"
	return q.left(-1) + "a" if ficha.get("modelo", "") in ["moto", "moto_rocam", "van", "pickup"] else q


func _maiuscula(t: String) -> String:
	return t.substr(0, 1).to_upper() + t.substr(1)


## Texto de outro sistema como frase: maiúscula no começo e ponto no fim.
func _frase(texto: Variant) -> String:
	var t := _maiuscula(str(texto).strip_edges())
	return t if t == "" or t[-1] in [".", "!", "?"] else t + "."


func _conversa_recusa(oc: Dictionary, g: int) -> void:
	var motivos: Array = _d().recusas
	var i := await _responder("Motivo da recusa", motivos.map(func(m: Dictionary) -> String: return m.t), 25.0 if simples() else 12.0, false)
	if g != _geracao:
		return
	if i < 0 or i >= motivos.size():
		_errar("demora")
		perdidas += 1
		await _copom("perdida", {}, g)
		return
	recusadas += 1
	Audio.tocar("radio_abre")
	transmitir(vtr(), motivos[i].t)
	if _motivo_procede(motivos[i].id, oc):
		await _copom("recusa_aceita", {}, g)
	else:
		recusas_sem_motivo += 1
		nota = maxi(0, nota - 10)
		Audio.tocar("radio_erro")
		await _copom("recusa_negada", {}, g)


func _motivo_procede(id: String, oc: Dictionary) -> bool:
	match id:
		"ocorrencia":
			return not Ocorrencias.ativa.is_empty() and Ocorrencias.ativa.get("id") != oc.get("id")
		"ferido":
			return Vida.saude < 60.0
		"fim_turno":
			return int(Quartel.turno_atual.get("fim", 1 << 30)) - Relogio.minutos <= 45
		"detido":
			return Populacao.perto(Jogo.jogador.global_position, 10.0).any(func(n: Node) -> bool: return n.get("algemado") == true)
	return false


## Tela aberta com Q: menu de assuntos até encerrar ou guardar o rádio.
func _menu(g: int) -> void:
	var falou := false
	while g == _geracao:
		var itens := ["situacao", "apoio", "placa", "qth"] if simples() \
			else ["encerrar" if _contato > 0.0 else "chamar", "qth", "apoio", "placa", "situacao"]
		if _falta_comunicar():
			itens[itens.find("situacao")] = "comunicar"
		if apoio.tem_ativo():
			itens.append("dispensar")
		var nomes: Dictionary = _d().menu.merged(_d().simples.menu if simples() else {}, true)
		_menu_ocioso = true
		var i := await _responder("Rádio, viatura %s" % vtr(), itens.map(func(k: String) -> String: return nomes[k]), 0.0, true)
		_menu_ocioso = false
		if g != _geracao:
			return
		if i < 0 or i >= itens.size():
			if falou and _contato > 0.0 and not _interrompido and not simples():
				_errar("chamada")
				na_rede("COPOM", "largou")
				await _radio.pausa(1.6)
			break
		var item: String = itens[i]
		falou = true
		if item == "comunicar":
			await _comunicar_pelo_menu()
			return
		if item == "encerrar":
			await _falar("encerrar", "Encerrar", g)
			_contato = 0.0
			break
		if item == "chamar":
			var r := await _falar("chamada", "Chame o COPOM", g, {"cancelavel": true})
			if r == "tempo":
				break
			falou = r != "cancelou"
			continue
		if _contato <= 0.0 and not simples():
			# Entrou direto no assunto, sem chamar.
			Audio.tocar("radio_abre")
			transmitir(vtr(), _formatar(str(_d().jogador.sem_qap.get(item, "COPOM, {vtr}."))))
			_errar("chamada")
			await _copom("sem_qap", {}, g)
			if g != _geracao:
				return
		_contato = SEGUNDOS_CONTATO
		match item:
			"qth": await _conversa_qth(g)
			"apoio": await _conversa_motivo_apoio(g)
			"placa": await _conversa_escolher_placa(g)
			"situacao": await _conversa_situacao(g)
			"dispensar":
				transmitir(vtr(), _formatar(str(_d().jogador.dispensar)))
				var quem: String = apoio.dispensar()
				await _copom("apoio_dispensado", {"viaturas": quem}, g)
		if simples():
			break
		_radio.estado_rede = _texto_estado()
	if g == _geracao:
		await _guardar_radio()


func _conversa_qth(g: int) -> void:
	_ultimo_qth = {}
	var qth := qth_atual()
	if simples():
		Audio.tocar("radio_abre")
		transmitir(vtr(), str(_d().jogador.qth).format(qth))
	else:
		qth = await _perguntar_qth(g)
	if g != _geracao or qth.is_empty():
		return
	var corrigido: Dictionary = apoio.corrigir_qth(qth)
	if corrigido.is_empty():
		await _copom("qth_ok", qth, g)
	else:
		await _copom("apoio_redirecionado", {"viaturas": apoio.nomes(corrigido), "endereco": qth.endereco, "eta": apoio.falta(corrigido)}, g)


## O jogador diz onde está. {} = não respondeu nem havia QTH conhecido.
## {"pos", "endereco", "certo", "atraso"}: pos é o lugar DITO, para onde o apoio vai.
func _perguntar_qth(g: int) -> Dictionary:
	var real := posicao_jogador()
	if not _ultimo_qth.is_empty() and Relogio.minutos - int(_ultimo_qth.quando) <= 8 and real.distance_to(_ultimo_qth.real) < 40.0:
		return _ultimo_qth
	await _copom("pede_qth", {}, g)
	if g != _geracao:
		return {}
	var certo := Mundo.endereco_em(real)
	var modelo: String = _d().jogador.qth
	var erradas := _qth_parecidos(real, certo).map(func(o: Dictionary) -> Dictionary: return {"t": modelo.format(o), "qth": o})
	var inicio := Time.get_ticks_msec()
	for tentativa in 2:
		var r := await _perguntar("Seu QTH", modelo.format({"endereco": certo}), erradas, [], false)
		if g != _geracao:
			return {}
		if r.tipo == "certa" or r.tipo == "errada":
			Audio.tocar("radio_abre")
			transmitir(vtr(), r.t)
			_ultimo_qth = {"pos": real, "endereco": certo, "certo": true}
			if r.tipo == "errada":
				# O operador não tem como saber agora: a viatura é que descobre.
				_errar("qth", false)
				_ultimo_qth = {"pos": r.dados.qth.pos, "endereco": r.dados.qth.endereco, "certo": false}
			_ultimo_qth.merge({"real": real, "quando": Relogio.minutos, "atraso": (Time.get_ticks_msec() - inicio) / 6000})
			return _ultimo_qth
		_errar("demora")
		await _copom("na_escuta", {}, g)
		if g != _geracao:
			return {}
	# Sem resposta, vale o endereço da ocorrência em andamento.
	if not Ocorrencias.ativa.is_empty() and Ocorrencias.ativa.get("pos") is Vector3:
		var p: Vector3 = Ocorrencias.ativa.pos
		return {"pos": p, "endereco": Mundo.endereco_em(p), "certo": p.distance_to(real) < 60.0, "atraso": 5}
	return {}


## Endereços vizinhos ao real, sem repetir nome.
func _qth_parecidos(real: Vector3, certo: String) -> Array:
	var candidatos := []
	var vistos := {certo: true}
	for raio: float in ([110.0, 150.0] if nivel() == 0 else [75.0, 120.0]):
		for i in 8:
			var p := real + Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 8.0) * raio
			p = Mundo.calcada_perto(Vector3(clampf(p.x, -244, 244), 0, clampf(p.z, -244, 244)))
			var e := Mundo.endereco_em(p)
			if not vistos.has(e) and p.distance_to(real) > 65.0:
				vistos[e] = true
				candidatos.append({"pos": p, "endereco": e})
	candidatos.shuffle()
	return candidatos.slice(0, 2 if nivel() == 0 else 3)


func _conversa_motivo_apoio(g: int) -> void:
	if not simples():
		await _copom("pede_motivo", {}, g)
	if g != _geracao:
		return
	var motivos: Array = _d().motivos_apoio
	var i := await _responder("Motivo do apoio", motivos.map(func(m: Dictionary) -> String: return m.t), 0.0 if simples() else 14.0, true)
	if g != _geracao or i == Radio.CANCELOU:
		return
	if i < 0 or i >= motivos.size():
		_errar("demora")
		await _copom("sem_resposta", {}, g)
		return
	await _conversa_apoio(motivos[i].motivo, int(motivos[i].p), g)


func _conversa_apoio(motivo: String, prioridade: int, g: int) -> void:
	var pedindo := str(_d().jogador.apoio).format({"motivo": _maiuscula(motivo)})
	if simples():
		pedindo += " " + str(_d().jogador.qth).format(qth_atual())
	Audio.tocar("radio_abre")
	transmitir(vtr(), pedindo)
	if not Ocorrencias.ativa.is_empty() and not _copom_sabe(Ocorrencias.ativa):
		Ocorrencias.ativa.dados["comunicada"] = true # quem pede apoio já contou o que é
	if apoio.a_caminho(motivo):
		await _copom("apoio_a_caminho", {}, g)
		return
	var qth := qth_atual() if simples() else await _perguntar_qth(g)
	if g != _geracao:
		return
	if qth.is_empty():
		await _copom("sem_resposta", {}, g)
		apoio_negado.emit({"motivo": motivo, "prioridade": prioridade, "estado": "negado"})
		return
	var sem_causa := prioridade >= 3 and Ocorrencias.ativa.is_empty() and not Abordagem.em_andamento
	var pedido: Dictionary = apoio.pedir(motivo, prioridade, qth)
	var chave := "apoio_vai"
	match pedido.estado:
		"espera": chave = "apoio_qrx"
		"negado": chave = "apoio_nao"
		_: chave = "apoio_deslocado" if pedido.deslocada else "apoio_vai"
	await _copom(chave, {"viaturas": apoio.nomes(pedido), "endereco": pedido.endereco, "eta": apoio.falta(pedido)}, g)
	if sem_causa and g == _geracao:
		_errar("situacao")
		await _esperar(1.6, g)
		await _copom("sem_causa", {}, g)


## Placas legíveis à frente do jogador: escolhe o veículo e consulta.
func _conversa_escolher_placa(g: int) -> void:
	var vistos := _veiculos_a_vista()
	if vistos.is_empty():
		_radio.mostrar_fala("HT", "Nenhuma placa legível daqui. Chegue mais perto, de frente para o veículo.", true)
		await _radio.pausa(2.0)
		return
	if not simples():
		transmitir(vtr(), _d().jogador.placa)
	var alvo: Node3D = vistos[0]
	if vistos.size() > 1:
		var i := await _responder("Qual veículo?", vistos.map(func(v: Node3D) -> String: return descrever(v.ficha)), 0.0, true)
		if g != _geracao or i < 0 or i >= vistos.size() or not is_instance_valid(vistos[i]):
			return
		alvo = vistos[i]
	await _conversa_placa(str(alvo.ficha.placa), descrever(alvo.ficha), g)


func descrever(ficha: Dictionary) -> String:
	return "%s %s" % [_d().modelos.get(ficha.get("modelo", ""), "Veículo"), _cor(ficha)]


## Cor concordando: "Moto branca", "Sedan branco".
func _cor(ficha: Dictionary) -> String:
	var cor := str(ficha.get("cor", ""))
	if ficha.get("modelo", "") in ["moto", "moto_rocam", "van", "pickup"] and cor in ["branco", "preto", "vermelho"]:
		return cor.left(-1) + "a"
	return cor


func _veiculos_a_vista() -> Array:
	var cam := get_viewport().get_camera_3d()
	if cam == null or Mundo.em_interior():
		return []
	var frente := -cam.global_basis.z
	var espaco := cam.get_world_3d().direct_space_state
	var achados := []
	for v in Veiculos.perto(Jogo.jogador.global_position, 22.0):
		if v == Jogo.jogador.veiculo or not v.get("ficha") is Dictionary or str(v.ficha.get("placa", "")) == "":
			continue
		var centro: Vector3 = v.global_position + Vector3.UP
		var mira := frente.dot((centro - cam.global_position).normalized())
		if mira < 0.6:
			continue
		var parede := PhysicsRayQueryParameters3D.create(cam.global_position, centro, 1)
		if espaco.intersect_ray(parede).is_empty():
			achados.append([mira, v])
	achados.sort_custom(func(x: Array, y: Array) -> bool: return x[0] > y[0])
	return achados.slice(0, 4).map(func(a: Array) -> Node3D: return a[1])


func _conversa_placa(placa: String, descricao: String, g: int) -> Dictionary:
	var limpa := placa.to_upper().replace("-", "").replace(" ", "")
	for tentativa in 2:
		if not simples():
			await _copom("pede_placa", {}, g)
		if g != _geracao:
			return {}
		var erradas := Fonetico.erradas(limpa, 2 if nivel() == 0 else 3, nivel()).map(
			func(e: Dictionary) -> Dictionary: return {"t": e.texto, "placa": e.placa})
		var r := await _perguntar("Placa" if descricao == "" else descricao, Fonetico.falar(limpa), erradas, [], true, limpa.insert(3, " "))
		if g != _geracao or r.tipo == "cancelou":
			return {}
		if r.tipo == "tempo":
			_errar("demora")
			if tentativa == 1:
				await _copom("sem_resposta", {}, g)
			continue
		Audio.tocar("radio_abre")
		transmitir(vtr(), str(_d().jogador.placa) + " " + r.t + "." if simples() else r.t)
		var falada: String = limpa if r.tipo == "certa" else r.dados.placa
		if r.tipo == "errada":
			_errar("placa", falada == limpa)
			if falada == limpa:
				await _copom("alfabeto", {}, g)
				await _esperar(1.2, g)
		await _consulta_demora(6.0, g)
		if g != _geracao:
			return {}
		var res := _resultado_placa(falada)
		var chave := "placa_nao_existe"
		if res.consta:
			chave = {"roubado": "placa_roubado", "furtado": "placa_furtado", "licenciamento_vencido": "placa_licenciamento"}.get(res.get("situacao", ""), "placa_nada")
			if res.camera:
				chave = "placa_camera"
		await _copom(chave, {"modelo": _d().modelos.get(res.get("modelo", ""), "Veículo"), "cor": _cor(res), "ano": int(res.get("ano", 0))}, g)
		if res.consta or falada == limpa or tentativa == 1 or g != _geracao:
			return res
		await _esperar(1.0, g)
	return {}


func _resultado_placa(placa: String) -> Dictionary:
	var falada := placa.to_upper().replace("-", "").replace(" ", "")
	var r: Dictionary = Veiculos.consultar_placa(falada).duplicate()
	r["consta"] = not r.is_empty()
	r["placa_falada"] = falada
	r["camera"] = r.consta and falada == _camera.get("placa", "") and r.get("situacao") in ["roubado", "furtado"]
	Eventos.placa_consultada.emit(falada, r)
	return r


## De folga, a placa é passada ao atendente do 190, sem código nem alfabeto.
func _placa_por_telefone(placa: String) -> Dictionary:
	var g := _geracao
	Interface.legenda("190", "Um momento, vou verificar a placa.", 2.5)
	await _esperar(3.0, g)
	if g != _geracao:
		return {}
	var r := _resultado_placa(placa)
	var texto := "Sem queixa para esse veículo."
	if not r.consta:
		texto = "Essa placa não consta no sistema."
	elif r.get("situacao") in ["roubado", "furtado"]:
		texto = "Esse veículo tem queixa. Não aborde sozinho; diga onde ele está."
	Interface.legenda("190", texto, 5.0)
	return r


func _consulta_demora(maximo: float, g: int) -> void:
	if simples():
		await _esperar(randf_range(1.5, 2.5), g)
		return
	await _copom("consultando", {}, g)
	await _esperar(randf_range(2.5, maximo), g)


func _situacao() -> String:
	if _encerrada_pendente:
		return "encerrada"
	if Ocorrencias.ativa.is_empty():
		return "patrulha"
	return "no_local" if Ocorrencias.ativa.get("estado", "") == "no_local" else "deslocamento"


func _texto_estado() -> String:
	if simples():
		return _d().simples.estado[_situacao()]
	return {"patrulha": "QRV", "encerrada": "OCORRÊNCIA ENCERRADA", "no_local": "NO QTH", "deslocamento": "A CAMINHO DO QTH"}[_situacao()]


func _conversa_situacao(g: int) -> void:
	var id := _situacao()
	var falas: Dictionary = _d().falas
	var erradas := []
	for outra in ["patrulha", "deslocamento", "no_local", "encerrada"]:
		if outra != id:
			erradas.append({"t": _formatar(falas[outra].certas[0]), "n": 0, "c": _d().copom.discorda[0], "falsa": true})
	erradas.shuffle()
	erradas = erradas.slice(0, 1 if nivel() == 0 else 2)
	for e in _sortear_erradas(falas[id].erradas).slice(0, 2 if nivel() > 0 else 1):
		erradas.append({"t": _formatar(e.t), "c": e.c})
	var r := await _perguntar("Situação da viatura", _formatar(falas[id].certas[0]), erradas, [], true)
	if g != _geracao or r.tipo == "cancelou":
		return
	if r.tipo == "tempo":
		_errar("demora")
		await _copom("sem_resposta", {}, g)
		return
	Audio.tocar("radio_abre")
	transmitir(vtr(), r.t)
	if r.tipo == "errada":
		_errar("situacao" if r.dados.has("falsa") else "codigo")
		await _copom_diz(r.dados.c, {}, g)
		if r.dados.has("falsa"):
			return
	else:
		await _copom_diz(str((_d().simples.encerrada if simples() and id == "encerrada" else falas[id].resposta).pick_random()), {}, g)
	if g != _geracao:
		return
	if id == "no_local":
		_chegada_informada = true
	elif id == "encerrada":
		_encerrada_pendente = false
		if r.tipo == "certa" and not simples():
			await _conversa_hora(g)


func _conversa_hora(g: int) -> void:
	var h: Dictionary = _d().hora
	var agora: int = Relogio.minutos
	var errada := agora + [60, -60, 12, -12].pick_random() as int
	var ctx := {"hora": _hora_falada(agora), "hora_errada": _hora_falada(errada)}
	var erradas: Array = h.erradas.duplicate()
	erradas.shuffle()
	var r := await _perguntar("Hora do encerramento", str(h.certa).format(ctx),
		erradas.slice(0, 2 if nivel() == 0 else 3).map(func(t: String) -> Dictionary: return {"t": t.format(ctx)}), [], false)
	if g != _geracao:
		return
	if r.tipo == "certa":
		transmitir(vtr(), r.t)
		await _copom_diz(str(h.resposta.pick_random()), {}, g)
		return
	_errar("demora" if r.tipo == "tempo" else "codigo")
	if r.has("t"):
		transmitir(vtr(), r.t)
	await _copom_diz(h.correcao, {}, g)


func _hora_falada(minutos: int) -> String:
	return "%02d:%02d" % [posmod(minutos / 60, 24), posmod(minutos, 60)]


# ---------- canal ----------

## Espera a vez de falar. espera_livre: só entra quando o jogador não está em menu, conversa ou abordagem.
func _pegar_canal(limite: float, espera_livre: bool) -> bool:
	var g := _geracao
	var falta := limite
	while falta > 0.0 and Jogo.jogador != null:
		if _ocupado and _menu_ocioso and _radio.aberto:
			_interrompido = true
			_radio.cancelar()
		if not _ocupado and (not espera_livre or (_silencio <= 0.0 and _a_comunicar.is_empty() and Jogo.controle_livre() and not Abordagem.em_andamento)):
			_ocupado = true
			_exige_livre = espera_livre
			_interrompido = false
			_radio.estado_rede = _texto_estado()
			_radio.abrir()
			_gesto("radio")
			return true
		await get_tree().process_frame
		if g != _geracao:
			return false
		if not get_tree().paused:
			falta -= get_process_delta_time()
	return false


## Dá tempo de ler a última fala e guarda o HT.
func _guardar_radio() -> void:
	var g := _geracao
	if not _testando() and not _interrompido and not historico.is_empty():
		await _radio.pausa(clampf(str(historico[-1].texto).length() / 22.0, 1.6, 5.0) - _radio.tempo_fala())
	if g != _geracao:
		return
	_soltar_canal()
	_contar_contato()


## Abrir e guardar sem falar não conta.
func _contar_contato() -> void:
	if _falou or _erros_no_contato > 0:
		contatos += 1
		experiencia += 1
		_contatos_ruins = _contatos_ruins + 1 if _erros_no_contato >= 2 else 0
		if _erros_no_contato == 0:
			Vida.mudar_atributo("comunicacao", 0.2)
	_erros_no_contato = 0
	_falou = false


func _soltar_canal() -> void:
	if _ocupado:
		_gesto("parado")
		_silencio = 0.0 if _testando() else 3.0
	_radio.fechar()
	_ocupado = false
	_menu_ocioso = false


## HT perto da boca. Dentro da viatura o corpo é da direção.
func _gesto(nome: String) -> void:
	if is_instance_valid(Jogo.jogador) and Jogo.jogador.veiculo == null:
		Jogo.jogador.animar(nome)


## Partida ou turno acabou: solta quem estiver esperando.
func _interromper() -> void:
	_geracao += 1
	_soltar_canal()
	_silencio = 0.0
	_a_comunicar = {}
	_escolheu_comunicar = false
	_tira_comunicar.visible = false
	encerrar_camera()
	_contato = 0.0
	_erros_no_contato = 0
	_falou = false
	_ultimo_qth = {}
	_oc_despacho = {}
	_chegada_informada = true
	_encerrada_pendente = false


func _pode_mostrar() -> bool:
	return Jogo.estado == Jogo.Estado.JOGANDO and not Interface.painel_aberto() and not Interface.escolhendo() and (not _exige_livre or Jogo.controle_livre())


## true enquanto o jogador conversa: a rede fica quieta.
func em_conversa() -> bool:
	return _ocupado


## No modo simples o próprio policial avisa a chegada, sem abrir a tela do rádio.
## O que ele achou na rua não tem chegada para informar.
func _ao_chegar_ocorrencia(oc: Dictionary) -> void:
	if oc.get("dados", {}).get("origem", "radio") != "radio":
		_chegada_informada = true
		return
	_chegada_informada = automatico or simples()
	if simples() and not _ocupado:
		transmitir(vtr(), _formatar(str(_d().falas.no_local.certas[0])))


func _ao_encerrar_ocorrencia(oc: Dictionary, _resultado: Dictionary) -> void:
	if not Quartel.em_servico:
		return
	_encerrada_pendente = not automatico and _copom_sabe(oc)
	if not _chegada_informada:
		_chegada_informada = true
		if simples():
			return
		_errar("situacao", false)
		na_rede("COPOM", "chegada_omitida")


func _zerar_turno() -> void:
	nota = 100
	erros = {"chamada": 0, "codigo": 0, "demora": 0, "qth": 0, "placa": 0, "situacao": 0}
	contatos = 0
	aceitas = 0
	recusadas = 0
	recusas_sem_motivo = 0
	perdidas = 0


# ---------- partida ----------

func novo_jogo() -> void:
	_zerar_turno()
	historico.clear()
	experiencia = 0
	_contatos_ruins = 0
	efetivo.zerar()
	apoio.zerar()


func exportar() -> Dictionary:
	return {"turno": resumo_turno(), "experiencia": experiencia, "historico": historico.duplicate(true),
		"efetivo": efetivo.exportar(), "apoio": apoio.exportar()}


func importar(d: Dictionary) -> void:
	_zerar_turno()
	var t: Dictionary = d.get("turno", {})
	for k in ["nota", "contatos", "aceitas", "recusadas", "recusas_sem_motivo", "perdidas"]:
		set(k, int(t.get(k, get(k))))
	for k in t.get("erros", {}):
		erros[k] = int(t.erros[k])
	experiencia = int(d.get("experiencia", 0))
	historico = d.get("historico", []).duplicate(true)
	efetivo.importar(d.get("efetivo", {}))
	apoio.importar(d.get("apoio", {}))
