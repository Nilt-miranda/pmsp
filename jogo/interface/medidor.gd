extends Control
## Velocidade e, só nas viaturas, o tanque. Aparece em cima do minimapa com o jogador dentro de um veículo.

const Estilo := preload("res://interface/estilo.gd")
const Barras := preload("res://interface/barras.gd")
const MARGEM := 14.0
const INTERVALO := 0.1

var kmh := 0
## 0–100, ou -1 quando o veículo não tem tanque para cuidar.
var tanque := -1
var reserva := false
var _espera := 0.0


func _init() -> void:
	custom_minimum_size = Vector2(320, 36)
	size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


## Chamado pelo HUD a cada quadro: escondido, este nó não teria como se mostrar sozinho.
func atualizar(veiculo: Node3D, delta: float) -> void:
	_espera -= delta
	if visible == (veiculo != null) and _espera > 0.0:
		return
	_espera = INTERVALO
	visible = veiculo != null
	if veiculo == null:
		return
	var v := roundi(veiculo.velocidade_kmh())
	var t := clampi(roundi(veiculo.combustivel * 100.0), 0, 100) if veiculo.eh_viatura() else -1
	var r: bool = t >= 0 and veiculo.na_reserva()
	if v != kmh or t != tanque or r != reserva:
		kmh = v
		tanque = t
		reserva = r
		queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(Estilo.ASFALTO, 0.88))
	draw_string(Estilo.fonte(600, true), Vector2(MARGEM, 25), "%d km/h" % kmh, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Estilo.PAPEL)
	if tanque < 0:
		return
	var nome := "Reserva" if reserva else "Tanque"
	draw_string(Estilo.fonte(800 if reserva else 500), Vector2(118, 25), nome, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Estilo.PAPEL if reserva else Barras.COR_BEM)
	var r := Rect2(206, 15, size.x - MARGEM - 206, 7)
	draw_rect(r, Color(Estilo.PAPEL, 0.18))
	draw_rect(Rect2(r.position, Vector2(r.size.x * tanque / 100.0, r.size.y)), Barras.COR_RUIM if reserva else Barras.COR_BEM)
	for i in [1, 2, 3]:
		draw_rect(Rect2(r.position + Vector2(r.size.x * i / 4.0 - 1.0, -3), Vector2(2, r.size.y + 6)), Estilo.ASFALTO)
