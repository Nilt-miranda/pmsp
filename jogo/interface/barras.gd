extends Control
## Alimentação, energia, estresse e saúde, sempre à vista. Discretas quando está tudo bem;
## quando a Vida acusa alguma coisa, o nome vira o aviso dela ("Com fome") e a barra acende (vermelha se for grave).

const Estilo := preload("res://interface/estilo.gd")
const NOMES := {"fome": "Alimentação", "energia": "Energia", "estresse": "Estresse", "saude": "Saúde"}
const SAUDE_BAIXA := 40.0 ## a Vida não manda aviso de saúde; é o mesmo limite da ficha.
const MARGEM := 14.0
const VAO := 16.0
const LINHA := 38.0

## id -> {"valor": 0–100 inteiro, "texto", "nivel": 0 bem, 1 aviso, 2 grave}
var estado := {}


func _init() -> void:
	custom_minimum_size = Vector2(320, 90)
	size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(_delta: float) -> void:
	var vida := Interface.sistema("Vida")
	if vida == null or not is_visible_in_tree():
		return
	var novo := {}
	for id: String in NOMES:
		novo[id] = {"valor": roundi(vida.get(id)), "texto": NOMES[id], "nivel": 0}
	if vida.saude < SAUDE_BAIXA:
		novo.saude.nivel = 2
	for a: Dictionary in vida.alertas():
		if novo.has(a.id):
			novo[a.id].texto = a.texto
			novo[a.id].nivel = 2 if a.get("grave", false) else 1
	if novo != estado:
		estado = novo
		queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(Estilo.ASFALTO, 0.88))
	var larg := (size.x - MARGEM * 2.0 - VAO) / 2.0
	var i := 0
	for id: String in estado:
		var e: Dictionary = estado[id]
		var p := Vector2(MARGEM + (i % 2) * (larg + VAO), 8.0 + floorf(i / 2.0) * LINHA)
		var cor := Estilo.PAPEL if e.nivel > 0 else Color("#B9B4A6")
		draw_string(Estilo.fonte(800 if e.nivel > 0 else 500), p + Vector2(0, 17), e.texto, HORIZONTAL_ALIGNMENT_LEFT, larg, 20, cor)
		draw_rect(Rect2(p + Vector2(0, 24), Vector2(larg, 7)), Color(Estilo.PAPEL, 0.18))
		draw_rect(Rect2(p + Vector2(0, 24), Vector2(larg * e.valor / 100.0, 7)), Color("#D8434D") if e.nivel == 2 else cor)
		i += 1
