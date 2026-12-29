extends RefCounted
## Peças do kit (modelos/kit.glb + modelos/kit.json) repetidas com MultiMesh por setor.
## Cada peça tem frente em +Z e origem no chão, no meio da frente.

const SETOR := 120.0

var medidas: Dictionary
var _malhas := {}
var _lotes := {} ## "peca|sx|sz" -> Array de [Transform3D, Color]
var _caixas := {} ## "sx|sz" -> Array de [Transform3D, Vector3 tamanho, bool oclui]


func _init() -> void:
	medidas = Dados.ler("res://mundo/modelos/kit.json")
	for arq: String in ["res://mundo/modelos/kit.glb", "res://mundo/modelos/lugares.glb"]:
		if ResourceLoader.exists(arq):
			var cena: Node = load(arq).instantiate()
			for n in cena.find_children("*", "MeshInstance3D", true, false):
				_malhas[String(n.name)] = n.mesh
			cena.free()


func largura(peca: String) -> float:
	return medidas[peca].l


func altura(peca: String) -> float:
	return medidas[peca].h


## Coloca uma peça. `frente` é a direção para onde ela olha.
func por(peca: String, pos: Vector3, frente: Vector3, cor := Color.WHITE, semente := -1.0, escala := Vector3.ONE) -> void:
	if not medidas.has(peca):
		push_error("Kit: peça inexistente: " + peca)
		return
	var base := Basis(Vector3.UP, atan2(frente.x, frente.z))
	var t := Transform3D(base * Basis.from_scale(escala), pos)
	cor = cor.srgb_to_linear()
	cor.a = semente if semente >= 0.0 else fposmod(pos.x * 0.7131 + pos.z * 0.3917, 1.0)
	var passo: float = SETOR if medidas[peca].h > 2.6 else SETOR / 2.0
	var meio := pos - frente * float(medidas[peca].p) * 0.5
	var s := Vector2i((Vector2(meio.x, meio.z) / passo).floor())
	var chave := "%s|%d|%d" % [peca, s.x, s.y]
	if not _lotes.has(chave):
		_lotes[chave] = []
	_lotes[chave].append([t, cor])
	var setor := "%d|%d" % [floori(meio.x / SETOR), floori(meio.z / SETOR)]
	for c: Array in medidas[peca].get("colisores", []):
		if not _caixas.has(setor):
			_caixas[setor] = []
		_caixas[setor].append([Transform3D(base, t * Vector3(c[0], c[1], c[2])), Vector3(c[3], c[4], c[5]) * escala, medidas[peca].h > 2.6 and c[4] > 2.4 and c[3] > 3.0 and c[5] > 3.0])


func montar(raiz: Node3D, material: Material) -> void:
	for chave: String in _lotes:
		var peca := chave.get_slice("|", 0)
		var lista: Array = _lotes[chave]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = _malhas.get(peca, null)
		if mm.mesh == null:
			var m: Dictionary = medidas[peca]
			var b := BoxMesh.new()
			b.size = Vector3(m.l, m.h, m.p)
			var am := ArrayMesh.new()
			var a := b.get_mesh_arrays()
			var uv := PackedVector2Array()
			for i in a[Mesh.ARRAY_VERTEX].size():
				a[Mesh.ARRAY_VERTEX][i] += Vector3(0, m.h / 2.0, -m.p / 2.0)
				uv.append(Vector2(1, 0))
			a[Mesh.ARRAY_TEX_UV] = uv
			am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
			mm.mesh = am
		mm.instance_count = lista.size()
		for i in lista.size():
			mm.set_instance_transform(i, lista[i][0])
			mm.set_instance_custom_data(i, lista[i][1])
		var no := MultiMeshInstance3D.new()
		no.name = chave.replace("|", "_")
		no.multimesh = mm
		no.material_override = material
		var alcance: float = medidas[peca].get("alcance", 0.0)
		if alcance > 0.0:
			no.visibility_range_end = alcance + 42.0
			no.visibility_range_end_margin = 10.0
			if alcance < 70.0:
				no.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		raiz.add_child(no)
	for setor: String in _caixas:
		var corpo := StaticBody3D.new()
		corpo.name = "Colisao" + setor.replace("|", "_")
		var verts := PackedVector3Array()
		var idx := PackedInt32Array()
		for c: Array in _caixas[setor]:
			var f := CollisionShape3D.new()
			f.shape = BoxShape3D.new()
			f.shape.size = c[1]
			f.transform = c[0]
			corpo.add_child(f)
			if c[2]:
				var base := verts.size()
				# Um pouco menor que a parede, para nunca esconder quem está encostado.
				var e: Vector3 = (c[1] as Vector3) * 0.5 - Vector3(0.15, 0.1, 0.15)
				for v in 8:
					verts.append(c[0] * Vector3(e.x if v & 1 else -e.x, e.y if v & 2 else -e.y, e.z if v & 4 else -e.z))
				for t: int in [0, 1, 3, 0, 3, 2, 4, 6, 7, 4, 7, 5, 0, 4, 5, 0, 5, 1, 2, 3, 7, 2, 7, 6, 0, 2, 6, 0, 6, 4, 1, 5, 7, 1, 7, 3]:
					idx.append(base + t)
		raiz.add_child(corpo)
		if not verts.is_empty():
			var oc := OccluderInstance3D.new()
			var forma := ArrayOccluder3D.new()
			forma.set_arrays(verts, idx)
			oc.occluder = forma
			oc.name = "Oclusor" + setor.replace("|", "_")
			raiz.add_child(oc)
