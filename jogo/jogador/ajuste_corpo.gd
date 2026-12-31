extends SkeletonModifier3D
## Ajustes por cima da animação: tronco e mãos seguem a mira, mãos no volante, pés nos pedais, cabeça olha para a câmera.
## Tudo no espaço do esqueleto: frente = +Z, esquerda do policial = +X.

const OLHO_CLIPE := Vector3(0, 1.685, 0.09) ## onde ficam os olhos nas poses de mira do Blender

## Mira: quanto (0–1), clipe de referência, e olhos com o eixo da visão (-Z = para onde olha).
var peso_mira := 0.0
var clipe_mira := "Mirar"
var olhos := Transform3D.IDENTITY
## true: os olhos são a câmera (1ª pessoa). false: acompanham a cabeça do corpo e só a direção vale.
var olhos_da_camera := false
## Olhar com a cabeça: ângulos em relação ao corpo.
var peso_cabeca := 0.0
var cabeca_giro := 0.0
var cabeca_incl := 0.0
## Metas globais de mãos e pés no veículo (Node3D) ou vazio.
var maos: Array[Node3D] = []
var pes: Array[Node3D] = []

var _o := {} ## osso -> índice
var _refs := {} ## clipe -> [mão direita, mão esquerda] em relação aos olhos


func _validar() -> bool:
	var e := get_skeleton()
	if e == null:
		return false
	if _o.is_empty():
		for i in e.get_bone_count():
			_o[e.get_bone_name(i)] = i
	return true


func _process_modification_with_delta(_delta: float) -> void:
	if not _validar():
		return
	var e := get_skeleton()
	if peso_mira > 0.001:
		_mirar(e)
	elif peso_cabeca > 0.001:
		_olhar(e)
	if maos.size() == 2 and is_instance_valid(maos[0]) and is_instance_valid(maos[1]):
		_segurar(e, "Left", maos[0])
		_segurar(e, "Right", maos[1])
	if pes.size() == 2 and is_instance_valid(pes[0]) and is_instance_valid(pes[1]):
		_pisar(e, "Left", pes[0])
		_pisar(e, "Right", pes[1])


func _girar(e: Skeleton3D, osso: String, q: Quaternion) -> void:
	var g := e.get_bone_global_pose(_o[osso])
	g.basis = Basis(q) * g.basis
	e.set_bone_global_pose(_o[osso], g)


func _mirar(e: Skeleton3D) -> void:
	# O tronco ignora o balanço do quadril e se inclina com a mira.
	var ih: int = _o.Hips
	var gh := (e.get_bone_global_pose(ih).basis * e.get_bone_global_rest(ih).basis.inverse()).get_rotation_quaternion()
	_girar(e, "Spine", Quaternion.IDENTITY.slerp(gh.inverse(), peso_mira * 0.85))
	var frente := -olhos.basis.z
	var incl := asin(clampf(frente.y, -1.0, 1.0))
	for osso: String in ["Spine", "Chest"]:
		_girar(e, osso, Quaternion(Vector3.RIGHT, -incl * 0.36 * peso_mira))
	_girar(e, "Head", Quaternion(Vector3.RIGHT, -incl * 0.25 * peso_mira))
	if not _refs.has(clipe_mira):
		var ref := Transform3D(Basis(Vector3.UP, PI), OLHO_CLIPE).affine_inverse() # olhos do clipe: -Z local = +Z do esqueleto
		var anim := preload("res://jogador/animacoes.gd")
		_refs[clipe_mira] = [OLHO_CLIPE - (anim.pose_no_clipe(e, clipe_mira, "Head") as Transform3D).origin, ref * anim.pose_no_clipe(e, clipe_mira, "RightHand"), ref * anim.pose_no_clipe(e, clipe_mira, "LeftHand")]
	var o := olhos
	if not olhos_da_camera:
		o.origin = e.get_bone_global_pose(_o.Head).origin + o.basis * (Basis(Vector3.UP, PI) * (_refs[clipe_mira][0] as Vector3))
	_braco(e, "Right", o * (_refs[clipe_mira][1] as Transform3D), peso_mira)
	_braco(e, "Left", o * (_refs[clipe_mira][2] as Transform3D), peso_mira)


