extends Node3D
## Corpo visível do NPC: peças (roupa, cabeça, cabelo, acessórios) no mesmo esqueleto, um material só.
## O NPC manda tocar; este nó decide a taxa de atualização pela distância da câmera.

const PECAS := "res://populacao/modelos/pessoas.glb"
const POLICIAL := "res://jogador/modelos/policial.glb"
const TINTA := preload("res://populacao/pessoa.gdshader")
const FARDA := preload("res://populacao/farda.gdshader")
const Tarjeta := preload("res://populacao/tarjeta.gd")
const PELES := [Color("e9bd98"), Color("d3a077"), Color("bd8659"), Color("a06c44"), Color("7f5033"), Color("5e3a25"), Color("432a1d")]
const CABELOS := [Color("0d0a09"), Color("17100c"), Color("26180f"), Color("3a2415"), Color("55371f"), Color("8a6236"), Color("6f6c69"), Color("c9c5bf")]
const CIMA := [Color("dcdad3"), Color("22262b"), Color("7d2a2e"), Color("27466b"), Color("3f6b4a"), Color("c29c40"),
	Color("8b8f94"), Color("b4562f"), Color("5a4470"), Color("93b1c5"), Color("cc9494"), Color("4d5a3a"), Color("d0bf99"), Color("2f7376")]
const BAIXO := [Color("2b3a52"), Color("3f5674"), Color("1d2026"), Color("6d6350"), Color("57585a"), Color("6f7f93"), Color("3b3026"), Color("45503f")]
const CALCADOS := [Color("1b1c1e"), Color("cfccc4"), Color("4a3324"), Color("34435a"), Color("6e2f2c")]
const EXTRAS := [Color("23262a"), Color("2c4a37"), Color("6b2326"), Color("2a3b5c"), Color("8a7a55"), Color("b9b4a8")]
const UNIFORMES := [Color("2f4a63"), Color("c9682a"), Color("4b5a46"), Color("6a6d70")]
const NEUTRAS := [0, 1, 6, 3] ## cores de estampa que combinam com qualquer base
const SOCIAIS := [0, 9, 12, 6, 3, 10]

## Clipes do `jogador` e os meus gestos; o primeiro arquivo que tiver o nome ganha.
const ARQUIVOS_ANIM := ["res://populacao/modelos/gestos.glb", "res://jogador/modelos/animacoes.glb"]
## Clipes que tocam uma vez e ficam no último quadro.
const UMA_VEZ := ["EntregarDocumento", "Acenar", "Chutar", "Soco", "Algemar", "Caido", "Sacar", "Recarregar", "Pulo"]
## Andar com os braços de outra pose: nome -> [pernas, braços, ossos trocados]
const BRACOS := ["LeftUpperArm", "LeftLowerArm", "LeftHand", "RightUpperArm", "RightLowerArm", "RightHand"]
const MISTURAS := {"AndarAlgemado": ["Andar", "Algemado", BRACOS], "AndarCelular": ["Andar", "Celular", ["RightUpperArm", "RightLowerArm", "RightHand", "Head"]],
	"AndarMaosAlto": ["Andar", "MaosCabeca", BRACOS]}

