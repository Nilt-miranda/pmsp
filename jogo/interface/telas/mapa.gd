extends Control
## Guia de ruas de papel: desenha dados/mapa.json. Clicar em qualquer ponto, ou num lugar da lista, marca o caminho;
## clicar em cima da marca apaga.

const Estilo := preload("res://interface/estilo.gd")
const RUA := Color("#F7F3E8")
const Minimapa := preload("res://interface/minimapa.gd")
const CANETA := Minimapa.CANETA
const PAPEL_ABERTO := {"praca": Color("#A9BE8C"), "quadra": Color("#CF9A7C"), "estacionamento": Color("#B4B7B4"), "posto": Color("#B4B7B4")}
const COLUNAS := "ABCDEF"
## Nome encostado na beirada do terreno, para não cair em cima do vizinho. Os outros ficam centrados.
const LADO_DO_NOME := {"academia": "esquerda", "posto": "direita", "farmacia": "direita"}
## O nome inteiro encostaria no vizinho; na lista ele está completo.
const NOME_CURTO := {"posto": "Posto", "farmacia": "Farmácia", "estacionamento": "Estacionamento", "hospital": "Pronto-Socorro",
	"academia": "Academia", "delegacia": "98º DP"}
const CORPO_NOME := 17
const LADO := 640.0 ## coluna da direita, com a lista em duas colunas: cabe inteira até com o texto grande

var _folha: PanelContainer
var _mapa: Control
var _mapa_dados: Dictionary
var _limite := 262.0
var _marcado: PanelContainer


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)


func _ready() -> void:
	_mapa_dados = Dados.mapa()
	_limite = float(_mapa_dados.limite)
	_folha = Estilo.moldura("Papel")
	add_child(_folha)
	var h := Estilo.fileira(30)
	_folha.add_child(h)
	_mapa = Control.new()
	_mapa.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mapa.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_mapa.draw.connect(_desenhar)
	_mapa.clip_contents = true
	_mapa.mouse_default_cursor_shape = Control.CURSOR_CROSS
	_mapa.gui_input.connect(_ao_mexer_no_mapa)
	h.add_child(_mapa)
	var lado := Estilo.coluna(8)
	lado.custom_minimum_size.x = LADO
	lado.size_flags_horizontal = Control.SIZE_SHRINK_END
	h.add_child(lado)
	lado.add_child(Estilo.texto("Guia de ruas", "Titulo"))
	lado.add_child(Estilo.texto(_mapa_dados.nome, "Nota", true))
	if Interface.texto_objetivo() != "":
		lado.add_child(Estilo.campo("Objetivo", Interface.texto_objetivo()))
	lado.add_child(Estilo.texto("Você está em", "Nota"))
	var onde := Estilo.texto(_onde(), "Forte", true)
	onde.custom_minimum_size.x = LADO - 10.0
	lado.add_child(onde)
	_marcado = Estilo.campo("Sua marca", "")
	lado.add_child(_marcado)
	var ajuda := Estilo.texto("Clique no mapa ou na lista para marcar.", "Nota", true)
	ajuda.custom_minimum_size.x = LADO - 10.0
	lado.add_child(ajuda)
	var r := ScrollContainer.new()
	r.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	r.size_flags_vertical = Control.SIZE_EXPAND_FILL
	r.follow_focus = true
	lado.add_child(r)
	var lista := GridContainer.new()
	lista.columns = 2
	lista.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lista.add_theme_constant_override("h_separation", 12)
	lista.add_theme_constant_override("v_separation", 0)
	r.add_child(lista)
	for id: String in _mapa_dados.lugares:
		var l: Dictionary = _mapa_dados.lugares[id]
		var b := Estilo.botao("%s  %s" % [_quadra(Dados.vetor(l.porta)), l.nome], _marcar.bind(id), "BotaoLinha")
		b.name = id
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 22)
		for e: String in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
			b.add_theme_stylebox_override(e, _linha_baixa(Estilo.tema().get_stylebox(e, "BotaoLinha")))
		b.focus_entered.connect(_mapa.queue_redraw)
		b.focus_exited.connect(_mapa.queue_redraw)
		b.set_meta("lugar", id)
		lista.add_child(b)
	var pe := Estilo.fileira(12)
	pe.add_child(Estilo.botao("Apagar marca", _apagar))
	pe.add_child(Estilo.botao("Fechar", Interface.fechar_painel))
	pe.get_child(0).name = "apagar"
	lado.add_child(pe)
	_mostrar_marca()
	_folha.minimum_size_changed.connect(_acomodar, CONNECT_DEFERRED)
	_acomodar()


