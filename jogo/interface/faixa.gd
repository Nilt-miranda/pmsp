extends PanelContainer
## Tira de papel com seta e distância: uma para o objetivo, outra para a marca feita no guia de ruas.

const Estilo := preload("res://interface/estilo.gd")

var texto := ""
var _rotulo: Label
var _distancia: Label
var _seta := Control.new()
var _angulo := 0.0
var _cor: Color
var _prefixo: String ## vem antes da distância


func _init(cor: Color, prefixo: String = "") -> void:
	_cor = cor
	_prefixo = prefixo
	theme_type_variation = "Papel"
	var c: StyleBox = Estilo.tema().get_stylebox("panel", "Papel").duplicate()
	c.margens(14, 9)
	c.sombra = 4.0
	add_theme_stylebox_override("panel", c)
	size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	var f := Estilo.fileira(12)
	_seta.custom_minimum_size = Vector2(44, 44)
	_seta.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_seta.draw.connect(_desenhar_seta)
	f.add_child(_seta)
	var col := Estilo.coluna(0)
	_rotulo = Estilo.texto("", "Forte", true)
	_distancia = Estilo.texto(prefixo, "Nota")
	col.add_child(_rotulo)
	col.add_child(_distancia)
	f.add_child(col)
	add_child(f)


func escrever(t: String) -> void:
	if t == texto:
		return
	texto = t
	_rotulo.text = t
	visible = t != ""
	_rotulo.custom_minimum_size.x = minf(Estilo.fonte(700).get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, Estilo.T_TEXTO).x + 6.0, 380.0)
	reset_size()
	if visible and is_inside_tree():
		modulate.a = 0.0
		create_tween().tween_property(self, "modulate:a", 1.0, 0.4)


## `ate`: do jogador ao destino, em metros. null esconde seta e distância.
func apontar(ate: Variant, frente: Vector3 = Vector3.FORWARD) -> void:
	_seta.visible = ate != null
	_distancia.visible = ate != null or _prefixo != ""
	if ate == null:
		_distancia.text = _prefixo
		return
	var d := Vector2(ate.x, ate.z)
	var a := d.angle() - Vector2(frente.x, frente.z).angle()
	if absf(angle_difference(a, _angulo)) > 0.01:
		_angulo = a
		_seta.queue_redraw()
	var metros := d.length()
	var quanto := "No local" if metros < 8.0 else "%d m" % (int(metros / 5.0) * 5)
	_distancia.text = quanto if _prefixo == "" else "%s, %s" % [_prefixo, quanto.to_lower()]


func _desenhar_seta() -> void:
	var c := _seta.size / 2.0
	_seta.draw_arc(c, 20.0, 0, TAU, 32, _cor, 2.0, true)
	var pts := PackedVector2Array()
	for v: Vector2 in [Vector2(0, -15), Vector2(9, 9), Vector2(0, 4), Vector2(-9, 9)]:
		pts.append(c + v.rotated(_angulo))
	_seta.draw_colored_polygon(pts, _cor)
