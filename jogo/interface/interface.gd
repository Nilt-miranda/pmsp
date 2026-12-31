extends CanvasLayer
## CONTRATO do agente `interface`. Todo sistema fala com o jogador só por aqui. Exemplos em interface/GUIA.md.

signal opcoes_mudaram
## Qualquer painel fechado (Esc, tecla de atalho ou código).
signal painel_fechado
signal _escolha_livre

const Estilo := preload("res://interface/estilo.gd")
const Folha := preload("res://interface/folha.gd")
const Escolha := preload("res://interface/escolha.gd")
const Hud := preload("res://interface/hud.gd")
const Preferencias := preload("res://interface/preferencias.gd")
const VAGAS := [1, 2, 3]

## Em testes, respostas automáticas para escolher(): lista de índices consumida em ordem.
var respostas_teste: Array[int] = []
## Em testes: func(titulo, texto, opcoes) -> int, usado quando respostas_teste está vazia.
var responder_teste := Callable()
var ultimo_aviso := ""
## Rodando por ferramentas/jogo.py (teste ou foto): não captura mouse nem mexe na janela.
var em_teste := false

var prefs := Preferencias.new()
var _raiz: Control
var _hud: Hud
var _camada_painel: Control
var _escolha: Escolha
var _painel: Control
var _camada_tela: Control
## Menu, pausa ou fim de jogo (cobre tudo o mais).
var _tela: Control
var _cobrindo: Control
var _estado_antes := -1
var _cortina: ColorRect
var _cortina_texto: Label
var _transicoes := 0
var _geracao := 0


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	em_teste = OS.get_cmdline_user_args().has("--sem-menu")
	get_tree().auto_accept_quit = false # o X da janela passa por encerrar(), que solta o som antes
	prefs.ler()
	prefs.criar_buses()
	prefs.aplicar_som()
	if not em_teste:
		prefs.aplicar_jogo(get_window())
		prefs.aplicar_video(get_window(), true)
	_raiz = _camada(self)
	_raiz.theme = Estilo.tema()
	_hud = Hud.new()
	_raiz.add_child(_hud)
	_camada_painel = _camada(_raiz)
	_hud.por_avisos_em(_camada(_raiz))
	_escolha = Escolha.new()
	_camada(_raiz).add_child(_escolha)
	_camada_tela = _camada(_raiz)
	_cortina = ColorRect.new()
	_cortina.color = Estilo.ASFALTO
	_cortina.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cortina.visible = false
	_raiz.add_child(_cortina)
	_cortina_texto = Estilo.texto("", "Claro")
	_cortina_texto.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cortina_texto.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cortina_texto.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_cortina.add_child(_cortina_texto)
	get_viewport().gui_focus_changed.connect(_ao_focar)
	Eventos.fim_de_jogo.connect(_ao_terminar)
	Eventos.radio_transmitido.connect(_ao_radio)
	Eventos.bairro_mudou.connect(func(id: String):
		var b: Dictionary = Dados.mapa().bairros.get(id, {})
		if not b.is_empty() and Jogo.estado == Jogo.Estado.JOGANDO:
			_hud.bairro(b.nome))


func _camada(pai: Node) -> Control:
	var c := Control.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pai.add_child(c)
	return c


# ---------- Entrada, mouse e foco ----------

func _process(_delta: float) -> void:
	if Jogo.estado != _estado_antes:
		if Jogo.estado == Jogo.Estado.MENU:
			_zerar()
		_estado_antes = Jogo.estado
	_hud.visible = _tela == null and Jogo.estado != Jogo.Estado.MENU and Jogo.estado != Jogo.Estado.FIM
	_hud.mostrar_partes(not is_instance_valid(_painel))
	# Pergunta feita no meio de uma transição aparece por cima do escuro, senão ninguém responderia.
	_escolha.z_index = 20 if _transicoes > 0 else 0
	var solto := painel_aberto() or Jogo.estado != Jogo.Estado.JOGANDO
	if not em_teste:
		var modo := Input.MOUSE_MODE_VISIBLE if solto else Input.MOUSE_MODE_CAPTURED
		if Input.mouse_mode != modo:
			Input.mouse_mode = modo
	# Passar o mouse leva o foco junto: só existe um item aceso por vez.
	if solto:
		var h := get_viewport().gui_get_hovered_control()
		if h != _cobrindo:
			_cobrindo = h
			if (h is BaseButton and not h.disabled or h is Slider) and h.focus_mode == Control.FOCUS_ALL:
				h.grab_focus()