func _linha_baixa(c: StyleBox) -> StyleBox:
	var n: StyleBox = c.duplicate()
	n.content_margin_top = 4
	n.content_margin_bottom = 4
	n.content_margin_left = 8
	n.content_margin_right = 4
	return n


func _notification(o_que: int) -> void:
	if o_que == NOTIFICATION_RESIZED and _folha:
		_acomodar()


func _acomodar() -> void:
	var alt := size.y - 72.0
	_folha.size = Vector2(minf(alt - 56.0 + 30.0 + LADO + 72.0, size.x - 48.0), alt)
	_folha.position = ((size - _folha.size) / 2.0).round()


func _process(_delta: float) -> void:
	_mapa.queue_redraw()


func _marcar(id: String) -> void:
	var l: Dictionary = _mapa_dados.lugares[id]
	_por_marca(l.nome, Dados.vetor(l.porta))


func _por_marca(nome: String, pos: Vector3) -> void:
	Interface.marcar(nome, pos)
	Interface.som("ui_carimbo")
	_mostrar_marca()


func _mostrar_marca() -> void:
	var tem: bool = not Interface.marca.is_empty()
	_folha.find_child("apagar", true, false).visible = tem
	_marcado.visible = tem
	_marcado.get_meta("valor").text = Interface.marca.get("nome", "")


func _apagar() -> void:
	Interface.marcar("", null)
	_mostrar_marca()
	Interface.focar_primeiro(self)


func _ao_mexer_no_mapa(ev: InputEvent) -> void:
	var b := ev as InputEventMouseButton
	if b == null or not b.pressed or b.button_index != MOUSE_BUTTON_LEFT:
		return
	var m := (b.position - Vector2(MARGEM, MARGEM)) / _escala() - Vector2(_limite, _limite)
	if absf(m.x) > _limite or absf(m.y) > _limite:
		return
	if not Interface.marca.is_empty() and b.position.distance_to(_p(Interface.marca.pos.x, Interface.marca.pos.z)) < 14.0:
		_apagar()
		return
	# Em cima de um lugar conhecido, vale a porta dele. A praça é grande: vale o ponto clicado.
	for id: String in _mapa_dados.lugares:
		var t: Dictionary = _mapa_dados.lugares[id].terreno
		if id != "praca" and m.x >= t.x[0] and m.x <= t.x[1] and m.y >= t.z[0] and m.y <= t.z[1]:
			_marcar(id)
			return
	var pos := Vector3(m.x, 0, m.y)
	pos.y = Mundo.altura_piso(pos)
	_por_marca(Mundo.endereco_em(pos), pos)


func _posicao() -> Vector3:
	if Mundo.interior_atual != "":
		return Dados.vetor(Dados.lugar(Mundo.interior_atual).porta)
	return Jogo.jogador.global_position if is_instance_valid(Jogo.jogador) else Vector3.ZERO


func _onde() -> String:
	if Mundo.interior_atual != "":
		return Dados.lugar(Mundo.interior_atual).nome
	return Mundo.endereco_em(_posicao())


## Quadrante do guia, como "B3".
func _quadra(p: Vector3) -> String:
	var n := COLUNAS.length()
	return "%s%d" % [COLUNAS[clampi(int((p.x + _limite) / (2.0 * _limite) * n), 0, n - 1)], clampi(int((p.z + _limite) / (2.0 * _limite) * n), 0, n - 1) + 1]


const MARGEM := 30.0


func _escala() -> float:
	return (minf(_mapa.size.x, _mapa.size.y) - MARGEM) / (2.0 * _limite)


func _p(x: float, z: float) -> Vector2:
	return Vector2(MARGEM, MARGEM) + Vector2(x + _limite, z + _limite) * _escala()


func _ret(x: Array, z: Array) -> Rect2:
	var a := _p(x[0], z[0])
	return Rect2(a, _p(x[1], z[1]) - a)


