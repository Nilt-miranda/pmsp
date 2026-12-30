extends PanelContainer
## Talão de perguntas na lateral direita: não cobre quem está falando. Reaproveita a mesma folha entre perguntas seguidas.

signal respondeu(indice: int)

const Estilo := preload("res://interface/estilo.gd")
const Linha := preload("res://interface/linha_opcao.gd")
const LARGURA := 540.0

var ativa := false
var cancelavel := false
var _titulo: Label
var _texto: Label
var _rolagem: ScrollContainer
var _linhas: VBoxContainer
var _tempo: Control
var _limite := 0.0
var _resta := 0.0
var _abertura := 0.0
var _movimento: Tween


func _init() -> void:
	theme_type_variation = "Talao"
	visible = false
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	add_child(v)
	_titulo = Estilo.texto("", "Subtitulo", true)
	_texto = Estilo.texto("", "", true)
	for l in [_titulo, _texto]:
		l.custom_minimum_size.x = LARGURA
		v.add_child(l)
	_tempo = Control.new()
	_tempo.custom_minimum_size.y = 8
	_tempo.draw.connect(_desenhar_tempo)
	v.add_child(_tempo)
	_rolagem = ScrollContainer.new()
	_rolagem.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_rolagem.follow_focus = true
	v.add_child(_rolagem)
	_linhas = VBoxContainer.new()
	_linhas.add_theme_constant_override("separation", 0)
	_linhas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rolagem.add_child(_linhas)


func perguntar(titulo: String, texto: String, opcoes: Array, segundos: float, pode_cancelar: bool) -> int:
	ativa = true
	cancelavel = pode_cancelar
	_limite = segundos
	_resta = segundos
	_abertura = 0.0
	_titulo.text = titulo
	_titulo.visible = titulo != ""
	_texto.text = texto
	_texto.visible = texto != ""
	_tempo.visible = segundos > 0.0
	Estilo.limpar(_linhas)
	for i in opcoes.size():
		var o: Dictionary = opcoes[i] if opcoes[i] is Dictionary else {"texto": str(opcoes[i])}
		var l := Linha.new(i + 1, str(o.get("texto", "")), str(o.get("dica", "")), str(o.get("bloqueada", "")), LARGURA)
		l.pressed.connect(responder.bind(i))
		_linhas.add_child(l)
	var nova := not visible
	visible = true
	_acomodar()
	focar()
	if _movimento:
		_movimento.kill()
	modulate.a = 1.0
	if nova:
		var x := position.x
		position.x = x + 60.0
		modulate.a = 0.0
		_movimento = create_tween().set_parallel()
		_movimento.tween_property(self, "position:x", x, 0.14).set_ease(Tween.EASE_OUT)
		_movimento.tween_property(self, "modulate:a", 1.0, 0.1)
	return await respondeu


## Mede tudo sem esperar quadro, para a folha não piscar entre uma pergunta e outra.
func _acomodar() -> void:
	var tela := get_parent_control().size
	var cabeca := 56.0 + 10.0
	for l in [_titulo, _texto]:
		if l.visible:
			l.size.x = LARGURA
			cabeca += l.get_theme_font("font").get_multiline_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, LARGURA,
				l.get_theme_font_size("font_size")).y + 14.0
	if _tempo.visible:
		cabeca += 18.0
	var h := 0.0
	for l in _linhas.get_children():
		h += l.get_combined_minimum_size().y
	h = minf(h, maxf(120.0, tela.y - cabeca - 48.0))
	_rolagem.custom_minimum_size = Vector2(LARGURA, h)
	reset_size()
	var total := cabeca + h
	position = Vector2(tela.x - LARGURA - 72.0 - 48.0, clampf(tela.y * 0.2, 24.0, maxf(24.0, tela.y - total - 32.0)))


func focar() -> void:
	for l in _linhas.get_children():
		if not l.disabled:
			l.grab_focus()
			return


func responder(indice: int) -> void:
	if not ativa:
		return
	# Tecla apertada antes de a pergunta aparecer não vale como resposta.
	if indice >= 0 and _abertura < 0.2:
		return
	if indice >= _linhas.get_child_count() or (indice >= 0 and _linhas.get_child(indice).disabled):
		return
	ativa = false
	respondeu.emit(indice)
	# Se a conversa não reabrir logo, recolhe a folha.
	if not ativa and is_inside_tree():
		if _movimento:
			_movimento.kill()
		_movimento = create_tween()
		_movimento.tween_interval(0.12)
		_movimento.tween_property(self, "modulate:a", 0.0, 0.1)
		_movimento.tween_callback(func(): visible = false)


func _process(delta: float) -> void:
	if not ativa or not is_visible_in_tree() or get_tree().paused:
		return
	_abertura += delta
	if _limite > 0.0:
		_resta -= delta
		_tempo.queue_redraw()
		if _resta <= 0.0:
			responder(-1)


func _desenhar_tempo() -> void:
	var l := _tempo.size.x
	_tempo.draw_rect(Rect2(0, 3, l, 2), Estilo.LINHA)
	_tempo.draw_rect(Rect2(0, 0, l * clampf(_resta / _limite, 0.0, 1.0), 8), Estilo.VERMELHO if _resta < 5.0 else Estilo.TINTA)