func _notification(o_que: int) -> void:
	if o_que == NOTIFICATION_WM_CLOSE_REQUEST:
		encerrar()
		return
	if o_que == NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready() and not em_teste:
		pausar()


func _input(evento: InputEvent) -> void:
	var tecla := evento as InputEventKey
	if tecla == null or not tecla.pressed:
		return
	if _cortina.visible and _transicoes > 0 and not _escolha.ativa:
		get_viewport().set_input_as_handled()
		return
	var foco := get_viewport().gui_get_focus_owner()
	var escrevendo: bool = foco is LineEdit and foco.is_editing() or foco is TextEdit
	if tecla.is_action("pausar"):
		if not tecla.echo:
			voltar()
		get_viewport().set_input_as_handled()
		return
	if escrevendo:
		return
	if painel_aberto() and foco != null and _navegar(tecla):
		get_viewport().set_input_as_handled()
		return
	if tecla.echo or _tela:
		return
	if _escolha.ativa:
		var n := _numero(tecla)
		if n >= 0:
			_escolha.responder(n)
			get_viewport().set_input_as_handled()
		elif _atalho(tecla) != "":
			get_viewport().set_input_as_handled()
		return
	if is_instance_valid(_painel) and _painel_id == "":
		return
	var id := _atalho(tecla)
	if id != "" and (Jogo.controle_livre() or _painel_id != ""):
		get_viewport().set_input_as_handled()
		if _painel_id == id:
			fechar_painel()
		else:
			abrir_proprio(id)


## Abre o celular, já num aplicativo se `app` for um id registrado.
func abrir_celular(app: String = "") -> void:
	abrir_proprio("celular")
	if _apps.has(app):
		_painel._abrir(app)


func _atalho(tecla: InputEventKey) -> String:
	for id in ["mapa", "celular", "ficha"]:
		if tecla.is_action(id):
			return id
	return ""


func _numero(tecla: InputEventKey) -> int:
	var c := tecla.physical_keycode if tecla.physical_keycode != 0 else tecla.keycode
	if c >= KEY_0 and c <= KEY_9:
		return posmod(c - KEY_1, 10)
	if c >= KEY_KP_0 and c <= KEY_KP_9:
		return posmod(c - KEY_KP_1, 10)
	return -1


## W/S/A/D valem como setas e E como Enter, para quem está com a mão no teclado de andar.
func _navegar(tecla: InputEventKey) -> bool:
	var mapa := {"mover_frente": "ui_up", "mover_tras": "ui_down", "mover_esquerda": "ui_left", "mover_direita": "ui_right", "interagir": "ui_accept"}
	for de in mapa:
		if tecla.is_action(de) and not (tecla.echo and de == "interagir"):
			for solta in [true, false]:
				var a := InputEventAction.new()
				a.action = mapa[de]
				a.pressed = solta
				Input.parse_input_event(a)
			return true
	return false


## Esc: fecha a coisa de cima; sem nada aberto, pausa.
func voltar() -> void:
	if _tela:
		if not _tela.voltar() and Jogo.estado == Jogo.Estado.PAUSADO:
			despausar()
	elif _escolha.ativa and _escolha.cancelavel:
		_escolha.responder(-1)
	elif _escolha.ativa:
		pausar()
	elif is_instance_valid(_painel):
		if not _painel.has_method("pode_fechar") or _painel.pode_fechar():
			fechar_painel()
	else:
		pausar()


var _foco_atual: Control


func _ao_focar(c: Control) -> void:
	if c == _foco_atual or not painel_aberto():
		return
	if is_instance_valid(_foco_atual):
		som("ui_foco")
	_foco_atual = c
	if c is BaseButton and not c.pressed.is_connected(_ao_apertar):
		c.pressed.connect(_ao_apertar)


func _ao_apertar() -> void:
	som("ui_ok")


func som(id: String) -> void:
	var audio := sistema("Audio")
	if audio and not em_teste:
		audio.tocar(id)


# ---------- Menu, pausa e fim de jogo ----------

func abrir_menu_principal() -> void:
	_zerar()
	var fundo: Node3D = load("res://interface/telas/fundo_menu.gd").new()
	Jogo.principal.add_child(fundo)
	var menu: Control = load("res://interface/telas/menu_principal.gd").new()
	menu.ao_digitar = fundo.definir_nome
	_mostrar_tela(menu)