func _desenhar() -> void:
	var m := _mapa
	var e := _escala()
	var tudo := Rect2(_p(-_limite, -_limite), Vector2.ONE * 2.0 * _limite * e)
	var i := 0
	for id: String in _mapa_dados.bairros:
		var b: Dictionary = _mapa_dados.bairros[id]
		m.draw_rect(_ret(b.x, b.z), [Color("#D6CDB4"), Color("#CFC4A8"), Color("#D9D3BC"), Color("#CDBFA2")][i % 4])
		i += 1
	# Terrenos dos lugares
	for id: String in _mapa_dados.lugares:
		var t: Dictionary = _mapa_dados.lugares[id].terreno
		var r := _ret(t.x, t.z)
		if PAPEL_ABERTO.has(id):
			m.draw_rect(r, PAPEL_ABERTO[id])
			m.draw_rect(r, Estilo.TINTA, false, 1.5)
		else:
			m.draw_rect(r, Estilo.ASFALTO_CLARO)
			m.draw_rect(r, RUA, false, 1.5)
	# Ruas: contorno primeiro, miolo depois, para os cruzamentos ficarem abertos.
	var ruas: Dictionary = _mapa_dados.ruas
	var a: float = ruas.extensao[0]
	var z: float = ruas.extensao[1]
	for passo in 2:
		var cor := Color(Estilo.TINTA, 0.55) if passo == 0 else RUA
		var extra := 3.0 if passo == 0 else 0.0
		for r: Dictionary in ruas.norte_sul:
			m.draw_line(_p(r.x, a), _p(r.x, z), cor, r.largura * e + extra)
		for r: Dictionary in ruas.leste_oeste:
			m.draw_line(_p(a, r.z), _p(z, r.z), cor, r.largura * e + extra)
	var f := Estilo.fonte(600)
	var tam := 16
	for r: Dictionary in ruas.leste_oeste:
		for centro: float in [-180.0, 60.0]:
			_nome_rua(f, r.nome, _p(centro, r.z), 0.0, tam)
	for r: Dictionary in ruas.norte_sul:
		for centro: float in [-170.0, 60.0]:
			_nome_rua(f, r.nome, _p(r.x, centro), -PI / 2.0, tam)
	# Bairros
	var fb := Estilo.fonte(900)
	for id: String in _mapa_dados.bairros:
		var b: Dictionary = _mapa_dados.bairros[id]
		var c := _p((b.x[0] + b.x[1]) / 2.0, b.z[0] + 46.0 if b.z[0] < 0 else b.z[1] - 62.0)
		var l := fb.get_string_size(b.nome, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
		m.draw_string(fb, c - Vector2(l / 2.0, 0), b.nome, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color(Estilo.TINTA, 0.42))
	# Nomes dos lugares, em etiqueta clara abaixo ou acima do terreno
	var foco := get_viewport().gui_get_focus_owner()
	var fl := Estilo.fonte(800)
	var rotulos := _rotulos()
	for id: String in rotulos:
		var caixa: Rect2 = rotulos[id].caixa
		var pos := caixa.position + Vector2(0, 14)
		var aceso: bool = foco != null and foco.has_meta("lugar") and foco.get_meta("lugar") == id
		if aceso:
			var t: Dictionary = _mapa_dados.lugares[id].terreno
			m.draw_rect(Rect2(pos + Vector2(-6, -18), Vector2(caixa.size.x + 12, 25)), Estilo.AMARELO)
			m.draw_rect(_ret(t.x, t.z).grow(3), Estilo.AMARELO, false, 4.0)
		else:
			m.draw_string_outline(fl, pos, rotulos[id].texto, HORIZONTAL_ALIGNMENT_LEFT, -1, CORPO_NOME, 5, Color("#D6CDB4"))
		m.draw_string(fl, pos, rotulos[id].texto, HORIZONTAL_ALIGNMENT_LEFT, -1, CORPO_NOME, Estilo.TINTA)
	# Grade do guia
	var n := COLUNAS.length()
	var fm := Estilo.fonte(700, true)
	for k in n:
		var meio := (k + 0.5) / n * tudo.size.x
		m.draw_string(fm, Vector2(tudo.position.x + meio - 6, 20), COLUNAS[k], HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Estilo.TINTA)
		m.draw_string(fm, Vector2(4, tudo.position.y + meio + 7), str(k + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Estilo.TINTA)
		if k > 0:
			var d := float(k) / n * tudo.size.x
			m.draw_line(tudo.position + Vector2(d, 0), Vector2(tudo.position.x + d, tudo.end.y), Color(Estilo.TINTA, 0.13), 1.0)
			m.draw_line(tudo.position + Vector2(0, d), Vector2(tudo.end.x, tudo.position.y + d), Color(Estilo.TINTA, 0.13), 1.0)
	m.draw_rect(tudo, Estilo.TINTA, false, 2.5)
	# Destino circulado à caneta e marca feita pelo jogador
	var alvo: Variant = Interface.ponto_objetivo()
	if alvo != null:
		if alvo.y < -100.0: # dentro do prédio em que você está
			alvo = _posicao()
		_circular(_p(alvo.x, alvo.z), Estilo.VERMELHO)
	if not Interface.marca.is_empty():
		var q := _p(Interface.marca.pos.x, Interface.marca.pos.z)
		for s in [-1.0, 1.0]:
			m.draw_line(q + Vector2(-11, -11 * s), q + Vector2(11, 11 * s), CANETA, 4.0, true)
	# Você
	var eu := _posicao()
	var c := _p(clampf(eu.x, -_limite, _limite), clampf(eu.z, -_limite, _limite))
	var giro := 0.0
	if is_instance_valid(Jogo.jogador) and Mundo.interior_atual == "":
		var fr: Vector3 = -Jogo.jogador.global_basis.z
		giro = Vector2(fr.x, fr.z).angle() + PI / 2.0
	var pts := PackedVector2Array()
	for v in [Vector2(0, -17), Vector2(12, 13), Vector2(0, 7), Vector2(-12, 13)]:
		pts.append(c + v.rotated(giro))
	m.draw_colored_polygon(pts, Estilo.TINTA)
	pts.append(pts[0])
	m.draw_polyline(pts, RUA, 2.5, true)


## Nome de cada lugar e a caixa que ele ocupa no desenho: acima ou abaixo do terreno, do lado de dentro do quarteirão.
func _rotulos() -> Dictionary:
	var saida := {}
	var fl := Estilo.fonte(800)
	var tudo := Rect2(_p(-_limite, -_limite), Vector2.ONE * 2.0 * _limite * _escala())
	for id: String in _mapa_dados.lugares:
		var lugar: Dictionary = _mapa_dados.lugares[id]
		var texto: String = NOME_CURTO.get(id, lugar.nome)
		var larg := fl.get_string_size(texto, HORIZONTAL_ALIGNMENT_LEFT, -1, CORPO_NOME).x
		var r := _ret(lugar.terreno.x, lugar.terreno.z)
		var x := r.get_center().x - larg / 2.0
		match LADO_DO_NOME.get(id, ""):
			"esquerda":
				x = r.position.x
			"direita":
				x = r.end.x - larg
		var base: float = r.position.y - 8.0 if lugar.frente[2] > 0 else r.end.y + 21.0
		if id == "praca":
			base = r.get_center().y + 6.0
		x = clampf(x, tudo.position.x + 6.0, tudo.end.x - larg - 6.0)
		saida[id] = {"texto": texto, "caixa": Rect2(x, base - 14.0, larg, 18.0)}
	return saida


func _nome_rua(f: Font, nome: String, onde: Vector2, giro: float, tam: int) -> void:
	var l := f.get_string_size(nome, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x
	_mapa.draw_set_transform(onde, giro)
	_mapa.draw_string(f, Vector2(-l / 2.0, tam * 0.36), nome, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, Estilo.TINTA)
	_mapa.draw_set_transform(Vector2.ZERO)


## Volta e meia de caneta, torta de propósito.
func _circular(c: Vector2, cor: Color) -> void:
	var pts := PackedVector2Array()
	for k in 52:
		var ang := k / 36.0 * TAU
		var raio := 21.0 + sin(k * 0.21) * 3.0 + k * 0.08
		pts.append(c + Vector2(cos(ang) * raio * 1.15, sin(ang) * raio))
	_mapa.draw_polyline(pts, cor, 3.5, true)
