extends RefCounted
## Aparência única do jogo. Papelada e equipamento da rua, não painel genérico. Exemplos em interface/GUIA.md.
## Uso: const Estilo := preload("res://interface/estilo.gd")

const Caixa := preload("res://interface/caixa.gd")

const PAPEL := Color("#E8E2D3")
const PAPEL_ESCURO := Color("#D8D0BC")
const MANILA := Color("#D9C08F")
const TINTA := Color("#1B1E21")
const TINTA_FRACA := Color("#5A574F")
const LINHA := Color(0.106, 0.118, 0.129, 0.35)
const ASFALTO := Color("#14171A")
const ASFALTO_CLARO := Color("#2A2F33")
const AMARELO := Color("#E3B23C")
const VERMELHO := Color("#B3202A")
const VERDE := Color("#9BC27E")
const VISOR := Color("#12180F")

const T_NOTA := 20
const T_TEXTO := 24
const T_SUBTITULO := 28
const T_TITULO := 40

static var _tema: Theme
static var _fontes := {}


## Fonte com peso 100–900 (mono: 300–700).
static func fonte(peso: int = 500, mono: bool = false) -> Font:
	var chave := peso * (-1 if mono else 1)
	if not _fontes.has(chave):
		var f := FontVariation.new()
		f.base_font = load("res://comum/fontes/%s.ttf" % ("OverpassMono" if mono else "Overpass"))
		f.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): peso}
		_fontes[chave] = f
	return _fontes[chave]


static func tema() -> Theme:
	if _tema == null:
		_tema = _montar()
	return _tema


# ---------- Peças prontas ----------

## Texto. variacao: "" (24), "Titulo", "Subtitulo", "Forte", "Nota", "Alerta", "Mono", "Visor", "Claro", "ClaroForte", "NotaClara", "TituloClaro", "MonoClaro".
static func texto(t: String, variacao: String = "", quebra: bool = false) -> Label:
	var l := Label.new()
	l.text = t
	l.theme_type_variation = variacao
	if quebra:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


## variacao: "" (papel), "BotaoLinha" (lista), "BotaoEscuro", "BotaoVisor", "Aba".
static func botao(t: String, acao: Callable, variacao: String = "") -> Button:
	var b := Button.new()
	b.text = t
	b.theme_type_variation = variacao
	if variacao in ["BotaoLinha", "BotaoCelular"]:
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.pressed.connect(acao)
	return b


## Campo de formulário impresso: rótulo miúdo, valor preenchido e linha embaixo. Para mudar depois: campo.get_meta("valor").text = "..."
static func campo(rotulo: String, valor: String, mono: bool = false) -> PanelContainer:
	var p := PanelContainer.new()
	p.theme_type_variation = "Campo"
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	v.add_child(texto(rotulo, "Nota"))
	var l := texto(valor, "Mono" if mono else "Forte", true)
	v.add_child(l)
	p.add_child(v)
	p.set_meta("valor", l)
	return p


## Etiqueta de almoxarifado (papel manila, furo e canto cortado).
static func etiqueta(t: String) -> PanelContainer:
	var p := moldura("Etiqueta", texto(t, "Forte"))
	p.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return p


## Carimbo torto. Use com parcimônia: um por folha.
static func carimbo(t: String, cor: Color = VERMELHO) -> Control:
	var l := texto(t, "Forte")
	l.add_theme_color_override("font_color", cor)
	var c := Caixa.new()
	c.cor = Color.TRANSPARENT
	c.borda = 3.0
	c.cor_borda = cor
	c.margens(14, 5)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", c)
	p.add_child(l)
	p.rotation_degrees = -4.0
	p.modulate.a = 0.85
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Dentro de um Control solto porque contêiner zera a rotação.
	var base := Control.new()
	var larg := fonte(700).get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, T_TEXTO).x + 34.0
	base.custom_minimum_size = Vector2(larg, 52.0 + larg * 0.07)
	base.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.position = Vector2(2, 6.0 + larg * 0.07)
	base.add_child(p)
	return base


## PanelContainer com um dos fundos: "Papel", "Talao", "Etiqueta", "Visor", "Placa", "Asfalto", "Campo".
static func moldura(variacao: String, conteudo: Control = null) -> PanelContainer:
	var p := PanelContainer.new()
	p.theme_type_variation = variacao
	if conteudo:
		p.add_child(conteudo)
	return p


## Linha fina de formulário.
static func linha() -> HSeparator:
	return HSeparator.new()


static func coluna(espaco: int = 12) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", espaco)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return v


static func fileira(espaco: int = 16) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", espaco)
	h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return h


static func limpar(no: Node) -> void:
	for f in no.get_children():
		no.remove_child(f)
		f.queue_free()


# ---------- Tema ----------