## Escreve o nome na tarja do colete de um policial.glb solto (menu e foto da ficha).
func por_tarja(modelo: Node3D, nome: String) -> void:
	if ResourceLoader.exists("res://jogador/tarja.gd"):
		load("res://jogador/tarja.gd").aplicar(modelo, nome)


func _mostrar_tela(t: Control) -> void:
	_fechar_tela()
	_tela = t
	_camada_tela.add_child(t)


func _fechar_tela() -> void:
	if is_instance_valid(_tela):
		_tela.queue_free()
		_camada_tela.remove_child(_tela)
	_tela = null


var _pausou_preso := false


func pausar() -> void:
	if Jogo.estado != Jogo.Estado.JOGANDO or _transicoes > 0:
		return
	# Alguém prendeu o jogador (luta, embarque, conversa): salvar no meio disso não volta direito.
	_pausou_preso = not Jogo.controle_livre()
	Jogo.pausar(true)
	_mostrar_tela(load("res://interface/telas/pausa.gd").new())


func despausar() -> void:
	_fechar_tela()
	Jogo.pausar(false)
	if _escolha.ativa:
		_escolha.focar()
	elif is_instance_valid(_painel):
		focar_primeiro(_painel)


## Tira da tela tudo o que é da partida anterior.
func _zerar() -> void:
	cancelar_escolha()
	fechar_painel()
	marca = {}
	_hud.limpar()


func comecar_jogo(nome: String) -> void:
	await transicao(func() -> void:
		_fechar_tela()
		_zerar()
		await Jogo.novo_jogo(nome), "Terça-feira, 05:30")


func carregar_vaga(vaga: int) -> void:
	if Salvamento.resumo(vaga).is_empty():
		som("ui_erro")
		return
	await transicao(func() -> void:
		var tela := _tela
		var objetivo := texto_objetivo()
		var destino: Variant = _hud.destino
		_zerar()
		if await Jogo.carregar_jogo(vaga):
			if _tela == tela:
				_fechar_tela()
		else:
			som("ui_erro")
			definir_objetivo(objetivo, destino)
			tela.conferir_antes("Não deu para abrir", "O arquivo da vaga %d está danificado ou é de outra versão." % vaga, "Entendi", tela.voltar), "")
	prefs.aplicar_jogo(get_window())


func voltar_ao_dia() -> void:
	await transicao(func() -> void:
		_fechar_tela()
		_zerar()
		await sistema("Combate").voltar_ao_inicio_do_dia(), "De volta ao começo do dia")


func sair_para_menu() -> void:
	await transicao(func() -> void:
		_fechar_tela()
		_zerar()
		await Jogo.voltar_ao_menu()
		abrir_menu_principal())


var _encerrando := false


## Fecha o programa.
func encerrar() -> void:
	if _encerrando:
		return
	_encerrando = true
	var audio := sistema("Audio")
	if audio and audio.has_method("encerrar"):
		await audio.encerrar()
	get_tree().quit()


## Vaga salva por último (0 = nenhuma).
func vaga_mais_nova() -> int:
	var melhor := 0
	var quando := -1
	for v in VAGAS:
		if Salvamento.existe(v):
			var t := FileAccess.get_modified_time(Salvamento.caminho(v))
			if t > quando:
				quando = t
				melhor = v
	return melhor


func _ao_terminar(motivo: String) -> void:
	cancelar_escolha()
	fechar_painel()
	if not em_teste:
		await get_tree().create_timer(1.6).timeout
	if Jogo.estado != Jogo.Estado.FIM:
		return
	var t: Control = load("res://interface/telas/fim.gd").new()
	t.motivo = motivo
	_mostrar_tela(t)


# ---------- Avisos e falas ----------

## Aviso curto no canto. tipo: "info", "bom", "ruim", "radio".
func notificar(texto: String, tipo: String = "info") -> void:
	ultimo_aviso = texto
	if texto != "":
		_hud.avisar(texto, tipo)


## Fala de personagem (legenda inferior).
func legenda(quem: String, texto: String, segundos: float = 4.0) -> void:
	_hud.legenda(quem, texto, segundos, false)


## Pixels lógicos da borda de baixo da tela ao topo das falas de agora (com a dica de tecla). 0 = nada ali.
func altura_das_falas() -> float:
	return _hud.altura_das_falas()


func _ao_radio(quem: String, texto: String) -> void:
	if radio_na_tela():
		return
	_hud.legenda(quem, texto, clampf(2.0 + texto.length() * 0.06, 3.5, 10.0), true)


func radio_na_tela() -> bool:
	var copom := sistema("Copom")
	return copom != null and copom.has_method("radio_aberto") and copom.radio_aberto()


