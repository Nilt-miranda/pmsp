extends Node3D
## Corpo visível do policial: modelo, roupa, mistura de animações e gestos. O jogador.gd diz a velocidade e o gesto; aqui só se mostra.
## Frente deste nó = -Z (o modelo, que olha para +Z, vai girado por dentro).

const Animacoes := preload("res://jogador/animacoes.gd")
const Ajuste := preload("res://jogador/ajuste_corpo.gd")
const Tarja := preload("res://jogador/tarja.gd")

const FARDA := ["Farda", "HTColete", "Bone"]
const CIVIL := ["Camiseta", "Jeans", "Tenis", "CabeloTopo"]
const CABECA := ["Cabeca", "Bone", "CabeloTopo"]
const ROUPAS := [
	{"nome": "Camiseta vinho e jeans", "camiseta": "#5E2A2C", "calca": "#2C3A52"},
	{"nome": "Camiseta branca e jeans claro", "camiseta": "#D9D6CE", "calca": "#536783"},
	{"nome": "Camiseta preta e calça cáqui", "camiseta": "#1E2023", "calca": "#8A7A5C"},
	{"nome": "Camiseta verde e calça preta", "camiseta": "#3F5B48", "calca": "#232529"},
]
## nome lógico -> [clipe, mãos fechadas, peso da mira]. Só braços e tronco; as pernas continuam andando.
const GESTOS := {
	"mirar": ["Mirar", true, 1.0], "mirar_fuzil": ["MirarFuzil", true, 1.0], "arma_baixa": ["ArmaBaixa", true, 0.0], "fuzil_baixo": ["FuzilBaixo", true, 0.0],
	"sacar": ["Sacar", true, 0.0], "recarregar": ["Recarregar", true, 0.0], "soco": ["Soco", true, 0.0], "bloquear": ["Bloquear", true, 0.0],
	"algemar": ["Algemar", false, 0.0], "radio": ["Radio", true, 0.0],
}
## nome lógico -> [clipe, mãos fechadas]. Corpo inteiro.
const ACOES := {
	"imobilizar": ["Imobilizar", false], "sentar": ["Sentar", false], "dirigir": ["Dirigir", true], "pilotar": ["Pilotar", true], "garupa": ["Garupa", false],
	"dormir": ["Dormir", false], "caido": ["Caido", false], "supino": ["Supino", true], "agachamento": ["Agachamento", true],
}
const DE_CIMA := ["Spine", "Chest", "Neck", "Head", "LeftShoulder", "LeftUpperArm", "LeftLowerArm", "LeftHand",
	"RightShoulder", "RightUpperArm", "RightLowerArm", "RightHand"]
const PASSO_LADO := 1.4
const PASSO_TRAS := 1.3

## Velocidade no espaço do corpo: x = direita, y = frente (m/s).
var velocidade := Vector2.ZERO
var agachado := 0.0
var no_ar := false
## Velocidade vertical (m/s) e a da saída do pulo: escolhem o instante da pose no ar.
var subida := 0.0
var impulso := 4.1
var pulo_correndo := 0.0 ## 0 = pulo parado, 1 = salto de corrida
var preparando := false ## dobra os joelhos antes de sair do chão
var gesto := ""
var acao := ""
var fase := 0.0 ## fase do passo (0–1); pé esquerdo em 0, direito em 0,5

var modelo: Node3D
var esqueleto: Skeleton3D
var ajuste: Ajuste
var arvore: AnimationTree
var _malhas := {}
var _mao: Marker3D
var _fardado := false
var _primeira := false
var _w := {"tronco": 0.0, "corpo": 0.0, "ar": 0.0, "mira": 0.0, "punhos": 0.0, "flexao": 0.0}
var _amortece := 0.0 ## quanto ainda falta dobrar os joelhos na aterrissagem


