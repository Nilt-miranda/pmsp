extends Control
## Tela da sinuca do Bar do Tonhão. Mouse mira, segurar e soltar o botão esquerdo dá a força. Esc larga o taco.

signal terminou(resultado: String) ## "venceu", "perdeu" ou "largou"

const Estilo := preload("res://interface/estilo.gd")
const Regras := preload("res://carreira/sinuca_regras.gd")
const CORES: Array[Color] = [Color("#EFEBDD"), Color("#D9A92B"), Color("#28508C"), Color("#A8322B"), Color("#5A3A78"), Color("#C4672A"), Color("#2C6B45"), Color("#1E1F22")]
const PANO := Color("#2E5E4A")
const MADEIRA := Color("#4A2E1F")
const CARGA := 1.3 ## segundos até a força máxima
const BORDA := 34.0

var regras := Regras.new()
var adversario := "Tonhão"
var habilidade := 0.5
var _carga := -1.0
var _espera := 1.0
var _texto: Label
var _acabou := false


func _init(nome: String = "Tonhão", quanto_joga: float = 0.5) -> void:
	adversario = nome
	habilidade = quanto_joga
	set_anchors_preset(Control.PRESET_FULL_RECT)


func _ready() -> void:
	var fundo := ColorRect.new()
	fundo.color = Color(Estilo.ASFALTO, 0.82)
	fundo.set_anchors_preset(Control.PRESET_FULL_RECT)
	fundo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fundo.show_behind_parent = true
	add_child(fundo)
	_texto = Estilo.texto("", "Claro")
	_texto.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_texto.offset_top = 46
	_texto.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_texto)
	var ajuda := Estilo.texto("Mire com o mouse. Segure o botão esquerdo para dar força e solte para tacar. Esc larga o taco.", "NotaClara")
	ajuda.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	ajuda.offset_top = -70
	ajuda.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(ajuda)
	regras.bateu.connect(func(f: float) -> void: Audio.tocar("bola_sinuca", null, linear_to_db(f)))
	regras.caiu.connect(func(_n: int) -> void: Audio.tocar("bola_cacapa"))
	tree_exiting.connect(func() -> void: _fim("largou"))


func _fim(resultado: String) -> void:
	if not _acabou:
		_acabou = true
		terminou.emit(resultado)


func _mesa() -> Rect2:
	var l := minf(size.x - 160.0, (size.y - 260.0) * 2.0)
	return Rect2((size - Vector2(l, l / 2.0)) / 2.0, Vector2(l, l / 2.0))


func _na_tela(p: Vector2) -> Vector2:
	var m := _mesa()
	return m.position + p * m.size.x / Regras.LARGURA


func _direcao() -> Vector2:
	return get_local_mouse_position() - _na_tela(regras.bolas[0].p)


func _gui_input(evento: InputEvent) -> void:
	var b := evento as InputEventMouseButton
	if b == null or b.button_index != MOUSE_BUTTON_LEFT:
		return
	accept_event()
	if b.pressed and regras.vez == 0 and regras.parado() and regras.vencedor < 0:
		_carga = 0.0
	elif not b.pressed and _carga >= 0.0:
		var f := _carga / CARGA
		_carga = -1.0
		_tacar(_direcao(), f)


func _tacar(d: Vector2, f: float) -> void:
	Audio.tocar("bola_sinuca", null, linear_to_db(clampf(f, 0.1, 1.0)))
	regras.tacar(d, f)


func _process(delta: float) -> void:
	if _carga >= 0.0:
		_carga = minf(_carga + delta, CARGA)
	regras.andar(minf(delta, 0.05))
	if regras.vencedor >= 0:
		_espera -= delta
		if _espera <= 0.0:
			_fim("venceu" if regras.vencedor == 0 else "perdeu")
	elif regras.parado() and regras.vez == 1:
		_espera -= delta
		if _espera <= 0.0:
			_espera = 1.0
			var t := regras.mirar(habilidade)
			_tacar(t.direcao, t.forca)
	else:
		_espera = 1.0
	_texto.text = "Você %d  ×  %d %s        %s" % [regras.placar[0], regras.placar[1], adversario,
		"Fim de jogo" if regras.vencedor >= 0 else "Sua vez" if regras.vez == 0 else "Vez de %s" % adversario]
	queue_redraw()


func _draw() -> void:
	var m := _mesa()
	var u := m.size.x / Regras.LARGURA
	draw_rect(m.grow(BORDA), MADEIRA)
	draw_rect(m.grow(BORDA), MADEIRA.darkened(0.4), false, 3.0)
	draw_rect(m.grow(7.0), PANO.darkened(0.35))
	draw_rect(m, PANO)
	draw_line(_na_tela(Vector2(25, 0)), _na_tela(Vector2(25, 50)), PANO.lightened(0.18), 2.0, true)
	for c in Regras.CACAPAS:
		draw_circle(_na_tela(c), Regras.BOCA * u, Color("#101213"), true, -1.0, true)
	var fonte := Estilo.fonte(800)
	for b in regras.bolas:
		if b.fora:
			continue
		var p := _na_tela(b.p)
		draw_circle(p + Vector2(2, 3), Regras.RAIO * u, Color(0, 0, 0, 0.3), true, -1.0, true)
		draw_circle(p, Regras.RAIO * u, CORES[b.n], true, -1.0, true)
		if b.n > 0:
			draw_circle(p, Regras.RAIO * u * 0.58, CORES[0], true, -1.0, true)
			var t := roundi(Regras.RAIO * u * 0.95)
			var largura := fonte.get_string_size(str(b.n), HORIZONTAL_ALIGNMENT_LEFT, -1, t).x
			draw_string(fonte, p + Vector2(-largura / 2.0, t * 0.36), str(b.n), HORIZONTAL_ALIGNMENT_LEFT, -1, t, Estilo.TINTA)
	if regras.vez == 0 and regras.parado() and regras.vencedor < 0:
		_desenhar_mira(u)


func _desenhar_mira(u: float) -> void:
	var d := _direcao().normalized()
	if d.is_zero_approx():
		return
	var branca := _na_tela(regras.bolas[0].p)
	var v := regras.previsao(d)
	var fim := _na_tela(v.fim)
	draw_line(branca + d * Regras.RAIO * u, fim, Color(1, 1, 1, 0.55), 2.0, true)
	draw_arc(fim, Regras.RAIO * u, 0, TAU, 28, Color(1, 1, 1, 0.7), 2.0, true)
	if v.alvo != null:
		var bola := _na_tela(v.bola)
		draw_line(bola, bola + v.alvo * 90.0, Color(Estilo.AMARELO, 0.8), 2.0, true)
	var f := maxf(_carga, 0.0) / CARGA
	var ponta := branca - d * (Regras.RAIO * u + 10.0 + f * 90.0)
	draw_line(ponta, ponta - d * 420.0, Color("#B98A54"), 9.0, true)
	draw_line(ponta, ponta - d * 12.0, Color("#DAD5C8"), 9.0, true)
