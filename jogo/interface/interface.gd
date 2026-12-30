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
var _cortina: ColorRect
var _cortina_texto: Label
var _transicoes := 0
var _geracao := 0


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	em_teste = OS.get_cmdline_user_args().has("--sem-menu")
	if not em_teste:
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
	_escolha = Escolha.new()
	_camada(_raiz).add_child(_escolha)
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


func abrir_menu_principal() -> void:
	Jogo.novo_jogo()


# ---------- Avisos e falas ----------

## Aviso curto no canto. tipo: "info", "bom", "ruim", "radio".
func notificar(texto: String, tipo: String = "info") -> void:
	ultimo_aviso = texto
	if texto != "":
		_hud.avisar(texto, tipo)


## Fala de personagem (legenda inferior).
func legenda(quem: String, texto: String, segundos: float = 4.0) -> void:
	_hud.legenda(quem, texto, segundos, false)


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
	focar_primeiro(painel)


func fechar_painel() -> void:
	var havia := is_instance_valid(_painel)
	if havia:
		_painel.queue_free()
	_painel = null
	Jogo.destravar("painel")
	if havia:
		painel_fechado.emit()


## Verdadeiro com qualquer tela aberta: painel, mapa, celular, ficha, pergunta ou pausa.
func painel_aberto() -> bool:
	return is_instance_valid(_painel) or _escolha.ativa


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
	if not em_teste or prefs.arquivo != Preferencias.ARQUIVO:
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
	for id in _bloqueios:
		if _bloqueios[id].is_valid():
			var m := str(_bloqueios[id].call())
			if m != "":
				return m
	return ""