## Autoload pelo nome, sem amarrar a compilação da Interface à dos outros sistemas (ou null).
func sistema(nome: String) -> Node:
	return get_node_or_null("/root/" + nome)


## Dica da tecla perto do centro inferior: mostrar_dica("Entrar: Padaria"). "" esconde. Pode chamar todo quadro.
func mostrar_dica(texto: String, tecla: String = "E") -> void:
	_hud.mostrar_dica(texto, tecla)


## Objetivo atual ("" limpa) e marcador opcional no mapa/bússola (Vector3 ou Node3D).
func definir_objetivo(texto: String, destino: Variant = null) -> void:
	_hud.objetivo(texto, destino)


func texto_objetivo() -> String:
	return _hud.texto_objetivo()


## Onde fica o objetivo atual (Vector3) ou null.
func ponto_objetivo() -> Variant:
	return _hud.ponto_destino()


## Marca feita pelo jogador no mapa: {"nome", "pos", "chegada"} ou {}. Fica no HUD e no minimapa, com ou sem objetivo, até ele chegar.
## "chegada" é a calçada mais próxima: quem marca o meio de um quarteirão também consegue chegar.
var marca := {}


func marcar(nome: String, pos: Variant) -> void:
	marca = {} if nome == "" else {"nome": nome, "pos": pos, "chegada": Mundo.calcada_perto(pos)}


func apps() -> Dictionary:
	return _apps


func abas_ficha() -> Dictionary:
	return _abas


# ---------- Perguntas ----------

## Pergunta com opções; pausa o controle do jogador e devolve o índice escolhido (-1 = cancelou/tempo esgotado/partida acabou).
## Cada opção: {"texto": String, "dica": String, "bloqueada": String}. Uso: var i := await Interface.escolher(...)
## segundos > 0: tempo limite em segundos reais.
func escolher(titulo: String, texto: String, opcoes: Array, segundos: float = 0.0, cancelavel: bool = false) -> int:
	if not respostas_teste.is_empty():
		await get_tree().process_frame
		return respostas_teste.pop_front() if not respostas_teste.is_empty() else -1
	if responder_teste.is_valid():
		await get_tree().process_frame
		return int(responder_teste.call(titulo, texto, opcoes))
	if opcoes.is_empty():
		return -1
	var g := _geracao
	while _escolha.ativa:
		await _escolha_livre
		if g != _geracao:
			return -1
	if Jogo.estado == Jogo.Estado.MENU or Jogo.estado == Jogo.Estado.FIM:
		await get_tree().process_frame
		return -1
	Jogo.travar("interface")
	var r: int = await _escolha.perguntar(titulo, texto, opcoes, segundos, cancelavel)
	Jogo.destravar("interface")
	_escolha_livre.emit()
	return r


## Há uma pergunta na tela agora.
func escolhendo() -> bool:
	return _escolha.ativa


## Fecha a pergunta aberta (e as que esperam na fila); todas devolvem -1.
func cancelar_escolha() -> void:
	_geracao += 1
	_escolha.responder(-1)


# ---------- Painéis ----------

## Abre um Control de tela cheia feito por outro sistema (rádio, vestiário, ficha...). Libera o mouse e trava o jogador.
## Esc fecha, a não ser que o painel tenha pode_fechar() -> bool e devolva false.
func abrir_painel(painel: Control) -> void:
	fechar_painel()
	_painel = painel
	Jogo.travar("painel")
	_camada_painel.add_child(painel)
	som("ui_papel")
	focar_primeiro(painel)


## Telas da própria Interface que ocupam o lugar do painel.
var _painel_id := ""


## id: "mapa", "celular" ou "ficha".
func abrir_proprio(id: String) -> void:
	abrir_painel(load("res://interface/telas/%s.gd" % id).new())
	_painel_id = id


func fechar_painel() -> void:
	var havia := is_instance_valid(_painel)
	if havia:
		_painel.queue_free()
	_painel = null
	_painel_id = ""
	Jogo.destravar("painel")
	if havia:
		painel_fechado.emit()


## Verdadeiro com qualquer tela aberta: painel, mapa, celular, ficha, pergunta ou pausa.
func painel_aberto() -> bool:
	return is_instance_valid(_painel) or _escolha.ativa or _tela != null


## Folha de papel pronta para abrir_painel(): conteúdo em .corpo, botões em .rodape.
func folha(titulo: String, nota: String = "", largura: float = 900.0, altura: float = 760.0) -> Folha:
	return Folha.new(titulo, nota, largura, altura)