static func _caixa(cor: Color, h: float, v: float) -> Caixa:
	var c := Caixa.new()
	c.cor = cor
	c.margens(h, v)
	return c


static func _contorno(cor: Color, borda: Color, largura: float, h: float, v: float, chanfro := 0.0) -> Caixa:
	var c := _caixa(cor, h, v)
	c.cor_borda = borda
	c.borda = largura
	c.chanfro = chanfro
	return c


static func _fibra() -> Texture2D:
	var im := Image.create_empty(192, 192, false, Image.FORMAT_RGBA8)
	var s := RandomNumberGenerator.new()
	s.seed = 57
	im.fill(Color(0, 0, 0, 0))
	for i in 5200:
		im.set_pixel(s.randi() % 192, s.randi() % 192, Color(0.25, 0.2, 0.12, s.randf_range(0.02, 0.13)))
	for i in 60:
		var p := Vector2(s.randf() * 192, s.randf() * 192)
		var d := Vector2.from_angle(s.randf() * TAU)
		for k in s.randi_range(4, 12):
			p += d
			d = d.rotated(s.randf_range(-0.3, 0.3))
			im.set_pixel(posmod(int(p.x), 192), posmod(int(p.y), 192), Color(0.3, 0.22, 0.12, 0.1))
	return ImageTexture.create_from_image(im)


static func _quadro(lado: int, dentro: Color, borda: Color, marca: Color = Color.TRANSPARENT) -> Texture2D:
	var im := Image.create_empty(lado, lado, false, Image.FORMAT_RGBA8)
	im.fill(borda)
	im.fill_rect(Rect2i(2, 2, lado - 4, lado - 4), dentro)
	if marca.a > 0.0:
		for i in range(5, lado - 5):
			for e in range(-1, 2):
				im.set_pixel(clampi(i + e, 0, lado - 1), i, marca)
				im.set_pixel(clampi(lado - 1 - i + e, 0, lado - 1), i, marca)
	return ImageTexture.create_from_image(im)


static func _pino(cor: Color) -> Texture2D:
	var im := Image.create_empty(14, 30, false, Image.FORMAT_RGBA8)
	im.fill(TINTA)
	im.fill_rect(Rect2i(2, 2, 10, 26), cor)
	return ImageTexture.create_from_image(im)


static func _texto_tipo(t: Theme, nome: String, peso: int, tam: int, cor: Color, mono := false) -> void:
	t.set_type_variation(nome, "Label")
	t.set_font("font", nome, fonte(peso, mono))
	t.set_font_size("font_size", nome, tam)
	t.set_color("font_color", nome, cor)


