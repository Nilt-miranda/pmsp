extends RefCounted
## Asfalto, guias, calçadas e piso dos quarteirões, com colisão.

const Construtor := preload("res://mundo/construtor.gd")
const Planta := preload("res://mundo/planta.gd")

enum Piso { CIMENTO, MOSAICO, PEDRA, GRAMA, TERRA, LISO, GUIA }

const GUIA_COR := Color("#a8a59c")
const CALCADA := {
	"vila_aurora": [Piso.CIMENTO, Color("#8e8a82")], "centro": [Piso.MOSAICO, Color("#a19d95")],
	"jardim_palmeiras": [Piso.PEDRA, Color("#96928a")], "vila_operaria": [Piso.CIMENTO, Color("#86807a")]}
const MIOLO := {
	"vila_aurora": [Piso.LISO, Color("#8d877c")], "centro": [Piso.LISO, Color("#8a8984")],
	"jardim_palmeiras": [Piso.GRAMA, Color("#5f7040")], "vila_operaria": [Piso.TERRA, Color("#7d6650")]}


static func montar(raiz: Node3D, mat_rua: Material, mat_piso: Material, rebaixos: Dictionary) -> void:
	var rua := MeshInstance3D.new()
	var p := PlaneMesh.new()
	p.size = Vector2(500, 500)
	rua.mesh = p
	rua.material_override = mat_rua
	rua.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rua.name = "Asfalto"
	raiz.add_child(rua)
	var corpo := StaticBody3D.new()
	corpo.name = "ColisaoChao"
	raiz.add_child(corpo)
	var c := CollisionShape3D.new()
	c.shape = BoxShape3D.new()
	c.shape.size = Vector3(700, 2, 700)
	c.position.y = -1.0
	corpo.add_child(c)
	for q in Planta.quarteiroes():
		var r: Array[Dictionary] = Planta.rebaixos_fixos(q)
		r.append_array(rebaixos.get(q.id, []))
		_placa(raiz, corpo, mat_piso, q.rua, r, CALCADA[q.bairro], MIOLO[q.bairro], -1.0, q)
	var fora: Array[Dictionary] = []
	for idx in 5:
		for s: float in [-1.0, 1.0]:
			for eixo in 2:
				var ruas: Array = Planta.ns() if eixo == 0 else Planta.lo()
				var t: float = (ruas[idx].x if eixo == 0 else ruas[idx].z) + s * (ruas[idx].largura / 2.0 + Planta.FAIXA)
				if absf(t) < 240.0:
					for lado: String in (["N", "S"] if eixo == 0 else ["L", "O"]):
						fora.append({"lado": lado, "t": t, "largura": 1.4, "fundo": false})
	_placa(raiz, corpo, mat_piso, Rect2(-245, -245, 490, 490), fora, CALCADA.vila_aurora, [Piso.TERRA, Color("#6b6a45")], 1.0, {})


## Pontos do contorno arredondado: {p, n (normal para fora), h (altura na guia), f (altura no fundo da calçada)}.
static func _contorno(r: Rect2, rebaixos: Array[Dictionary]) -> Array[Dictionary]:
	var s: Array[Dictionary] = []
	var raio := Planta.RAIO_ESQUINA
	var lados := [
		["N", Vector2(r.position.x, r.position.y), Vector2(1, 0), r.size.x, Vector2(0, -1)],
		["L", Vector2(r.end.x, r.position.y), Vector2(0, 1), r.size.y, Vector2(1, 0)],
		["S", Vector2(r.end.x, r.end.y), Vector2(-1, 0), r.size.x, Vector2(0, 1)],
		["O", Vector2(r.position.x, r.end.y), Vector2(0, -1), r.size.y, Vector2(-1, 0)]]
	for l in lados:
		var origem: Vector2 = l[1]
		var dir: Vector2 = l[2]
		var meus: Array = rebaixos.filter(func(b: Dictionary) -> bool: return b.lado == l[0])
		var cortes := PackedFloat32Array([raio, l[3] - raio])
		for b in meus:
			var t := (Vector2(b.t, b.t) - origem).dot(dir.abs()) * (dir.x + dir.y)
			b._c = t
			for k: float in [-b.largura / 2.0 - 0.4, -b.largura / 2.0, b.largura / 2.0, b.largura / 2.0 + 0.4]:
				cortes.append(clampf(t + k, raio, l[3] - raio))
		cortes.sort()
		var ant := -1.0
		for t in cortes:
			if t - ant < 0.01:
				continue
			ant = t
			var h := Planta.ALTURA
			var f := Planta.ALTURA
			for b in meus:
				var fora := clampf((absf(t - b._c) - b.largura / 2.0) / 0.4, 0.0, 1.0)
				h = minf(h, lerpf(0.02, Planta.ALTURA, fora))
				if b.fundo:
					f = minf(f, lerpf(0.0, Planta.ALTURA, fora))
			s.append({"p": origem + dir * t, "n": l[4], "h": h, "f": f})
		var centro: Vector2 = origem + dir * (l[3] - raio) - l[4] * raio
		for k in range(1, 6):
			var n: Vector2 = (l[4] as Vector2).rotated(k * PI / 12.0)
			s.append({"p": centro + n * raio, "n": n, "h": Planta.ALTURA, "f": Planta.ALTURA})
	return s


