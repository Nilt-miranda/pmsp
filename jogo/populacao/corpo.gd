extends Node3D
## Corpo visível do NPC: malha, cores e animação. O NPC manda tocar; este nó decide a taxa de atualização.

const PROVISORIO := "res://jogador/modelos/policial.glb"
const PELES := [Color("f0c8a4"), Color("dba679"), Color("c58c5c"), Color("a86f43"), Color("8a5532"), Color("633b24"), Color("452a1c")]
const CORES_CIMA := [Color("e8e6df"), Color("1f2327"), Color("7d2a2e"), Color("27466b"), Color("3f6b4a"), Color("c9a23f"),
	Color("8b8f94"), Color("b4562f"), Color("5a4470"), Color("9fbcd0"), Color("d49a9a"), Color("4d5a3a"), Color("d8c7a0"), Color("2f7376")]
const CORES_BAIXO := [Color("2b3a52"), Color("3f5674"), Color("1d2026"), Color("6d6350"), Color("57585a"), Color("7c8ca0"), Color("3b3026"), Color("45503f")]

## nome lógico -> [animação, velocidade nominal em m/s (0 = parada no lugar)]
const ANIMACOES := {"parado": ["Parado", 0.0], "andar": ["Andar", 1.35], "correr": ["Correr", 3.9]}

var anim: AnimationPlayer
var esqueleto: Skeleton3D
var atual := ""
var _mao: Node3D
static var _tintas := {}


func montar(ficha: Dictionary) -> void:
	var m: Node3D = load(PROVISORIO).instantiate()
	m.rotation.y = PI # o modelo olha para +Z; o personagem anda para -Z
	add_child(m)
	anim = m.find_child("AnimationPlayer", true, false)
	esqueleto = m.find_child("Skeleton3D", true, false)
	for n in ["Parado", "Andar", "Correr"]:
		anim.get_animation(n).loop_mode = Animation.LOOP_LINEAR
	if ficha.papel != "policial":
		_pintar(m.find_child("Corpo", true, false), ficha.aparencia)
	tocar("parado")


func _pintar(malha: MeshInstance3D, a: Dictionary) -> void:
	var cores := {"Pele": PELES[a.cor_pele], "Camisa": CORES_CIMA[a.cor_cima], "Calca": CORES_BAIXO[a.cor_baixo], "Colete": CORES_CIMA[a.cor_cima]}
	for i in malha.mesh.get_surface_count():
		var mat: Material = malha.mesh.surface_get_material(i)
		if cores.has(mat.resource_name):
			var cor: Color = cores[mat.resource_name]
			var chave: String = mat.resource_name + cor.to_html()
			if not _tintas.has(chave):
				_tintas[chave] = mat.duplicate()
				_tintas[chave].albedo_color = cor
			malha.set_surface_override_material(i, _tintas[chave])


## Nome desconhecido cai em "parado", sem aviso (combinado com ocorrencias e abordagem).
func tocar(nome: String, velocidade: float = 0.0) -> void:
	if not ANIMACOES.has(nome):
		nome = "parado"
	var d: Array = ANIMACOES[nome]
	if nome != atual:
		atual = nome
		anim.play(d[0], 0.25)
	anim.speed_scale = 1.0 if d[1] <= 0.0 else clampf(velocidade / d[1], 0.5, 1.8)


## Mão direita: -Z = sentido do cano, +Y = cima (combinado com `combate`).
func ponto_mao() -> Node3D:
	if _mao == null:
		var preso := BoneAttachment3D.new()
		preso.bone_name = "RightHand"
		esqueleto.add_child(preso)
		var osso := esqueleto.get_bone_global_rest(esqueleto.find_bone("RightHand")).basis.orthonormalized()
		var frente := Vector3.UP # os ossos apontam em +Y
		var cima := (osso.inverse() * Vector3.BACK).slide(frente).normalized()
		_mao = Node3D.new()
		_mao.basis = Basis.looking_at(frente, cima)
		_mao.position = frente * 0.08
		preso.add_child(_mao)
	return _mao


func altura_quadril() -> float:
	return esqueleto.get_bone_global_pose(esqueleto.find_bone("Hips")).origin.y * scale.y
