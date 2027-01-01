extends Node3D
## Postes de verdade perto da câmera (no máximo 12 luzes, sem sombra) e lentes dos semáforos.

const MAXIMO := 12
const PERTO := 34.0
const LONGE := 50.0
const CORES := {"vermelho": Color(3.2, 0.16, 0.08), "amarelo": Color(3.0, 1.5, 0.1), "verde": Color(0.12, 2.6, 0.9)}

var ceu: Node3D
var _lampadas: Array[Dictionary] = []
var _lentes: Array[Dictionary] = []
var _luzes: Array[OmniLight3D] = []
var _mm: MultiMesh
var _estado := {}
var _espera := 0.0


func preparar(lampadas: Array[Dictionary], lentes: Array[Dictionary], dono_do_ceu: Node3D) -> void:
	_lampadas = lampadas
	_lentes = lentes
	ceu = dono_do_ceu
	for i in MAXIMO:
		var l := OmniLight3D.new()
		l.visible = false
		l.omni_attenuation = 1.15
		l.light_specular = 0.25
		add_child(l)
		_luzes.append(l)
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.use_custom_data = true
	var disco := QuadMesh.new()
	disco.size = Vector2(0.2, 0.2)
	_mm.mesh = disco
	_mm.instance_count = lentes.size()
	for i in lentes.size():
		_mm.set_instance_transform(i, lentes[i].t)
		_mm.set_instance_custom_data(i, Color.BLACK)
	var no := MultiMeshInstance3D.new()
	no.name = "Lentes"
	no.multimesh = _mm
	var m := ShaderMaterial.new()
	m.shader = preload("res://mundo/shaders/lente.gdshader")
	no.material_override = m
	no.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(no)
	_semaforos()


func _process(delta: float) -> void:
	_espera -= delta
	if _espera <= 0.0:
		_espera = 0.2
		_semaforos()
	_postes()


func _semaforos() -> void:
	var novo := {}
	for i in _lentes.size():
		var l := _lentes[i]
		var chave := "%d_%d_%s" % [l.cruz.x, l.cruz.y, l.ns]
		if not novo.has(chave):
			novo[chave] = Mundo.sinal(l.cruz, l.ns)
		if _estado.get(chave, "") != novo[chave]:
			_mm.set_instance_custom_data(i, CORES[l.cor] if l.cor == novo[chave] else Color.BLACK)
	_estado = novo


func _postes() -> void:
	var noite: float = ceu.noite
	var cam := get_viewport().get_camera_3d()
	if noite < 0.05 or cam == null:
		for l in _luzes:
			l.visible = false
		return
	var p := cam.global_position
	var perto: Array[Array] = []
	for l in _lampadas:
		var d: float = p.distance_to(l.pos)
		if d < LONGE:
			perto.append([d, l])
	perto.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for i in MAXIMO:
		var luz := _luzes[i]
		luz.visible = i < perto.size()
		if not luz.visible:
			continue
		var l: Dictionary = perto[i][1]
		luz.position = l.pos
		luz.light_color = l.cor
		luz.omni_range = l.alcance
		luz.light_energy = 15.0 * float(l.get("forca", 1.0)) * noite * smoothstep(LONGE, PERTO, perto[i][0])
