extends RefCounted
## Biblioteca de animações de todos os personagens (modelos/animacoes.glb, gerada por fontes_3d/jogador/animacoes.py).
## Uso: Animacoes.instalar(animation_player, esqueleto). Serve em qualquer esqueleto com os mesmos nomes de osso.
## Sentar, Dirigir, Pilotar e Garupa: contato com o banco 0,45 m acima da origem. Dormir e Supino: de costas, apoio na origem.

const ARQUIVO := "res://jogador/modelos/animacoes.glb"
const EM_LACO := ["Parado", "Andar", "Trote", "Correr", "AndarTras", "AndarEsquerda", "AndarDireita", "Agachado", "AgachadoAndar",
	"Mirar", "ArmaBaixa", "MirarFuzil", "FuzilBaixo", "Soco", "Bloquear", "Algemar", "Radio", "Imobilizar", "Sentar", "Dirigir",
	"Pilotar", "Garupa", "Dormir", "Supino", "Agachamento"]
## Metros percorridos em 1 ciclo (1 s) de cada clipe de locomoção.
const PASSADA := {"Andar": 1.42, "Trote": 2.35, "Correr": 3.55, "AndarTras": 1.15, "AndarEsquerda": 1.2, "AndarDireita": 1.2, "AgachadoAndar": 1.05}
const VEL_ANDAR := 1.6
const VEL_TROTE := 3.2
const VEL_CORRER := 5.8

static var _origem: AnimationLibrary
static var _descanso := {} ## osso -> giro global em repouso no esqueleto de origem
static var _altura := 1.0
static var _prontas := {}


## speed_scale para o pé não deslizar ao andar para a frente nesta velocidade (m/s).
static func cadencia(velocidade: float) -> float:
	return velocidade / passada(velocidade)


## Metros por ciclo na mistura Andar → Trote → Correr usada nesta velocidade.
static func passada(velocidade: float) -> float:
	if velocidade <= VEL_TROTE:
		return lerpf(PASSADA.Andar, PASSADA.Trote, clampf((velocidade - VEL_ANDAR) / (VEL_TROTE - VEL_ANDAR), 0.0, 1.0))
	return lerpf(PASSADA.Trote, PASSADA.Correr, clampf((velocidade - VEL_TROTE) / (VEL_CORRER - VEL_TROTE), 0.0, 1.0))


## Põe os clipes no AnimationPlayer (ou AnimationTree) com os caminhos e eixos deste esqueleto. `nome` = nome da biblioteca.
static func instalar(tocador: AnimationMixer, esqueleto: Skeleton3D, nome: String = "") -> void:
	var raiz := tocador.get_node(tocador.root_node)
	var b := para_esqueleto(esqueleto, raiz.get_path_to(esqueleto))
	if tocador.has_animation_library(nome):
		tocador.remove_animation_library(nome)
	tocador.add_animation_library(nome, b)


## A mesma biblioteca é reaproveitada por todos os corpos com o mesmo repouso e caminho.
static func para_esqueleto(esqueleto: Skeleton3D, caminho: NodePath) -> AnimationLibrary:
	_carregar()
	var correcao := {}
	var igual := true
	var chave := str(caminho)
	for i in esqueleto.get_bone_count():
		var osso := esqueleto.get_bone_name(i)
		if _descanso.has(osso):
			var c: Quaternion = (_descanso[osso] as Quaternion).inverse() * esqueleto.get_bone_global_rest(i).basis.get_rotation_quaternion()
			correcao[osso] = c
			if c.angle_to(Quaternion.IDENTITY) > 0.002:
				igual = false
				chave += "|%s%.3v%.3f" % [osso, Vector3(c.x, c.y, c.z), c.w]
	var hips := esqueleto.find_bone("Hips")
	var escala := esqueleto.get_bone_global_rest(hips).origin.y / _altura if hips >= 0 else 1.0
	chave += "|%.3f" % escala
	if _prontas.has(chave):
		return _prontas[chave]
	var nova := AnimationLibrary.new()
	for nome in _origem.get_animation_list():
		nova.add_animation(nome, _adaptar(_origem.get_animation(nome), esqueleto, caminho, {} if igual else correcao, escala))
	_prontas[chave] = nova
	return nova


static func _carregar() -> void:
	if _origem:
		return
	var cena: Node = (load(ARQUIVO) as PackedScene).instantiate()
	var tocador: AnimationPlayer = cena.find_children("*", "AnimationPlayer", true, false)[0]
	var esq: Skeleton3D = cena.find_children("*", "Skeleton3D", true, false)[0]
	for i in esq.get_bone_count():
		_descanso[esq.get_bone_name(i)] = esq.get_bone_global_rest(i).basis.get_rotation_quaternion()
	_altura = esq.get_bone_global_rest(esq.find_bone("Hips")).origin.y
	_origem = tocador.get_animation_library(tocador.get_animation_library_list()[0]).duplicate(true)
	for nome in _origem.get_animation_list():
		_origem.get_animation(nome).loop_mode = Animation.LOOP_LINEAR if nome in EM_LACO else Animation.LOOP_NONE
	cena.free()


static func _adaptar(de: Animation, esq: Skeleton3D, caminho: NodePath, correcao: Dictionary, escala: float) -> Animation:
	var a: Animation = de.duplicate(true)
	for t in range(a.get_track_count() - 1, -1, -1):
		var osso := String(a.track_get_path(t).get_concatenated_subnames())
		var i := esq.find_bone(osso)
		if i < 0:
			a.remove_track(t)
			continue
		a.track_set_path(t, NodePath("%s:%s" % [caminho, osso]))
		if a.track_get_type(t) == Animation.TYPE_POSITION_3D and not is_equal_approx(escala, 1.0):
			for k in a.track_get_key_count(t):
				a.track_set_key_value(t, k, a.track_get_key_value(t, k) * escala)
		elif a.track_get_type(t) == Animation.TYPE_ROTATION_3D and not correcao.is_empty():
			var pai := esq.get_bone_parent(i)
			var cp: Quaternion = correcao.get(esq.get_bone_name(pai), Quaternion.IDENTITY) if pai >= 0 else Quaternion.IDENTITY
			for k in a.track_get_key_count(t):
				a.track_set_key_value(t, k, (cp.inverse() * (a.track_get_key_value(t, k) as Quaternion) * correcao[osso]).normalized())
	return a


## Pose global (no espaço do esqueleto) de um osso no início de um clipe, sem tocar a animação.
static func pose_no_clipe(esq: Skeleton3D, clipe: String, osso: String, tempo: float = 0.0) -> Transform3D:
	_carregar()
	var a := para_esqueleto(esq, NodePath("e")).get_animation(clipe)
	var t := Transform3D.IDENTITY
	var i := esq.find_bone(osso)
	while i >= 0:
		var l := esq.get_bone_rest(i)
		var p := NodePath("e:" + esq.get_bone_name(i))
		var r := a.find_track(p, Animation.TYPE_ROTATION_3D)
		if r >= 0:
			l.basis = Basis(a.rotation_track_interpolate(r, tempo))
		var o := a.find_track(p, Animation.TYPE_POSITION_3D)
		if o >= 0:
			l.origin = a.position_track_interpolate(o, tempo)
		t = l * t
		i = esq.get_bone_parent(i)
	return t
