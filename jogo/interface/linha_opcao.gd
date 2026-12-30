extends BaseButton
## Linha de formulário com quadradinho numerado para marcar. Quebra texto longo e mostra dica ou motivo do bloqueio.

const Estilo := preload("res://interface/estilo.gd")
const MARGEM := 58.0

var texto := ""
var dica := ""
var bloqueio := ""
var numero := 0
var largura := 560.0
var _marcada := false


func _init(n: int, t: String, d: String = "", b: String = "", larg: float = 560.0) -> void:
	numero = n
	texto = t
	dica = d
	bloqueio = b
	largura = larg
	disabled = b != ""
	focus_mode = Control.FOCUS_NONE if disabled else Control.FOCUS_ALL
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pressed.connect(func(): _marcada = true; queue_redraw())


func _medir(t: String, f: Font, tam: int) -> float:
	return f.get_multiline_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, largura - MARGEM - 10.0, tam).y


func _get_minimum_size() -> Vector2:
	var h := _medir(texto, Estilo.fonte(700), Estilo.T_TEXTO)
	var nota := bloqueio if disabled else dica
	if nota != "":
		h += _medir(nota, Estilo.fonte(500), Estilo.T_NOTA)
	return Vector2(largura, maxf(h + 16.0, 46.0))


func _draw() -> void:
	var foco := not disabled and (has_focus() or is_hovered() or _marcada)
	if foco:
		draw_rect(Rect2(Vector2.ZERO, size), Estilo.AMARELO)
	draw_rect(Rect2(0, size.y - 1.5, size.x, 1.5), Estilo.TINTA if foco else Estilo.LINHA)
	var tinta := Color(Estilo.TINTA, 0.5) if disabled else Estilo.TINTA
	var q := Rect2(12, 9, 28, 28)
	draw_rect(q, tinta, false, 2.0)
	if disabled:
		draw_line(q.position + Vector2(0, 14), q.position + Vector2(28, 14), tinta, 2.0)
	else:
		var f := Estilo.fonte(700, true)
		var s := str(numero % 10)
		var l := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, Estilo.T_NOTA).x
		draw_string(f, Vector2(q.get_center().x - l / 2.0, q.end.y - 7.0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, Estilo.T_NOTA, tinta)
	if _marcada:
		draw_line(q.position - Vector2(3, 2), q.end + Vector2(4, 1), Estilo.VERMELHO, 4.0, true)
		draw_line(Vector2(q.end.x + 2, q.position.y - 4), Vector2(q.position.x - 2, q.end.y + 3), Estilo.VERMELHO, 4.0, true)
	var f700 := Estilo.fonte(700)
	var larg := largura - MARGEM - 10.0
	draw_multiline_string(f700, Vector2(MARGEM, 8.0 + f700.get_ascent(Estilo.T_TEXTO)), texto, HORIZONTAL_ALIGNMENT_LEFT, larg, Estilo.T_TEXTO, -1, tinta)
	var nota := bloqueio if disabled else dica
	if nota != "":
		var f500 := Estilo.fonte(500)
		var y := 8.0 + _medir(texto, f700, Estilo.T_TEXTO) + f500.get_ascent(Estilo.T_NOTA)
		draw_multiline_string(f500, Vector2(MARGEM, y), nota, HORIZONTAL_ALIGNMENT_LEFT, larg, Estilo.T_NOTA, -1,
			Estilo.VERMELHO if disabled else (Estilo.TINTA if foco else Estilo.TINTA_FRACA))