func _ready() -> void:
	modelo = (load("res://jogador/modelos/corpo.glb") as PackedScene).instantiate()
	modelo.rotation.y = PI
	add_child(modelo)
	esqueleto = modelo.find_children("*", "Skeleton3D", true, false)[0]
	for m: MeshInstance3D in modelo.find_children("*", "MeshInstance3D", true, false):
		_malhas[String(m.name)] = m
		# A malha se dobra e se deita: caixa folgada para não sumir na borda da tela.
		m.custom_aabb = AABB(Vector3(-1.2, -0.6, -1.2), Vector3(2.4, 2.8, 2.4))
	ajuste = Ajuste.new()
	esqueleto.add_child(ajuste)
	var preso := BoneAttachment3D.new()
	preso.bone_name = "RightHand"
	esqueleto.add_child(preso)
	_mao = Marker3D.new()
	_mao.name = "PontoMao"
	preso.add_child(_mao)
	_mao.transform = _transform_palma()
	_montar_arvore()
	vestir(false, 0)


## -Z = cano, +Y = cima, origem na palma, na pose de mira.
func _transform_palma() -> Transform3D:
	var mao := esqueleto.get_bone_global_rest(esqueleto.find_bone("RightHand"))
	var dedos := (mao.origin - esqueleto.get_bone_global_rest(esqueleto.find_bone("RightLowerArm")).origin).normalized()
	var cima := Vector3(0, 0, 1)
	cima = (cima - dedos * cima.dot(dedos)).normalized()
	var b := Basis(dedos.cross(cima), cima, -dedos)
	return Transform3D(mao.basis.inverse() * b, ajuste.palma(esqueleto, "Right"))


# ---------- mistura de animações ----------

func _clipe(nome: String) -> AnimationNodeAnimation:
	var a := AnimationNodeAnimation.new()
	a.animation = nome
	return a


func _troca(tabela: Dictionary, bt: AnimationNodeBlendTree, nome: String) -> void:
	var t := AnimationNodeTransition.new()
	t.xfade_time = 0.18
	t.allow_transition_to_self = true
	t.input_count = tabela.size()
	bt.add_node(nome, t)
	var i := 0
	for k: String in tabela:
		t.set_input_name(i, k)
		bt.add_node(nome + "_" + k, _clipe(tabela[k][0]))
		bt.connect_node(nome, i, nome + "_" + k)
		i += 1


func _montar_arvore() -> void:
	arvore = AnimationTree.new()
	arvore.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE
	modelo.add_child(arvore)
	arvore.root_node = arvore.get_path_to(modelo)
	Animacoes.instalar(arvore, esqueleto)
	var passos := AnimationNodeBlendSpace2D.new()
	passos.sync = true
	passos.min_space = Vector2(-7, -7)
	passos.max_space = Vector2(7, 7)
	for p: Array in [["Andar", 0.0, Animacoes.VEL_ANDAR], ["Trote", 0.0, Animacoes.VEL_TROTE], ["Correr", 0.0, Animacoes.VEL_CORRER],
			["AndarTras", 0.0, -PASSO_TRAS], ["AndarEsquerda", -PASSO_LADO, 0.0], ["AndarDireita", PASSO_LADO, 0.0]]:
		passos.add_blend_point(_clipe(p[0]), Vector2(p[1], p[2]), -1, p[0])
	var bt := AnimationNodeBlendTree.new()
	bt.add_node("parado", _clipe("Parado"))
	bt.add_node("passos", passos)
	bt.add_node("ritmo", AnimationNodeTimeScale.new())
	bt.add_node("loco", AnimationNodeBlend2.new())
	bt.add_node("ag_parado", _clipe("Agachado"))
	bt.add_node("ag_anda", _clipe("AgachadoAndar"))
	bt.add_node("ag_ritmo", AnimationNodeTimeScale.new())
	bt.add_node("ag", AnimationNodeBlend2.new())
	bt.add_node("abaixa", AnimationNodeBlend2.new())
	bt.add_node("pulo", _clipe("Pulo"))
	bt.add_node("salto", _clipe("PuloCorrendo"))
	bt.add_node("pulo_tipo", AnimationNodeBlend2.new())
	bt.add_node("pulo_hora", AnimationNodeTimeSeek.new())
	bt.add_node("ar", AnimationNodeBlend2.new())
	bt.add_node("dobra", _clipe("Flexao"))
	bt.add_node("dobra_hora", AnimationNodeTimeSeek.new())
	bt.add_node("flexao", AnimationNodeBlend2.new())
	_troca(ACOES, bt, "acao")
	bt.add_node("corpo", AnimationNodeBlend2.new())
	_troca(GESTOS, bt, "gesto")
	bt.add_node("gesto_ritmo", AnimationNodeTimeScale.new())
	var tronco := AnimationNodeBlend2.new()
	tronco.filter_enabled = true
	var caminho := modelo.get_path_to(esqueleto)
	for osso: String in DE_CIMA:
		tronco.set_filter_path(NodePath("%s:%s" % [caminho, osso]), true)
	bt.add_node("tronco", tronco)
	for l: Array in [["ritmo", 0, "passos"], ["loco", 0, "parado"], ["loco", 1, "ritmo"], ["ag_ritmo", 0, "ag_anda"], ["ag", 0, "ag_parado"], ["ag", 1, "ag_ritmo"],
			["abaixa", 0, "loco"], ["abaixa", 1, "ag"], ["ar", 0, "abaixa"], ["ar", 1, "pulo_hora"], ["pulo_hora", 0, "pulo_tipo"], ["pulo_tipo", 0, "pulo"], ["pulo_tipo", 1, "salto"],
			["flexao", 0, "ar"], ["flexao", 1, "dobra_hora"], ["dobra_hora", 0, "dobra"], ["corpo", 0, "flexao"], ["corpo", 1, "acao"],
			["gesto_ritmo", 0, "gesto"], ["tronco", 0, "corpo"], ["tronco", 1, "gesto_ritmo"], ["output", 0, "tronco"]]:
		bt.connect_node(l[0], l[1], l[2])
	arvore.tree_root = bt
	arvore.active = true