static func _botao_tipo(t: Theme, nome: String, normal: StyleBox, foco: StyleBox, inerte: StyleBox, c_normal: Color, c_foco: Color, c_inerte: Color) -> void:
	if nome != "Button" and nome != "OptionButton":
		t.set_type_variation(nome, "Button")
	t.set_stylebox("normal", nome, normal)
	for e in ["hover", "pressed", "hover_pressed", "focus"]:
		t.set_stylebox(e, nome, foco)
	t.set_stylebox("disabled", nome, inerte)
	t.set_color("font_color", nome, c_normal)
	for e in ["font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		t.set_color(e, nome, c_foco)
	t.set_color("font_disabled_color", nome, c_inerte)
	t.set_font("font", nome, fonte(700))
	t.set_font_size("font_size", nome, T_TEXTO)


static func _montar() -> Theme:
	var t := Theme.new()
	var fibra := _fibra()
	t.default_font = fonte(500)
	t.default_font_size = T_TEXTO

	# Textos (padrão: tinta sobre papel)
	t.set_color("font_color", "Label", TINTA)
	t.set_constant("line_spacing", "Label", 2)
	_texto_tipo(t, "Titulo", 800, T_TITULO, TINTA)
	_texto_tipo(t, "Subtitulo", 800, T_SUBTITULO, TINTA)
	_texto_tipo(t, "Forte", 700, T_TEXTO, TINTA)
	_texto_tipo(t, "Nota", 500, T_NOTA, TINTA_FRACA)
	_texto_tipo(t, "Alerta", 700, T_NOTA, VERMELHO)
	_texto_tipo(t, "Mono", 600, T_TEXTO, TINTA, true)
	_texto_tipo(t, "Visor", 500, T_TEXTO, VERDE, true)
	_texto_tipo(t, "Claro", 500, T_TEXTO, PAPEL)
	_texto_tipo(t, "ClaroForte", 700, T_TEXTO, PAPEL)
	_texto_tipo(t, "NotaClara", 500, T_NOTA, Color("#B9B4A6"))
	_texto_tipo(t, "TituloClaro", 800, T_TITULO, PAPEL)
	_texto_tipo(t, "MonoClaro", 600, T_TEXTO, PAPEL, true)
	t.set_color("default_color", "RichTextLabel", TINTA)
	t.set_font("normal_font", "RichTextLabel", fonte(500))
	t.set_font("bold_font", "RichTextLabel", fonte(800))
	t.set_font("mono_font", "RichTextLabel", fonte(500, true))
	for n in ["normal_font_size", "bold_font_size", "mono_font_size"]:
		t.set_font_size(n, "RichTextLabel", T_TEXTO)

	# Fundos
	for n in ["Papel", "Talao", "Etiqueta", "Visor", "Placa", "Asfalto", "Campo"]:
		t.set_type_variation(n, "PanelContainer")
	for n in ["PanelContainer", "Panel", "Papel", "Talao"]:
		var papel := _caixa(PAPEL, 36, 28)
		papel.fibra = fibra
		papel.sombra = 7.0
		papel.picote = n == "Talao"
		t.set_stylebox("panel", n, papel)
	var etiq := _contorno(MANILA, Color("#7A6234"), 1.5, 14, 6, 9.0)
	etiq.fibra = fibra
	etiq.furo = true
	etiq.content_margin_left = 34
	t.set_stylebox("panel", "Etiqueta", etiq)
	t.set_stylebox("panel", "Visor", _contorno(VISOR, Color("#050705"), 4.0, 22, 16, 4.0))
	var placa := _contorno(ASFALTO, PAPEL, 2.0, 20, 12, 4.0)
	placa.recuo = 4.0
	t.set_stylebox("panel", "Placa", placa)
	t.set_stylebox("panel", "Asfalto", _caixa(Color(ASFALTO, 0.88), 18, 10))
	var cam := _caixa(Color.TRANSPARENT, 2, 4)
	cam.sublinhado = 1.5
	cam.cor_borda = LINHA
	t.set_stylebox("panel", "Campo", cam)

	# Botões
	_botao_tipo(t, "Button", _contorno(Color.TRANSPARENT, TINTA, 2.0, 22, 9, 5.0), _contorno(AMARELO, TINTA, 2.0, 22, 9, 5.0),
		_contorno(Color.TRANSPARENT, LINHA, 1.5, 22, 9, 5.0), TINTA, TINTA, Color(TINTA, 0.45))
	_botao_tipo(t, "BotaoEscuro", _contorno(ASFALTO, Color(PAPEL, 0.75), 2.0, 22, 9, 5.0), _contorno(AMARELO, TINTA, 2.0, 22, 9, 5.0),
		_contorno(ASFALTO, Color(PAPEL, 0.25), 1.5, 22, 9, 5.0), PAPEL, TINTA, Color(PAPEL, 0.4))
	_botao_tipo(t, "BotaoVisor", _contorno(VISOR, Color(VERDE, 0.6), 1.5, 18, 8), _caixa(VERDE, 18, 8),
		_contorno(VISOR, Color(VERDE, 0.2), 1.5, 18, 8), VERDE, VISOR, Color(VERDE, 0.35))
	t.set_font("font", "BotaoVisor", fonte(600, true))
	var lin := _caixa(Color.TRANSPARENT, 12, 10)
	lin.sublinhado = 1.5
	lin.cor_borda = LINHA
	var lin_foco := _caixa(AMARELO, 12, 10)
	lin_foco.sublinhado = 1.5
	lin_foco.cor_borda = TINTA
	_botao_tipo(t, "BotaoLinha", lin, lin_foco, lin, TINTA, TINTA, Color(TINTA, 0.45))
	_botao_tipo(t, "BotaoValor", _caixa(Color.TRANSPARENT, 10, 5), _caixa(AMARELO, 10, 5), _caixa(Color.TRANSPARENT, 10, 5),
		TINTA, TINTA, Color(TINTA, 0.45))
	# Orelha de pasta: a escolhida tem a cor da folha.
	for n in ["Aba", "AbaAtual"]:
		var orelha := _contorno(MANILA if n == "Aba" else PAPEL, Color.TRANSPARENT, 0.0, 22, 12, 8.0)
		_botao_tipo(t, n, orelha, _contorno(AMARELO, Color.TRANSPARENT, 0.0, 22, 12, 8.0), orelha, TINTA, TINTA, TINTA)
	var cel := _caixa(Color.TRANSPARENT, 12, 11)
	cel.sublinhado = 1.5
	cel.cor_borda = Color(PAPEL, 0.25)
	_botao_tipo(t, "BotaoCelular", cel, _caixa(AMARELO, 12, 11), cel, PAPEL, TINTA, Color(PAPEL, 0.4))
	_botao_tipo(t, "OptionButton", _contorno(Color.TRANSPARENT, TINTA, 2.0, 16, 8, 5.0), _contorno(AMARELO, TINTA, 2.0, 16, 8, 5.0),
		_contorno(Color.TRANSPARENT, LINHA, 1.5, 16, 8, 5.0), TINTA, TINTA, Color(TINTA, 0.45))

	# Entradas
	for n in ["LineEdit", "TextEdit"]:
		var entrada := _caixa(Color(1, 1, 1, 0.35), 12, 8)
		entrada.sublinhado = 2.0
		entrada.cor_borda = TINTA
		var entrada_foco := _caixa(Color.TRANSPARENT, 12, 8)
		entrada_foco.sublinhado = 5.0
		entrada_foco.cor_borda = AMARELO
		t.set_stylebox("normal", n, entrada)
		t.set_stylebox("read_only", n, entrada)
		t.set_stylebox("focus", n, entrada_foco)
		t.set_color("font_color", n, TINTA)
		t.set_color("caret_color", n, TINTA)
		t.set_color("font_placeholder_color", n, Color(TINTA, 0.4))
		t.set_color("selection_color", n, Color(AMARELO, 0.7))
		t.set_color("font_selected_color", n, TINTA)
		t.set_font("font", n, fonte(700))
	t.set_stylebox("panel", "PopupMenu", _contorno(PAPEL, TINTA, 2.0, 8, 8))
	t.set_stylebox("hover", "PopupMenu", _caixa(AMARELO, 8, 4))
	t.set_color("font_color", "PopupMenu", TINTA)
	t.set_color("font_hover_color", "PopupMenu", TINTA)
	t.set_font_size("font_size", "PopupMenu", T_TEXTO)

	var vazio := _quadro(26, Color(1, 1, 1, 0.4), TINTA)
	var marcado := _quadro(26, Color(1, 1, 1, 0.4), TINTA, TINTA)
	for n in ["CheckBox", "CheckButton"]:
		for e in ["unchecked", "radio_unchecked", "unchecked_disabled"]:
			t.set_icon(e, n, vazio)
		for e in ["checked", "radio_checked", "checked_disabled"]:
			t.set_icon(e, n, marcado)
		for e in ["normal", "pressed", "disabled"]:
			t.set_stylebox(e, n, _caixa(Color.TRANSPARENT, 8, 6))
		for e in ["hover", "hover_pressed", "focus"]:
			t.set_stylebox(e, n, _caixa(AMARELO, 8, 6))
		for e in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
			t.set_color(e, n, TINTA)
		t.set_constant("h_separation", n, 12)

	# Régua (volumes, sensibilidade) e barras
	t.set_stylebox("slider", "HSlider", _caixa(Color(TINTA, 0.35), 0, 2))
	t.set_stylebox("grabber_area", "HSlider", _caixa(TINTA, 0, 2))
	t.set_stylebox("grabber_area_highlight", "HSlider", _caixa(TINTA, 0, 2))
	t.set_stylebox("focus", "HSlider", _contorno(Color.TRANSPARENT, AMARELO, 3.0, 0, 0))
	t.set_icon("grabber", "HSlider", _pino(TINTA))
	t.set_icon("grabber_highlight", "HSlider", _pino(AMARELO))
	t.set_icon("grabber_disabled", "HSlider", _pino(TINTA_FRACA))
	t.set_stylebox("background", "ProgressBar", _contorno(Color.TRANSPARENT, TINTA, 1.5, 0, 0))
	t.set_stylebox("fill", "ProgressBar", _caixa(TINTA, 0, 0))
	t.set_color("font_color", "ProgressBar", TINTA)
	t.set_font_size("font_size", "ProgressBar", T_NOTA)

	for n in ["VScrollBar", "HScrollBar"]:
		for e in ["scroll", "scroll_focus"]:
			t.set_stylebox(e, n, _caixa(Color(TINTA, 0.12), 4, 4))
		for e in ["grabber", "grabber_highlight", "grabber_pressed"]:
			t.set_stylebox(e, n, _caixa(Color(TINTA, 0.55 if e == "grabber" else 1.0), 4, 4))
	for n in ["HSeparator", "VSeparator"]:
		var traco := StyleBoxLine.new()
		traco.color = LINHA
		traco.thickness = 2
		traco.vertical = n == "VSeparator"
		t.set_stylebox("separator", n, traco)
	t.set_stylebox("panel", "TooltipPanel", _contorno(PAPEL, TINTA, 1.5, 12, 6))
	t.set_color("font_color", "TooltipLabel", TINTA)
	t.set_font_size("font_size", "TooltipLabel", T_NOTA)
	for n in ["ItemList", "Tree"]:
		t.set_stylebox("panel", n, _contorno(Color.TRANSPARENT, LINHA, 1.5, 8, 8))
		t.set_color("font_color", n, TINTA)
	return t
