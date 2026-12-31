extends Control
## Desenho de uma faixa de luta dobrada com nó. A preta tem a ponta vermelha.

var cor := Color.WHITE
var tem := true


func _init(arte: String, nivel: int, altura: float = 34.0) -> void:
	var f: Dictionary = Vida.academia.regras().faixas[arte][nivel]
	cor = Color(f.cor)
	tem = nivel > 0
	custom_minimum_size = Vector2(altura * 6.0, altura)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var a := size.y
	var tinta := Color("#1B1E21")
	var faixa := Rect2(0, a * 0.22, size.x, a * 0.4)
	if not tem:
		draw_rect(faixa, Color(tinta, 0.35), false, 1.5)
		return
	draw_rect(faixa, cor)
	draw_line(Vector2(0, faixa.get_center().y), Vector2(size.x, faixa.get_center().y), Color(tinta, 0.25), 1.0)
	draw_rect(faixa, tinta, false, 1.5)
	var m := Vector2(size.x / 2.0, faixa.get_center().y)
	for lado: float in [-1.0, 1.0]:
		var ponta := PackedVector2Array([m + Vector2(lado * a * 0.05, 0), m + Vector2(lado * a * 0.32, -a * 0.05),
			m + Vector2(lado * a * 0.75, a * 0.5), m + Vector2(lado * a * 0.48, a * 0.58)])
		draw_colored_polygon(ponta, cor)
		if cor.get_luminance() < 0.15:
			draw_colored_polygon(PackedVector2Array([ponta[1].lerp(ponta[2], 0.6), ponta[2], ponta[3], ponta[0].lerp(ponta[3], 0.6)]), Color("#B3202A"))
		ponta.append(ponta[0])
		draw_polyline(ponta, tinta, 1.5, true)
	var no := Rect2(m - Vector2(a * 0.17, a * 0.27), Vector2(a * 0.34, a * 0.54))
	draw_rect(no, cor.lightened(0.06))
	draw_rect(no, tinta, false, 1.5)
