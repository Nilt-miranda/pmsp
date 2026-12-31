extends RefCounted
## Peças de tela do combate: munição, mira, luta e o escurecer de quem apanha.

const PAPEL := Color("#E8E2D3")
const TINTA := Color("#1B1E21")
const ASFALTO := Color("#14171A")
const AMARELO := Color("#E3B23C")
const VERMELHO := Color("#B3202A")
const MONO := preload("res://comum/fontes/OverpassMono.ttf")


## Etiqueta de almoxarifado com carregador e reserva.
class Municao extends Control:
	var nome := ""
	var pente := 0
	var reserva := 0
	var recarga := -1.0 ## 0..1 enquanto recarrega

	func _init() -> void:
		custom_minimum_size = Vector2(250, 76)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		hide()

	func mostrar(n: String, p: int, r: int, rec: float) -> void:
		if n == nome and p == pente and r == reserva and rec == recarga and visible:
			return
		nome = n
		pente = p
		reserva = r
		recarga = rec
		show()
		queue_redraw()

	func _draw() -> void:
		var f := get_theme_default_font()
		draw_colored_polygon(PackedVector2Array([Vector2(10, 0), Vector2(size.x, 0), size, Vector2(0, size.y), Vector2(0, 10)]), Color(PAPEL, 0.94))
		draw_line(Vector2(12, 32), Vector2(size.x - 12, 32), Color(TINTA, 0.35), 1.0)
		draw_string(f, Vector2(14, 24), nome, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, TINTA)
		if recarga >= 0.0:
			draw_string(f, Vector2(14, 59), "Recarregando", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, TINTA)
			draw_rect(Rect2(14, 67, (size.x - 28) * recarga, 3), TINTA)
			return
		draw_string(MONO, Vector2(14, 64), "%02d" % pente, HORIZONTAL_ALIGNMENT_LEFT, -1, 32, VERMELHO if pente == 0 else TINTA)
		draw_string(MONO, Vector2(60, 62), "/%d" % reserva, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(TINTA, 0.75))
		if pente == 0:
			draw_string(f, Vector2(122, 62), "R recarrega" if reserva > 0 else "sem munição", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, VERMELHO)


## Quatro traços que abrem com a dispersão real do próximo tiro.
class Mira extends Control:
	var abertura := 0.0 ## pixels
	var perigo := false ## refém ou terceiro na linha

	func _init() -> void:
		custom_minimum_size = Vector2(4, 4)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		hide()

	func mostrar(a: float, p: bool) -> void:
		show()
		if absf(a - abertura) > 0.4 or p != perigo:
			abertura = a
			perigo = p
			queue_redraw()

	func _draw() -> void:
		var o := size / 2.0
		var cor := VERMELHO if perigo else PAPEL
		for d: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
			var a := o + d * (abertura + 3.0)
			draw_line(a, a + d * 11.0, Color(ASFALTO, 0.8), 4.0)
			draw_line(a, a + d * 11.0, cor, 2.0)
		draw_circle(o, 1.6, cor)
		if perigo:
			var f := get_theme_default_font()
			var t := "Tem gente na linha de tiro"
			var p := o + Vector2(-f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x / 2.0, 64)
			draw_string_outline(f, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, 6, ASFALTO)
			draw_string(f, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, PAPEL)