## Põe o foco do teclado no primeiro controle utilizável.
func focar_primeiro(dentro: Control) -> void:
	await get_tree().process_frame
	if not is_instance_valid(dentro) or not dentro.is_inside_tree():
		return
	var atual := get_viewport().gui_get_focus_owner()
	if atual and dentro.is_ancestor_of(atual):
		return
	var alvo := dentro.find_next_valid_focus()
	if alvo and dentro.is_ancestor_of(alvo):
		alvo.grab_focus()


## Escurece, executa a ação e clareia: await Interface.transicao(func(): ..., "8 horas depois")
func transicao(acao: Callable, texto: String = "") -> void:
	if _transicoes > 0 or em_teste or not respostas_teste.is_empty() or responder_teste.is_valid():
		await acao.call()
		return
	_transicoes = 1
	Jogo.travar("transicao")
	_cortina_texto.text = texto
	_cortina_texto.modulate.a = 0.0
	_cortina.modulate.a = 0.0
	_cortina.visible = true
	var tw := create_tween()
	tw.tween_property(_cortina, "modulate:a", 1.0, 0.35)
	if texto != "":
		tw.tween_property(_cortina_texto, "modulate:a", 1.0, 0.2)
	await tw.finished
	var antes := Time.get_ticks_msec()
	await acao.call()
	var falta := (1.3 if texto != "" else 0.15) - (Time.get_ticks_msec() - antes) / 1000.0
	if falta > 0.0:
		await get_tree().create_timer(falta).timeout
	_transicoes = 0
	Jogo.destravar("transicao")
	var volta := create_tween()
	volta.tween_property(_cortina, "modulate:a", 0.0, 0.45)
	await volta.finished
	if _transicoes == 0:
		_cortina.visible = false


# ---------- Registros ----------

var _apps := {}
var _abas := {}


## Registra app do celular (tecla T). `criar` devolve um Control (área útil 440 × 700, rola na vertical).
func registrar_app(id: String, nome: String, criar: Callable) -> void:
	_apps[id] = {"nome": nome, "criar": criar}


## Registra uma aba da ficha do policial (tecla Tab). `criar` devolve um Control (área útil 1020 × 640, rola na vertical).
func registrar_aba_ficha(id: String, nome: String, criar: Callable) -> void:
	_abas[id] = {"nome": nome, "criar": criar}


## Registra elemento fixo do HUD, ex.: munição. zona: "sup_esq","sup_dir","inf_esq","inf_dir","centro".
func registrar_hud(id: String, controle: Control, zona: String) -> void:
	_hud.registrar(id, controle, zona)


func remover_hud(id: String) -> void:
	_hud.remover(id)


# ---------- Opções e salvamento ----------

func opcao(nome: String) -> Variant:
	return prefs.valores.get(nome)


## Muda, aplica e grava uma opção.
func definir_opcao(nome: String, valor: Variant) -> void:
	if prefs.valores.get(nome) == valor:
		return
	prefs.valores[nome] = valor
	if nome.begins_with("vol_"):
		prefs.aplicar_som()
	elif nome in ["texto", "tempo"]:
		prefs.aplicar_jogo(get_window())
	elif nome in ["qualidade", "resolucao", "tela_cheia", "vsync"]:
		prefs.aplicar_video(get_window(), not em_teste)
	prefs.gravar()
	opcoes_mudaram.emit()


var _bloqueios := {}


## `motivo` devolve String: por que não dá para salvar agora ("" = pode).
func registrar_bloqueio_salvar(id: String, motivo: Callable) -> void:
	_bloqueios[id] = motivo


## Motivo para não salvar agora, ou "".
func motivo_sem_salvar() -> String:
	var oc := sistema("Ocorrencias")
	if oc and not oc.ativa.is_empty():
		return "Ocorrência em andamento. Encerre antes de salvar."
	var ab := sistema("Abordagem")
	if ab and ab.em_andamento:
		return "Abordagem em andamento. Termine antes de salvar."
	if _escolha.ativa:
		return "Responda à pergunta antes de salvar."
	if _transicoes > 0:
		return "Espere um instante."
	if Jogo.estado == Jogo.Estado.PAUSADO and _pausou_preso:
		return "Termine o que está fazendo antes de salvar."
	for id in _bloqueios:
		if _bloqueios[id].is_valid():
			var m := str(_bloqueios[id].call())
			if m != "":
				return m
	return ""