## nome lógico -> [animação, metros por segundo em ritmo 1 (0 = parada no lugar)]
const ANIMACOES := {"parado": ["ParadoCivil", 0.0], "andar": ["Andar", 1.42], "trotar": ["Trote", 2.35], "correr": ["Correr", 3.55],
	"andar_algemado": ["AndarAlgemado", 1.42], "andar_celular": ["AndarCelular", 1.42], "andar_rendido": ["AndarMaosAlto", 1.42],
	"rendido": ["MaosCabeca", 0.0], "maos_na_cabeca": ["MaosCabeca", 0.0], "maos_cabeca": ["MaosCabeca", 0.0], "maos_ao_alto": ["MaosAlto", 0.0],
	"ajoelhado": ["Ajoelhado", 0.0], "algemado": ["Algemado", 0.0], "revistado": ["Revistado", 0.0], "conversar": ["Conversar", 0.0],
	"gesticular": ["Discutir", 0.0], "discutir": ["Discutir", 0.0], "bracos_cruzados": ["BracosCruzados", 0.0], "nervoso": ["Nervoso", 0.0],
	"medo": ["Medo", 0.0], "refem": ["Refem", 0.0], "celular": ["Celular", 0.0], "telefone": ["Telefone", 0.0], "filmar": ["Filmar", 0.0],
	"sentar_chao": ["SentarChao", 0.0], "chorar": ["Chorar", 0.0], "olhar_em_volta": ["OlharEmVolta", 0.0], "acenar": ["Acenar", 0.0], "chamar": ["Chamar", 0.0], "apontar": ["Apontar", 0.0], "chutar": ["Chutar", 0.0],
	"entregar_documento": ["EntregarDocumento", 0.0], "imobilizado": ["Imobilizado", 0.0], "caido": ["Caido", 0.0], "sentar": ["Sentar", 0.0],
	"dirigir": ["Dirigir", 0.0], "pilotar": ["Pilotar", 0.0], "garupa": ["Garupa", 0.0], "imobilizar": ["Imobilizar", 0.0], "mirar": ["Mirar", 0.0], "atirar": ["Mirar", 0.0], "soco": ["Soco", 0.0], "bloquear": ["Bloquear", 0.0],
	"algemar": ["Algemar", 0.0], "radio": ["Radio", 0.0], "falar": ["Conversar", 0.0], "arma_baixa": ["ArmaBaixa", 0.0], "dormir": ["Dormir", 0.0]}
const COM_CELULAR := ["celular", "telefone", "filmar", "andar_celular"]
## Distância da câmera -> segundos entre atualizações da pose.
const RITMOS := [[12.0, 0.0], [24.0, 0.033], [45.0, 0.08], [INF, 0.16]]

var anim: AnimationPlayer
var esqueleto: Skeleton3D
var atual := ""
var _mao: Node3D
var _celular: MeshInstance3D
var _acumulado := 0.0
var _intervalo := 0.0
var _visivel: VisibleOnScreenNotifier3D
var _cabeca := -1
var _giro_cabeca := 0.0
## Para onde virar o rosto (null = frente).
var olhar: Variant = null

static var _pecas := {} ## nome -> [Mesh, Skin]
static var _modelo_esqueleto: PackedScene
static var _biblioteca: AnimationLibrary
static var _material: ShaderMaterial
static var _fardas := {} ## nome de guerra -> material
static var _material_celular: StandardMaterial3D


static func _carregar() -> void:
	_material = ShaderMaterial.new()
	_material.shader = TINTA
	var cena: Node = load(PECAS).instantiate()
	for m: MeshInstance3D in cena.find_children("*", "MeshInstance3D", true, false):
		_pecas[String(m.name)] = [m.mesh, m.skin]
	var vazio: Skeleton3D = cena.find_child("Skeleton3D", true, false).duplicate()
	for f in vazio.get_children():
		vazio.remove_child(f)
		f.free()
	_modelo_esqueleto = PackedScene.new() # guardar o nó vazaria ao fechar o jogo
	_modelo_esqueleto.pack(vazio)
	vazio.free()
	cena.free()
	_biblioteca = AnimationLibrary.new()
	for arquivo in ARQUIVOS_ANIM + [POLICIAL]:
		if ResourceLoader.exists(arquivo):
			_somar_clipes(arquivo)
	for nome in MISTURAS:
		var m: Array = MISTURAS[nome]
		_biblioteca.add_animation(nome, _misturar(_biblioteca.get_animation(m[0]), _biblioteca.get_animation(m[1]), m[2]))


static func _somar_clipes(arquivo: String) -> void:
	var cena: Node = load(arquivo).instantiate()
	var a: AnimationPlayer = cena.find_child("AnimationPlayer", true, false)
	for n in a.get_animation_list():
		if _biblioteca.has_animation(n):
			continue
		var c: Animation = a.get_animation(n).duplicate()
		c.loop_mode = Animation.LOOP_NONE if n in UMA_VEZ else Animation.LOOP_LINEAR
		for t in c.get_track_count():
			c.track_set_path(t, NodePath("Skeleton3D:" + c.track_get_path(t).get_concatenated_subnames()))
		_biblioteca.add_animation(n, c)
	cena.free()


