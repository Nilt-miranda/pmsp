extends Control
## Folha de papel centralizada na tela, para painéis. Conteúdo vai em `corpo` (rola sozinho); botões em `rodape`.

const Estilo := preload("res://interface/estilo.gd")

var corpo: VBoxContainer
var rodape: HBoxContainer
var folha: PanelContainer
var titulo: Label
var _tamanho: Vector2


func _init(texto_titulo: String, nota: String = "", largura: float = 900.0, altura: float = 760.0) -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_tamanho = Vector2(largura, altura)
	folha = Estilo.moldura("Papel")
	add_child(folha)
	var v := Estilo.coluna(14)
	folha.add_child(v)
	var cab := Estilo.coluna(0)
	v.add_child(cab)
	titulo = Estilo.texto(texto_titulo, "Titulo", true)
	cab.add_child(titulo)
	if nota != "":
		cab.add_child(Estilo.texto(nota, "Nota", true))
	var traco := ColorRect.new()
	traco.color = Estilo.TINTA
	traco.custom_minimum_size.y = 3
	v.add_child(traco)
	var r := ScrollContainer.new()
	r.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	r.size_flags_vertical = Control.SIZE_EXPAND_FILL
	r.follow_focus = true
	v.add_child(r)
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_right", 14)
	m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m.size_flags_vertical = Control.SIZE_EXPAND_FILL
	r.add_child(m)
	corpo = Estilo.coluna(12)
	corpo.size_flags_vertical = Control.SIZE_EXPAND_FILL
	m.add_child(corpo)
	rodape = Estilo.fileira(14)
	v.add_child(rodape)
	folha.minimum_size_changed.connect(_acomodar, CONNECT_DEFERRED)


func _notification(o_que: int) -> void:
	if o_que == NOTIFICATION_RESIZED and folha:
		_acomodar()


func _acomodar() -> void:
	folha.size = Vector2(minf(_tamanho.x, size.x - 48.0), minf(_tamanho.y, size.y - 48.0))
	folha.position = ((size - folha.size) / 2.0).round()
