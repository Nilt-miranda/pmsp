extends Node3D
## Clarão, cápsula, marca e poeira de tiro. Tudo criado uma vez e reaproveitado em roda.

const N_CAPSULAS := 14
const N_MARCAS := 28
const N_POEIRAS := 4

var _clarao: MeshInstance3D
var _t_clarao := 0.0
var _capsulas: Array[MeshInstance3D] = []
var _voo: Array[Dictionary] = []
var _marcas: Array[MeshInstance3D] = []
var _poeiras: Array[CPUParticles3D] = []
var _i_capsula := 0
var _i_marca := 0
var _i_poeira := 0


func _ready() -> void:
	_clarao = _peca(_malha_clarao(), 80.0)
	var luz := OmniLight3D.new()
	luz.light_color = Color("#FFC873")
	luz.light_energy = 2.2
	luz.omni_range = 6.0
	_clarao.add_child(luz)
	var latao := StandardMaterial3D.new()
	latao.albedo_color = Color("#B08B46")
	latao.metallic = 0.9
	latao.roughness = 0.35
	var tubo := CylinderMesh.new()
	tubo.top_radius = 0.0045
	tubo.bottom_radius = 0.0048
	tubo.height = 0.022
	tubo.radial_segments = 8
	tubo.rings = 1
	tubo.material = latao
	for i in N_CAPSULAS:
		_capsulas.append(_peca(tubo, 14.0))
		_voo.append({})
	var furo := _malha_furo()
	for i in N_MARCAS:
		_marcas.append(_peca(furo, 35.0))
	var po := StandardMaterial3D.new()
	po.albedo_color = Color(0.62, 0.59, 0.54, 0.55)
	po.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	po.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var grao := SphereMesh.new()
	grao.radius = 0.025
	grao.height = 0.05
	grao.radial_segments = 6
	grao.rings = 3
	grao.material = po
	for i in N_POEIRAS:
		var p := CPUParticles3D.new()
		p.mesh = grao
		p.one_shot = true
		p.emitting = false
		p.amount = 9
		p.lifetime = 0.45
		p.explosiveness = 1.0
		p.spread = 38.0
		p.initial_velocity_min = 0.6
		p.initial_velocity_max = 2.0
		p.gravity = Vector3(0, -3.0, 0)
		p.scale_amount_min = 0.4
		p.scale_amount_max = 1.2
		add_child(p)
		_poeiras.append(p)


func _peca(malha: Mesh, alcance: float) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = malha
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.visibility_range_end = alcance
	m.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	m.hide()
	add_child(m)
	return m


## Labareda: três folhas cruzadas abrindo para a frente (-Z).
func _malha_clarao() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 3:
		var lado := Vector3.UP.rotated(Vector3.FORWARD, PI * k / 3.0)
		for par: Array in [[0.055, 0.17, Color(1, 0.72, 0.3, 0.75)], [0.026, 0.1, Color(1, 0.96, 0.8, 1)]]:
			for s: float in [-1.0, 1.0]:
				st.set_color(par[2])
				st.add_vertex(Vector3.ZERO)
				st.set_color(Color(par[2], 0.0))
				st.add_vertex(Vector3(0, 0, -par[1] * 0.35) + lado * par[0] * s)
				st.set_color(Color(par[2], 0.0))
				st.add_vertex(Vector3(0, 0, -par[1]))
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.vertex_color_use_as_albedo = true
	st.set_material(mat)
	return st.commit()


## Furo com borda lascada, no plano XY olhando para +Z.
func _malha_furo() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 11
	var sorte := RandomNumberGenerator.new()
	sorte.seed = 7
	var raios: Array[float] = []
	for i in n:
		raios.append(sorte.randf_range(0.022, 0.04))
	for camada: Array in [[1.0, Color("#77726A"), 0.0], [0.42, Color("#141414"), 0.0008]]:
		for i in n:
			for v: Array in [[0.0, i], [raios[(i + 1) % n], i + 1], [raios[i], i]]:
				var a: float = TAU * v[1] / n
				st.set_color(camada[1])
				st.set_normal(Vector3.BACK)
				st.add_vertex(Vector3(cos(a), sin(a), 0) * v[0] * camada[0] + Vector3(0, 0, camada[2]))
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = 1.0
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	st.set_material(mat)
	return st.commit()


func clarao(onde: Transform3D) -> void:
	_clarao.global_transform = onde.orthonormalized().rotated_local(Vector3.FORWARD, randf() * TAU)
	_clarao.scale = Vector3.ONE * randf_range(0.8, 1.25)
	_clarao.show()
	_t_clarao = 0.045


func capsula(onde: Transform3D, embalo: Vector3) -> void:
	var c := _capsulas[_i_capsula]
	c.global_transform = onde.orthonormalized().rotated_local(Vector3.RIGHT, PI / 2.0)
	c.show()
	var b := onde.basis.orthonormalized()
	_voo[_i_capsula] = {"v": embalo + b.x * randf_range(1.6, 2.4) + Vector3.UP * randf_range(1.2, 2.0) + b.z * 0.4,
		"giro": randf_range(12, 26), "eixo": Vector3(randf(), randf(), 0.2).normalized(), "chao": _chao(onde.origin), "t": 0.0}
	_i_capsula = (_i_capsula + 1) % N_CAPSULAS


func _chao(de: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(de, de + Vector3.DOWN * 4.0, 1)
	var r := get_world_3d().direct_space_state.intersect_ray(q)
	return r.position.y + 0.005 if r else de.y - 4.0


func impacto(ponto: Vector3, normal: Vector3, marca: bool) -> void:
	var p := _poeiras[_i_poeira]
	_i_poeira = (_i_poeira + 1) % N_POEIRAS
	p.global_position = ponto
	p.direction = normal
	p.reset_physics_interpolation()
	p.restart()
	if not marca:
		return
	var m := _marcas[_i_marca]
	_i_marca = (_i_marca + 1) % N_MARCAS
	var cima := Vector3.UP if absf(normal.y) < 0.95 else Vector3.RIGHT
	m.global_transform = Transform3D(Basis.looking_at(-normal, cima), ponto + normal * 0.004).rotated_local(Vector3.BACK, randf() * TAU)
	m.show()


## Interior e rua dividem o mundo; marcas de um não podem ficar flutuando no outro depois da troca.
func limpar() -> void:
	for m in _marcas + _capsulas:
		m.hide()
	for i in N_CAPSULAS:
		_voo[i] = {}


func _process(delta: float) -> void:
	if _t_clarao > 0.0:
		_t_clarao -= delta
		if _t_clarao <= 0.0:
			_clarao.hide()
	for i in N_CAPSULAS:
		var v := _voo[i]
		if v.is_empty():
			continue
		var c := _capsulas[i]
		v.t += delta
		v.v.y -= 9.8 * delta
		c.global_position += v.v * delta
		c.rotate_object_local(v.eixo, v.giro * delta)
		if c.global_position.y <= v.chao:
			c.global_position.y = v.chao
			if v.v.y < -0.9:
				if v.t < 1.2:
					Audio.tocar("capsula", c.global_position, -14.0)
				v.v = Vector3(v.v.x * 0.5, -v.v.y * 0.32, v.v.z * 0.5)
			else:
				_voo[i] = {}