static func _misturar(pernas: Animation, bracos: Animation, ossos: Array) -> Animation:
	var c: Animation = pernas.duplicate()
	for osso in ossos:
		var caminho := NodePath("Skeleton3D:" + osso)
		var de := bracos.find_track(caminho, Animation.TYPE_ROTATION_3D)
		if de < 0:
			continue
		var t := c.find_track(caminho, Animation.TYPE_ROTATION_3D)
		if t >= 0:
			c.remove_track(t)
		t = c.add_track(Animation.TYPE_ROTATION_3D)
		c.track_set_path(t, caminho)
		c.rotation_track_insert_key(t, 0.0, bracos.rotation_track_interpolate(de, 0.0))
	return c


func montar(ficha: Dictionary) -> void:
	if _pecas.is_empty():
		_carregar()
	rotation.y = PI # os modelos olham para +Z; o personagem anda para -Z
	esqueleto = _modelo_esqueleto.instantiate()
	esqueleto.name = "Skeleton3D"
	add_child(esqueleto)
	_vestir(ficha)
	anim = AnimationPlayer.new()
	anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	add_child(anim)
	anim.add_animation_library("", _biblioteca)
	_cabeca = esqueleto.find_bone("Head")
	_visivel = VisibleOnScreenNotifier3D.new()
	_visivel.aabb = AABB(Vector3(-1, 0, -1), Vector3(2, 2.1, 2))
	add_child(_visivel)
	tocar("parado")
	anim.advance(randf() * 3.0)
	_acumulado = randf() * 0.1


## A pose de quem está longe ou fora da tela é atualizada poucas vezes por segundo.
func _process(delta: float) -> void:
	_acumulado += delta
	if _acumulado < _intervalo:
		return
	var passou := _acumulado
	_acumulado = 0.0
	anim.advance(passou)
	var cam := get_viewport().get_camera_3d()
	var d := cam.global_position.distance_to(global_position) if cam else 0.0
	if not _visivel.is_on_screen():
		_intervalo = 0.4
	else:
		for r in RITMOS:
			if d < r[0]:
				_intervalo = r[1]
				break
	if d < 22.0:
		_virar_cabeca(passou)


func _virar_cabeca(passou: float) -> void:
	var quer := 0.0
	if olhar != null:
		var alvo_local: Vector3 = global_transform.affine_inverse() * (olhar as Vector3)
		var a := atan2(alvo_local.x, alvo_local.z) # neste nó o corpo olha para +Z
		quer = clampf(a, -1.15, 1.15) if absf(a) < 2.3 else 0.0
	_giro_cabeca = lerpf(_giro_cabeca, quer, minf(1.0, passou * 5.0))
	if absf(_giro_cabeca) > 0.01:
		esqueleto.set_bone_pose_rotation(_cabeca, Quaternion(Vector3.UP, _giro_cabeca) * esqueleto.get_bone_pose_rotation(_cabeca))


func na_tela() -> bool:
	return _visivel.is_on_screen()


func _fardar(ficha: Dictionary) -> void:
	var a: Dictionary = ficha.aparencia
	var g: String = ficha.genero
	var cores := {"pele": PELES[a.cor_pele], "cabelo": CABELOS[a.cor_cabelo]}
	var pano := _material_farda(ficha.nome_guerra)
	_peca("pm_" + g, {"pele": cores.pele}, pano)
	_peca("pm_bone", {}, pano)
	_peca("cabeca_%s%d" % [g, a.rosto % (4 if g == "m" else 3)], cores)
	_peca("cabelo_raspado" if g == "m" else "cabelo_coque", cores)
	if a.oculos:
		_peca("oculos", cores)
	scale = Vector3.ONE * a.altura


static func _material_farda(nome: String) -> ShaderMaterial:
	if not _fardas.has(nome):
		var m := ShaderMaterial.new()
		m.shader = FARDA
		m.set_shader_parameter("frente", load("res://jogador/modelos/policial_TxFrente.png"))
		m.set_shader_parameter("costas", load("res://jogador/modelos/policial_TxCostas.png"))
		m.set_shader_parameter("bandeira", load("res://comum/institucional/bandeira_sp.png"))
		m.set_shader_parameter("logomarca", load("res://comum/institucional/logomarca_pmesp.png"))
		m.set_shader_parameter("nome", Tarjeta.textura(nome))
		_fardas[nome] = m
	return _fardas[nome]