## Luta: o que ele vai fazer, o tempo para responder, as quatro respostas e o fôlego dos dois.
class Luta extends Control:
	const TECLAS := [["golpear", "Clique esq.", "Golpear"], ["bloquear", "Clique dir.", "Bloquear"],
		["soltar", "Espaço", "Soltar-se"], ["imobilizar", "E", "Imobilizar"]]
	var aviso := ""
	var resta := 0.0
	var seu := 1.0
	var dele := 1.0
	var nome_dele := "Ele"
	var escolhida := ""
	var certa := ""
	var retorno := false
	const BASE := 216.0 ## da borda de baixo: três falas de uma linha cabem embaixo
	const FOLGA := 12.0

	func _init() -> void:
		custom_minimum_size = Vector2(760, 206)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		hide()

	func _draw() -> void:
		var f := get_theme_default_font()
		draw_rect(Rect2(Vector2.ZERO, size), Color(ASFALTO, 0.86))
		draw_string(f, Vector2(24, 46), aviso, HORIZONTAL_ALIGNMENT_LEFT, size.x - 48, 32, PAPEL)
		if not retorno:
			draw_rect(Rect2(24, 62, (size.x - 48) * resta, 5), AMARELO)
		var l := (size.x - 48.0 - 36.0) / 4.0
		for i in 4:
			var t: Array = TECLAS[i]
			var r := Rect2(24 + i * (l + 12), 82, l, 62)
			var foi: bool = t[0] == escolhida
			draw_rect(r, PAPEL if foi else Color(PAPEL, 0.1))
			draw_rect(r, Color(PAPEL, 0.55), false, 1.0)
			var cor := TINTA if foi else PAPEL
			draw_string(f, r.position + Vector2(12, 25), t[1], HORIZONTAL_ALIGNMENT_LEFT, l - 16, 20, Color(cor, 0.8))
			draw_string(f, r.position + Vector2(12, 51), t[2], HORIZONTAL_ALIGNMENT_LEFT, l - 16, 23, cor)
			if retorno and t[0] == certa and not foi:
				draw_rect(Rect2(r.position + Vector2(0, r.size.y - 4), Vector2(l, 4)), PAPEL)
		_barra(f, Vector2(24, 174), "Você", seu, l * 2 + 12)
		_barra(f, Vector2(24 + (l + 12) * 2, 174), nome_dele, dele, l * 2 + 12)

	## Fala longa quebra em várias linhas e sobe: o painel sobe junto, para nada cobrir as barras de fôlego.
	func _process(delta: float) -> void:
		if not visible:
			offset_bottom = -BASE
			offset_top = offset_bottom - custom_minimum_size.y
			return
		var quer := maxf(BASE, Interface.altura_das_falas() + FOLGA)
		var agora := -offset_bottom
		# Sobe na hora, para a fala nunca passar por cima; desce devagar.
		agora = quer if quer > agora else lerpf(agora, quer, 1.0 - exp(-delta * 6.0))
		offset_bottom = -agora
		offset_top = offset_bottom - custom_minimum_size.y

	func _barra(f: Font, p: Vector2, nome: String, v: float, larg: float) -> void:
		draw_string(f, p + Vector2(0, 10), nome, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, PAPEL)
		var r := Rect2(p + Vector2(54, -2), Vector2(larg - 54, 10))
		draw_rect(r, Color(PAPEL, 0.16))
		draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(v, 0, 1), 10)), VERMELHO if v < 0.25 else PAPEL)


## Escurece as bordas quando o policial é atingido.
class Dor extends Control:
	var forca := 0.0

	func _init() -> void:
		set_anchors_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		hide()

	func bater(qtd: float) -> void:
		forca = clampf(forca + qtd / 45.0, 0.25, 0.85)
		show()

	func _process(delta: float) -> void:
		if forca <= 0.0:
			return
		forca = maxf(0.0, forca - delta * 0.6)
		visible = forca > 0.0
		queue_redraw()

	func _draw() -> void:
		var escuro := Color(0.05, 0.02, 0.02, forca)
		var nada := Color(0.05, 0.02, 0.02, 0.0)
		var b := size.y * 0.3
		for q: Array in [[Vector2.ZERO, Vector2(size.x, 0), Vector2(size.x, b), Vector2(0, b)],
				[Vector2(0, size.y), size, Vector2(size.x, size.y - b), Vector2(0, size.y - b)],
				[Vector2.ZERO, Vector2(0, size.y), Vector2(b, size.y), Vector2(b, 0)],
				[Vector2(size.x, 0), size, Vector2(size.x - b, size.y), Vector2(size.x - b, 0)]]:
			draw_polygon(PackedVector2Array(q), PackedColorArray([escuro, escuro, nada, nada]))