static func _v(c: Dictionary, sentido: float, d: float, y: float) -> Vector3:
	var p: Vector2 = c.p + c.n * d * sentido
	return Vector3(p.x, y, p.y)


## sentido: -1 = quarteirão (calçada para dentro do contorno), +1 = borda externa do mapa.
static func _placa(raiz: Node3D, corpo: StaticBody3D, mat: Material, r: Rect2, rebaixos: Array[Dictionary], calcada: Array,
		miolo: Array, sentido: float, q: Dictionary) -> void:
	var k := Construtor.new()
	var col := Construtor.new()
	var pts := _contorno(r, rebaixos)
	for i in pts.size():
		var a := pts[i]
		var b := pts[(i + 1) % pts.size()]
		var up := Vector3.UP
		var face := Vector3(a.n.x, 0, a.n.y) * -sentido
		k.quad(_v(a, sentido, 0, -0.05), _v(b, sentido, 0, -0.05), _v(b, sentido, 0, b.h - 0.02), _v(a, sentido, 0, a.h - 0.02), face, GUIA_COR, Piso.GUIA)
		k.quad(_v(a, sentido, 0, a.h - 0.02), _v(b, sentido, 0, b.h - 0.02), _v(b, sentido, 0.03, b.h), _v(a, sentido, 0.03, a.h), up + face, GUIA_COR, Piso.GUIA)
		k.quad(_v(a, sentido, 0.03, a.h), _v(b, sentido, 0.03, b.h), _v(b, sentido, 0.16, b.h), _v(a, sentido, 0.16, a.h), up, GUIA_COR, Piso.GUIA)
		var ma := minf(a.f, Planta.ALTURA)
		var mb := minf(b.f, Planta.ALTURA)
		for alvo: Construtor in [k, col]:
			alvo.quad(_v(a, sentido, 0.16, a.h), _v(b, sentido, 0.16, b.h), _v(b, sentido, 1.2, mb), _v(a, sentido, 1.2, ma), up, calcada[1], calcada[0])
			alvo.quad(_v(a, sentido, 1.2, ma), _v(b, sentido, 1.2, mb), _v(b, sentido, 3.0, mb), _v(a, sentido, 3.0, ma), up, calcada[1], calcada[0])
			if sentido > 0:
				alvo.quad(_v(a, sentido, 3.0, 0.15), _v(b, sentido, 3.0, 0.15), _v(b, sentido, 90.0, 0.15), _v(a, sentido, 90.0, 0.15), up, miolo[1], miolo[0])
		# Colisão da guia em rampa curta: sobe a pé e de carro sem trancar.
		col.quad(_v(a, sentido, -0.24, -0.01), _v(b, sentido, -0.24, -0.01), _v(b, sentido, 0.03, b.h), _v(a, sentido, 0.03, a.h), up, GUIA_COR, 0)
		col.quad(_v(a, sentido, 0.03, a.h), _v(b, sentido, 0.03, b.h), _v(b, sentido, 0.16, b.h), _v(a, sentido, 0.16, a.h), up, GUIA_COR, 0)
	if sentido < 0 and not q.comunidade:
		var borda := PackedVector2Array()
		for c in pts:
			var v := _v(c, sentido, 3.0, 0)
			borda.append(Vector2(v.x, v.z))
		var partes: Array[PackedVector2Array] = [borda]
		if q.id == "21":
			var pt := Planta.patio()
			partes = Geometry2D.clip_polygons(borda, PackedVector2Array([pt.position, Vector2(pt.end.x, pt.position.y), pt.end + Vector2(0, 1), Vector2(pt.position.x, pt.end.y + 1)]))
			for alvo: Construtor in [k, col]:
				alvo.retangulo(pt, 0.004, Color("#77756f"), Piso.LISO)
			for e in [[pt.position, Vector2(pt.end.x, pt.position.y), Vector3.BACK], [Vector2(pt.end.x, pt.position.y), pt.end, Vector3.LEFT],
					[pt.position, Vector2(pt.position.x, pt.end.y), Vector3.RIGHT], [Vector2(pt.position.x, pt.end.y), Vector2(87.6, pt.end.y), Vector3.FORWARD],
					[Vector2(96.4, pt.end.y), pt.end, Vector3.FORWARD]]:
				k.quad(Vector3(e[0].x, 0, e[0].y), Vector3(e[1].x, 0, e[1].y), Vector3(e[1].x, 0.15, e[1].y), Vector3(e[0].x, 0.15, e[0].y), e[2], GUIA_COR, Piso.GUIA)
		for parte in partes:
			k.poligono(parte, Planta.ALTURA, miolo[1], miolo[0])
			col.poligono(parte, Planta.ALTURA, miolo[1], miolo[0])
	var m := MeshInstance3D.new()
	m.mesh = k.malha(mat)
	m.name = "Piso" + q.get("id", "Borda")
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	raiz.add_child(m)
	var f := CollisionShape3D.new()
	f.shape = ConcavePolygonShape3D.new()
	f.shape.set_faces(col.pontos)
	corpo.add_child(f)
