extends RefCounted
## Junta triângulos (cor por vértice, tipo de piso em UV.x) numa malha só e na sua colisão.

var pontos := PackedVector3Array()
var normais := PackedVector3Array()
var cores := PackedColorArray()
var uvs := PackedVector2Array()


## Triângulo voltado para o lado de `fora` (a ordem dos pontos não importa).
func tri(a: Vector3, b: Vector3, c: Vector3, fora: Vector3, cor: Color, tipo: float) -> void:
	var n := (b - a).cross(c - a)
	if n.length_squared() < 1e-9:
		return
	n = n.normalized()
	if n.dot(fora) < 0.0:
		n = -n
		pontos.append_array([a, b, c])
	else:
		pontos.append_array([a, c, b])
	for i in 3:
		normais.append(n)
		cores.append(cor.srgb_to_linear())
		uvs.append(Vector2(tipo, 0))


func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, fora: Vector3, cor: Color, tipo: float) -> void:
	tri(a, b, c, fora, cor, tipo)
	tri(a, c, d, fora, cor, tipo)


func poligono(p: PackedVector2Array, y: float, cor: Color, tipo: float) -> void:
	var t := Geometry2D.triangulate_polygon(p)
	for i in range(0, t.size(), 3):
		var v: Array[Vector3] = []
		for k in 3:
			v.append(Vector3(p[t[i + k]].x, y, p[t[i + k]].y))
		tri(v[0], v[1], v[2], Vector3.UP, cor, tipo)


func retangulo(r: Rect2, y: float, cor: Color, tipo: float) -> void:
	quad(Vector3(r.position.x, y, r.position.y), Vector3(r.end.x, y, r.position.y), Vector3(r.end.x, y, r.end.y),
		Vector3(r.position.x, y, r.end.y), Vector3.UP, cor, tipo)


func malha(material: Material) -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = pontos
	a[Mesh.ARRAY_NORMAL] = normais
	a[Mesh.ARRAY_COLOR] = cores
	a[Mesh.ARRAY_TEX_UV] = uvs
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	m.surface_set_material(0, material)
	return m