func _vestir(ficha: Dictionary) -> void:
	if ficha.papel == "policial":
		_fardar(ficha)
		return
	var a: Dictionary = ficha.aparencia
	var g: String = ficha.genero
	var velho: bool = ficha.idade >= 58
	var roupa: String = "%s_%s" % [g, a.roupa]
	if velho and g == "m" and a.roupa in ["social", "camiseta_bermuda"]:
		roupa = "m_idoso"
	var cores := {"pele": PELES[a.cor_pele], "cabelo": CABELOS[a.cor_cabelo], "cima": CIMA[a.cor_cima], "baixo": BAIXO[a.cor_baixo],
		"calcado": CALCADOS[a.cor_calcado], "extra": EXTRAS[(a.cor_cima + a.cor_baixo) % EXTRAS.size()], "segunda": CIMA[NEUTRAS[(a.cor_cima + a.cor_baixo) % 3 if a.cor_cima > 0 else 3]],
		"estampa": [0, 0, 0, 1, 2, 3, 0, 4][(a.cor_cima * 3 + a.cor_baixo) % 8]}
	match a.roupa:
		"uniforme":
			cores.cima = UNIFORMES[a.cor_cima % UNIFORMES.size()]
			cores.baixo = cores.cima.darkened(0.12)
			cores.calcado = CALCADOS[0]
			cores.estampa = 0
		"social":
			cores.cima = CIMA[SOCIAIS[a.cor_cima % SOCIAIS.size()]]
			cores.estampa = 2 if a.cor_cima % 5 == 0 else 0
			cores.calcado = CALCADOS[0 if a.cor_calcado % 2 == 0 else 2]
		"avental":
			cores.cima = CIMA[0]
			cores.estampa = 0
		"vestido":
			cores.estampa = [0, 4, 4, 0][a.cor_baixo % 4]
	_peca(roupa, cores)
	_peca("cabeca_%s_idoso" % g if velho else "cabeca_%s%d" % [g, a.rosto % (4 if g == "m" else 3)], cores)
	var cabelo: String = a.cabelo
	if a.bone:
		if cabelo in ["medio", "cacheado", "coque"]:
			cabelo = "curto"
		_peca("bone", cores)
	_peca("cabelo_" + cabelo, cores)
	if a.barba:
		_peca("barba", cores)
	if a.oculos:
		_peca("oculos", cores)
	if a.mochila and a.roupa not in ["avental", "jaleco"]:
		_peca("mochila", cores)
	scale = Vector3(a.altura * a.largura, a.altura, a.altura * a.largura)


func _peca(nome: String, cores: Dictionary, material: Material = _material) -> void:
	var m := MeshInstance3D.new()
	m.name = nome
	m.mesh = _pecas[nome][0]
	m.skin = _pecas[nome][1]
	m.material_override = material
	esqueleto.add_child(m)
	m.skeleton = NodePath("..")
	for c in cores:
		m.set_instance_shader_parameter(c, cores[c])


## Nome desconhecido cai em "parado", sem aviso (combinado com ocorrencias e abordagem).
func tocar(nome: String, velocidade: float = 0.0) -> void:
	if nome != atual:
		atual = nome
		var clipe: String = ANIMACOES[nome][0] if ANIMACOES.has(nome) else "ParadoCivil"
		if not _biblioteca.has_animation(clipe):
			clipe = "ParadoCivil"
		if anim.current_animation != clipe:
			anim.play(clipe, 0.28)
		_mostrar_celular(nome in COM_CELULAR)
	var passada: float = ANIMACOES[nome][1] if ANIMACOES.has(nome) else 0.0
	anim.speed_scale = 1.0 if passada <= 0.0 else clampf(velocidade / (passada * scale.y), 0.4, 1.7)


## Repete um gesto de uma vez só, mesmo que ele já esteja na tela.
func repetir(nome: String) -> void:
	atual = ""
	anim.stop(true)
	tocar(nome)


func _mostrar_celular(sim: bool) -> void:
	if sim and _celular == null:
		_celular = MeshInstance3D.new()
		var caixa := BoxMesh.new()
		caixa.size = Vector3(0.012, 0.072, 0.148)
		caixa.material = _vidro()
		_celular.mesh = caixa
		_celular.position = Vector3(-0.035, 0.0, -0.045)
		ponto_mao().add_child(_celular)
	if _celular:
		_celular.visible = sim


static func _vidro() -> StandardMaterial3D:
	if _material_celular == null:
		_material_celular = StandardMaterial3D.new()
		_material_celular.albedo_color = Color("15181c")
		_material_celular.roughness = 0.25
	return _material_celular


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
