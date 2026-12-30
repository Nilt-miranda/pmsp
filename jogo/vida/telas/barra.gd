extends Control
## Medida de formulário: rótulo, régua com marcas e valor. Vermelha quando está ruim; seta quando está caindo.

const Estilo := preload("res://interface/estilo.gd")

var rotulo := ""
var valor := 0.0
var ruim := false
var caindo := false


func _init(r: String, v: float, esta_ruim: bool = false, em_queda: bool = false) -> void:
	rotulo = r
	valor = clampf(v, 0.0, 100.0)
	ruim = esta_ruim
	caindo = em_queda
	custom_minimum_size = Vector2(380, 36)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var tinta := Estilo.VERMELHO if ruim else Estilo.TINTA
	var x := size.x * 0.48
	var fim := size.x - 56.0
	var y := size.y / 2.0
	draw_string(Estilo.fonte(500), Vector2(0, y + 8), rotulo, HORIZONTAL_ALIGNMENT_LEFT, x - 8.0, 22, tinta)
	draw_rect(Rect2(x, y - 7, fim - x, 14), Color(Estilo.TINTA, 0.12))
	draw_rect(Rect2(x, y - 7, (fim - x) * valor / 100.0, 14), tinta)
	for i in 11:
		var mx := lerpf(x, fim, i / 10.0)
		draw_line(Vector2(mx, y + 7), Vector2(mx, y + (13 if i % 5 == 0 else 10)), Color(Estilo.TINTA, 0.6), 1.0)
	draw_string(Estilo.fonte(600, true), Vector2(fim + 10, y + 8), str(int(roundf(valor))), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, tinta)
	if caindo:
		var p := Vector2(x + (fim - x) * valor / 100.0 + 12.0, y)
		draw_colored_polygon(PackedVector2Array([p + Vector2(-6, -5), p + Vector2(6, -5), p + Vector2(0, 6)]), Estilo.VERMELHO)