func duracao(nome: String) -> float:
	var c: Array = GESTOS.get(nome, ACOES.get(nome, []))
	return arvore.get_animation(c[0]).length if not c.is_empty() else 0.0


## "" solta o gesto. `tempo` > 0 ajusta o ritmo para o clipe caber nesse tempo.
func fazer_gesto(nome: String, tempo: float = 0.0) -> void:
	gesto = nome
	if nome != "":
		arvore.set("parameters/gesto/transition_request", nome)
		arvore.set("parameters/gesto_ritmo/scale", duracao(nome) / tempo if tempo > 0.0 and nome in ["sacar", "recarregar", "soco", "algemar"] else 1.0)


func fazer_acao(nome: String) -> void:
	if nome != "" and nome != acao:
		arvore.set("parameters/acao/transition_request", nome)
	acao = nome


func _process(delta: float) -> void:
	_andar(delta)
	_pular(delta)
	_ir("corpo", 1.0 if acao != "" else 0.0, delta, 5.0)
	_ir("tronco", 1.0 if gesto != "" else 0.0, delta, 7.0)
	arvore.set("parameters/ar/blend_amount", smoothstep(0.0, 1.0, _w.ar))
	arvore.set("parameters/corpo/blend_amount", smoothstep(0.0, 1.0, _w.corpo))
	arvore.set("parameters/tronco/blend_amount", smoothstep(0.0, 1.0, _w.tronco))
	arvore.set("parameters/abaixa/blend_amount", smoothstep(0.0, 1.0, agachado))
	var quer_mira: float = GESTOS[gesto][2] if gesto != "" else 0.0
	_ir("mira", quer_mira, delta, 6.0)
	if quer_mira > 0.0:
		ajuste.clipe_mira = GESTOS[gesto][0]
	ajuste.peso_mira = smoothstep(0.0, 1.0, _w.mira)
	_punhos(delta)


## Chamado ao tocar o chão. `forca` 0–1: quanto os joelhos dobram.
func aterrissar(forca: float) -> void:
	_amortece = maxf(_amortece, forca)


## Pose no ar pela velocidade vertical; joelhos dobram no impulso e na chegada.
func _pular(delta: float) -> void:
	_ir("ar", 1.0 if no_ar and acao == "" else 0.0, delta, 12.0)
	if no_ar:
		arvore.set("parameters/pulo_hora/seek_request", clampf(0.5 - subida / (2.0 * impulso), 0.0, 1.0))
	else:
		arvore.set("parameters/pulo_hora/seek_request", 1.0)
	arvore.set("parameters/pulo_tipo/blend_amount", pulo_correndo)
	var alvo := 1.0 if preparando else _amortece
	if acao != "" or no_ar:
		alvo = 0.0
	_ir("flexao", alvo, delta, 11.0 if alvo > _w.flexao else (9.0 if no_ar else 3.2))
	if _w.flexao >= _amortece - 0.01:
		_amortece = 0.0
	arvore.set("parameters/dobra_hora/seek_request", 0.0 if preparando or no_ar else 1.0)
	arvore.set("parameters/flexao/blend_amount", smoothstep(0.0, 1.0, _w.flexao))


