extends StyleBox
## Caixa desenhada do jogo: folha com picote, etiqueta de almoxarifado (canto cortado e furo), placa e visor.

@export var cor := Color.WHITE
@export var cor_borda := Color.TRANSPARENT
@export var borda := 0.0
## Recuo da linha de borda para dentro (moldura de placa de rua).
@export var recuo := 0.0
## Corte dos cantos em pixels.
@export var chanfro := 0.0
## Topo destacado do talão.
@export var picote := false
## Furo de barbante no lado esquerdo.
@export var furo := false
@export var sombra := 0.0
@export var fibra: Texture2D
## Traço só embaixo (linha de formulário).
@export var sublinhado := 0.0
## Marca vertical grossa à esquerda.
@export var tarja := 0.0
@export var cor_tarja := Color.TRANSPARENT


func margens(h: float, v: float) -> void:
	content_margin_left = h
	content_margin_right = h
	content_margin_top = v
	content_margin_bottom = v


func _draw(ci: RID, r: Rect2) -> void:
	if r.size.x < 2.0 or r.size.y < 2.0:
		return
	if sombra > 0.0:
		_poligono(ci, Rect2(r.position + Vector2(sombra, sombra), r.size), Color(0, 0, 0, 0.33))
	if cor.a > 0.0:
		_poligono(ci, r, cor)
	if fibra:
		RenderingServer.canvas_item_add_texture_rect(ci, r.grow(-chanfro), fibra.get_rid(), true, Color(1, 1, 1, 0.5))
	if picote:
		var x := r.position.x + 3.0
		while x < r.end.x - 9.0:
			RenderingServer.canvas_item_add_rect(ci, Rect2(x, r.position.y - 5.0, 9.0, 5.5), cor)
			x += 14.0
	if borda > 0.0:
		var p := _pontos(r.grow(-borda / 2.0 - recuo), maxf(0.0, chanfro - recuo * 0.6))
		p.append(p[0])
		RenderingServer.canvas_item_add_polyline(ci, p, PackedColorArray([cor_borda]), borda, chanfro > 0.0)
	if sublinhado > 0.0:
		RenderingServer.canvas_item_add_rect(ci, Rect2(r.position.x, r.end.y - sublinhado, r.size.x, sublinhado), cor_borda)
	if tarja > 0.0:
		RenderingServer.canvas_item_add_rect(ci, Rect2(r.position, Vector2(tarja, r.size.y)), cor_tarja)
	if furo:
		var c := Vector2(r.position.x + 17.0, r.get_center().y)
		RenderingServer.canvas_item_add_circle(ci, c, 7.5, Color(cor_borda, 0.55), true)
		RenderingServer.canvas_item_add_circle(ci, c, 5.0, Color(0.08, 0.09, 0.1), true)


func _pontos(r: Rect2, c: float) -> PackedVector2Array:
	var a := r.position
	var b := r.end
	if c <= 0.0:
		return PackedVector2Array([a, Vector2(b.x, a.y), b, Vector2(a.x, b.y)])
	return PackedVector2Array([Vector2(a.x + c, a.y), Vector2(b.x - c, a.y), Vector2(b.x, a.y + c), Vector2(b.x, b.y - c),
		Vector2(b.x - c, b.y), Vector2(a.x + c, b.y), Vector2(a.x, b.y - c), Vector2(a.x, a.y + c)])


func _poligono(ci: RID, r: Rect2, c: Color) -> void:
	if chanfro <= 0.0:
		RenderingServer.canvas_item_add_rect(ci, r, c)
	else:
		RenderingServer.canvas_item_add_polygon(ci, _pontos(r, chanfro), PackedColorArray([c]))
