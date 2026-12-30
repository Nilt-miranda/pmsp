extends Control
## Celular do policial: aparelho simples, lista de aplicativos em texto. Os apps vêm de Interface.registrar_app().

const Estilo := preload("res://interface/estilo.gd")

var _aparelho: PanelContainer
var _tela: VBoxContainer
var _aberto := ""


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)


func _ready() -> void:
	_aparelho = PanelContainer.new()
	var c := Estilo.Caixa.new()
	c.cor = Color("#0C0E10")
	c.chanfro = 16.0
	c.borda = 2.0
	c.cor_borda = Color("#3A4147")
	c.sombra = 9.0
	c.margens(14, 22)
	_aparelho.add_theme_stylebox_override("panel", c)
	add_child(_aparelho)
	_tela = Estilo.coluna(0)
	_aparelho.add_child(_tela)
	_inicio()
	_acomodar()


func _notification(o_que: int) -> void:
	if o_que == NOTIFICATION_RESIZED and _aparelho:
		_acomodar()


func _acomodar() -> void:
	_aparelho.size = Vector2(508, minf(860.0, size.y - 60.0))
	_aparelho.position = size - _aparelho.size - Vector2(96, 30)


## Esc volta para a lista antes de guardar o celular.
func pode_fechar() -> bool:
	if _aberto == "":
		return true
	_inicio()
	return false


func _fundo(cor: Color, filho: Control, h: float, v: float) -> PanelContainer:
	var p := PanelContainer.new()
	var c := Estilo.Caixa.new()
	c.cor = cor
	c.margens(h, v)
	p.add_theme_stylebox_override("panel", c)
	p.add_child(filho)
	return p


func _inicio() -> void:
	_aberto = ""
	Estilo.limpar(_tela)
	var v := Estilo.coluna(0)
	var p := _fundo(Color("#2B3A35"), v, 28, 26)
	p.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tela.add_child(p)
	var hora := Estilo.texto(Relogio.texto_hora(), "TituloClaro")
	hora.name = "hora"
	hora.add_theme_font_size_override("font_size", 84)
	v.add_child(hora)
	v.add_child(Estilo.texto(Relogio.texto_data(), "Claro"))
	var esp := Control.new()
	esp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(esp)
	var r := ScrollContainer.new()
	r.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	r.follow_focus = true
	v.add_child(r)
	var lista := Estilo.coluna(0)
	r.add_child(lista)
	for id: String in Interface.apps():
		lista.add_child(Estilo.botao(Interface.apps()[id].nome, _abrir.bind(id), "BotaoCelular"))
	lista.add_child(Estilo.botao("Mapa", Interface.abrir_proprio.bind("mapa"), "BotaoCelular"))
	r.custom_minimum_size.y = minf(lista.get_child_count() * 58.0, 460.0)
	Interface.focar_primeiro(self)


func _abrir(id: String) -> void:
	_aberto = id
	Estilo.limpar(_tela)
	var cab := Estilo.fileira(14)
	cab.add_child(Estilo.botao("‹", _inicio, "BotaoCelular"))
	var t := Estilo.texto(Interface.apps()[id].nome, "ClaroForte")
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cab.add_child(t)
	_tela.add_child(_fundo(Color("#2B3A35"), cab, 8, 6))
	var r := ScrollContainer.new()
	r.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	r.follow_focus = true
	var p := _fundo(Color("#F1EDE2"), r, 20, 18)
	p.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tela.add_child(p)
	var conteudo: Control = Interface.apps()[id].criar.call()
	conteudo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	conteudo.size_flags_vertical = Control.SIZE_EXPAND_FILL
	r.add_child(conteudo)
	Interface.focar_primeiro(p)


func _process(_delta: float) -> void:
	var h: Label = _tela.find_child("hora", true, false)
	if h:
		h.text = Relogio.texto_hora()