func _ir(chave: String, alvo: float, delta: float, vel: float) -> void:
	_w[chave] = move_toward(_w[chave], alvo, delta * vel)


## Passos na cadência exata do chão percorrido: o pé apoiado não desliza.
func _andar(delta: float) -> void:
	var v := velocidade
	var rapidez := v.length()
	# Tamanho do passo na direção pedida, na borda do espaço de mistura.
	var borda := absf(v.x) / PASSO_LADO + absf(v.y) / (Animacoes.VEL_ANDAR if v.y >= 0.0 else PASSO_TRAS)
	var pos := v / borda if borda < 1.0 and borda > 0.001 else v
	var anel := pos.length()
	var peso := clampf(rapidez / (anel * 0.8), 0.0, 1.0) if anel > 0.001 else 0.0
	var parte_lado := clampf(absf(pos.x) / PASSO_LADO, 0.0, 1.0)
	var passo_reto: float = Animacoes.passada(pos.y) if v.y >= 0.0 else Animacoes.PASSADA.AndarTras
	var passo := lerpf(passo_reto, Animacoes.PASSADA.AndarDireita, parte_lado)
	var ritmo := rapidez / (peso * passo) if peso > 0.01 else 1.0
	var ag_peso := clampf(rapidez / 0.7, 0.0, 1.0)
	var ag_ritmo: float = rapidez / (ag_peso * Animacoes.PASSADA.AgachadoAndar) if ag_peso > 0.01 else 1.0
	if rapidez > 0.05:
		arvore.set("parameters/passos/blend_position", pos)
		fase = fposmod(fase + delta * (ag_ritmo if agachado > 0.5 else ritmo), 1.0)
	arvore.set("parameters/ritmo/scale", ritmo)
	arvore.set("parameters/loco/blend_amount", peso)
	arvore.set("parameters/ag_ritmo/scale", ag_ritmo)
	arvore.set("parameters/ag/blend_amount", ag_peso)


func _punhos(delta: float) -> void:
	var fecha: bool = (gesto != "" and GESTOS[gesto][1]) or (acao != "" and ACOES[acao][1])
	_ir("punhos", 1.0 if fecha else 0.0, delta, 8.0)
	var b: MeshInstance3D = _malhas.Bracos
	b.set("blend_shapes/FecharD", _w.punhos if gesto != "radio" else 0.0)
	b.set("blend_shapes/FecharE", _w.punhos)
	(_malhas.HT as Node3D).visible = gesto == "radio" and _fardado
	(_malhas.HTColete as Node3D).visible = _fardado and gesto != "radio"


# ---------- roupa e visão ----------

func vestir(farda: bool, roupa: int) -> void:
	_fardado = farda
	for n: String in FARDA:
		(_malhas[n] as Node3D).visible = farda
	for n: String in CIVIL:
		(_malhas[n] as Node3D).visible = not farda
	var r: Dictionary = ROUPAS[clampi(roupa, 0, ROUPAS.size() - 1)]
	_pintar("Camiseta", Color(r.camiseta))
	_pintar("Jeans", Color(r.calca))


func _pintar(nome: String, cor: Color) -> void:
	var m: MeshInstance3D = _malhas[nome]
	var mat: BaseMaterial3D = m.get_surface_override_material(0)
	if mat == null:
		mat = m.mesh.surface_get_material(0).duplicate()
		m.set_surface_override_material(0, mat)
	mat.albedo_color = cor


func escrever_nome(nome: String) -> void:
	Tarja.aplicar(modelo, nome)


## Na 1ª pessoa a cabeça só faz sombra.
func esconder_cabeca(sim: bool) -> void:
	if sim == _primeira:
		return
	_primeira = sim
	for n: String in CABECA:
		(_malhas[n] as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if sim else GeometryInstance3D.SHADOW_CASTING_SETTING_ON


func ponto_mao() -> Node3D:
	return _mao