func _olhar(e: Skeleton3D) -> void:
	var g := clampf(cabeca_giro, -1.1, 1.1) * peso_cabeca
	var i := clampf(cabeca_incl, -0.6, 0.6) * peso_cabeca
	_girar(e, "Neck", Quaternion(Vector3.UP, g * 0.4))
	_girar(e, "Head", Quaternion(Vector3.UP, g * 0.6) * Quaternion(Vector3.RIGHT, -i))


func _segurar(e: Skeleton3D, lado: String, alvo: Node3D) -> void:
	var m := e.get_bone_global_pose(_o[lado + "Hand"])
	var p := e.global_transform.affine_inverse() * alvo.global_position
	m.origin = p - m.basis * (palma(e, lado))
	_braco(e, lado, m, 1.0)


func _pisar(e: Skeleton3D, lado: String, alvo: Node3D) -> void:
	var m := e.get_bone_global_pose(_o[lado + "Foot"])
	m.origin = e.global_transform.affine_inverse() * alvo.global_position + Vector3(0, 0.10, -0.08)
	_ik(e, lado + "UpperLeg", lado + "LowerLeg", lado + "Foot", m, 1.0)


## Centro da palma no espaço do osso da mão.
func palma(e: Skeleton3D, lado: String) -> Vector3:
	var ih := e.find_bone(lado + "Hand")
	var mao := e.get_bone_global_rest(ih)
	var dedos := (mao.origin - e.get_bone_global_rest(e.find_bone(lado + "LowerArm")).origin).normalized()
	var dentro := Vector3(-1.0 if lado == "Left" else 1.0, 0, 0)
	dentro = (dentro - dedos * dentro.dot(dedos)).normalized()
	return mao.basis.inverse() * (dedos * 0.085 + dentro * 0.028)


func _braco(e: Skeleton3D, lado: String, meta: Transform3D, peso: float) -> void:
	_ik(e, lado + "UpperArm", lado + "LowerArm", lado + "Hand", meta, peso)


## IK de dois ossos mantendo a direção da dobra que a animação já tem.
func _ik(e: Skeleton3D, n1: String, n2: String, n3: String, meta: Transform3D, peso: float) -> void:
	var g1 := e.get_bone_global_pose(_o[n1])
	var g2 := e.get_bone_global_pose(_o[n2])
	var g3 := e.get_bone_global_pose(_o[n3])
	var alvo := g3.interpolate_with(Transform3D(meta.basis.orthonormalized(), meta.origin), peso)
	var a := g1.origin.distance_to(g2.origin)
	var b := g2.origin.distance_to(g3.origin)
	var d := alvo.origin - g1.origin
	var l := clampf(d.length(), absf(a - b) + 0.01, (a + b) * 0.998)
	if d.length_squared() < 1e-6:
		return
	d = d.normalized()
	var polo := g2.origin - g1.origin
	polo -= d * polo.dot(d)
	if polo.length_squared() < 1e-6:
		return
	polo = polo.normalized()
	var ca := (a * a + l * l - b * b) / (2.0 * a * l)
	var dobra := g1.origin + d * a * ca + polo * a * sqrt(maxf(0.0, 1.0 - ca * ca))
	var fim := g1.origin + d * l
	g1.basis = Basis(Quaternion((g2.origin - g1.origin).normalized(), (dobra - g1.origin).normalized())) * g1.basis
	var q := Quaternion((g3.origin - g2.origin).normalized(), (fim - dobra).normalized())
	g2 = Transform3D(Basis(q) * g2.basis, dobra)
	e.set_bone_global_pose(_o[n1], g1)
	e.set_bone_global_pose(_o[n2], g2)
	e.set_bone_global_pose(_o[n3], Transform3D(alvo.basis, fim))
