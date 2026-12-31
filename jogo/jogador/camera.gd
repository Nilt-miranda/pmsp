extends Camera3D
## Câmera do jogador: 3ª pessoa sobre o ombro, 1ª pessoa e as duas versões dentro de veículo.
## Não é interpolada pela física: o jogador.gd chama atualizar() a cada quadro com a posição já suavizada.

const SENSIBILIDADE := 0.0022
const LIMITE_CIMA := 1.25
const LIMITE_BAIXO := -1.35
const RAIO := 0.17
const TROCA := 0.24 ## segundos da passagem entre 3ª e 1ª pessoa

var giro := 0.0 ## giro no mundo, 0 = -Z
var incl := 0.0 ## positivo = para cima
var primeira := 0.0 ## 0 = 3ª pessoa, 1 = 1ª pessoa
var _tranco := Vector2.ZERO ## recuo somado (vertical, lateral)
var _dist := 2.5
var _ombro := 0.45
var _altura := 1.62
var _mira := 0.0
var _sem_mouse := 9.0
var _esfera := SphereShape3D.new()
var _rumo_carro := 0.0
var _no_carro := false
var _aperto := 0.0 ## 0–1: parede atrás do veículo; a câmera sobe e olha para baixo em vez de colar no teto


func _ready() -> void:
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cull_mask = 0xFFFFF
	near = 0.05
	far = 700.0
	fov = 62.0
	_esfera.radius = RAIO


func mover_mouse(rel: Vector2) -> void:
	var s: float = SENSIBILIDADE * float(Interface.opcao("sensibilidade")) * lerpf(1.0, 0.55, _mira)
	giro = wrapf(giro - rel.x * s, -PI, PI)
	incl = clampf(incl - rel.y * s * (-1.0 if Interface.opcao("inverter_y") else 1.0), LIMITE_BAIXO, LIMITE_CIMA)
	_sem_mouse = 0.0


func recuo(vertical: float, lateral: float) -> void:
	_tranco += Vector2(vertical, lateral)


func base_visao() -> Basis:
	return Basis(Vector3.UP, giro + _tranco.y) * Basis(Vector3.RIGHT, clampf(incl + _tranco.x, -1.5, 1.5))


## `pe`: posição suavizada dos pés. `e`: {"primeira", "mirando", "correndo", "agachado" (0–1), "fase", "rapidez"}
func atualizar(delta: float, pe: Vector3, e: Dictionary, ignorar: Array[RID]) -> void:
	_no_carro = false
	primeira = move_toward(primeira, 1.0 if e.primeira else 0.0, delta / TROCA)
	_mira = move_toward(_mira, 1.0 if e.mirando else 0.0, delta * 6.0)
	var t := smoothstep(0.0, 1.0, primeira)
	var m := smoothstep(0.0, 1.0, _mira)
	var b := base_visao()
	var dentro: bool = Mundo.em_interior()
	var quer_dist := lerpf(1.95 if dentro else (2.9 if e.correndo else 2.5), 1.05, m)
	var quer_ombro := lerpf(0.36 if dentro else 0.45, 0.42, m)
	_altura = lerpf(1.60, 1.13, e.agachado)
	# 3ª pessoa: do pescoço para o ombro, do ombro para trás.
	var centro := pe + Vector3.UP * _altura
	var lado := Vector3(cos(giro), 0, -sin(giro))
	var livre_o := _livre(centro, lado * quer_ombro, ignorar)
	_ombro = _amolecer(_ombro, quer_ombro * livre_o, delta)
	var no_ombro := centro + lado * _ombro
	var livre_d := _livre(no_ombro, b.z * quer_dist, ignorar)
	_dist = _amolecer(_dist, quer_dist * livre_d, delta)
	var terceira_pos := no_ombro + b.z * _dist
	# 1ª pessoa: os olhos giram em volta do pescoço, então olhar para baixo avança a cabeça.
	var primeira_pos := olhos(pe, e)
	global_transform = Transform3D(b, terceira_pos.lerp(primeira_pos, t))
	var correndo: float = 4.0 if e.correndo else 0.0
	_abrir(lerpf(lerpf(62.0, 46.0, m), lerpf(70.0, 54.0, m), t) + correndo, delta)


func olhos(pe: Vector3, e: Dictionary) -> Vector3:
	var b := base_visao()
	var frente := Vector3(-sin(giro), 0, -cos(giro))
	var ritmo := clampf(float(e.rapidez) / 5.8, 0.0, 1.0)
	var balanco := Vector3.UP * cos(float(e.fase) * TAU * 2.0) * -0.022 * ritmo + b.x * cos(float(e.fase) * TAU) * 0.012 * ritmo
	return pe + Vector3.UP * lerpf(1.55, 1.08, e.agachado) + frente * (0.02 + 0.16 * float(e.agachado)) + b * Vector3(0, 0.115, -0.10) + balanco


## Dentro de veículo. `assento`: transformação interpolada do jogador sentado.
func atualizar_veiculo(delta: float, veiculo: Node3D, assento: Transform3D, em_primeira: bool, ignorar: Array[RID]) -> void:
	var tv := veiculo.get_global_transform_interpolated()
	var rumo := atan2(tv.basis.z.x, tv.basis.z.z)
	var moto: bool = veiculo.has_method("eh_moto") and veiculo.eh_moto()
	# Repouso da 1ª pessoa: no carro olha um pouco para baixo (volante e mãos no quadro);
	# na moto o tronco vem à frente, e baixar mais mostraria a gola por dentro.
	var repouso := (-0.10 if moto else -0.20) if em_primeira else -0.13
	if not _no_carro:
		_no_carro = true
		_rumo_carro = rumo
		giro = rumo
		incl = repouso
		_dist = 1.5
		_aperto = 0.0
	_sem_mouse += delta
	_mira = 0.0
	_tranco = _tranco.lerp(Vector2.ZERO, minf(1.0, delta * 8.0))
	primeira = move_toward(primeira, 1.0 if em_primeira else 0.0, delta / TROCA)
	var t := smoothstep(0.0, 1.0, primeira)
	var kmh: float = veiculo.velocidade_kmh() if veiculo.has_method("velocidade_kmh") else 0.0
	giro += wrapf(rumo - _rumo_carro, -PI, PI) * t
	_rumo_carro = rumo
	if t > 0.0 and t < 1.0:
		incl = lerpf(incl, repouso, 1.0 - exp(-delta * 16.0))
	elif _sem_mouse > 1.2 and kmh > 6.0:
		var f := 1.0 - exp(-delta * lerpf(2.4, 5.0, t))
		giro += wrapf(rumo - giro, -PI, PI) * f
		incl = lerpf(incl, repouso, f * 0.6)
	giro = wrapf(giro, -PI, PI)
	if t > 0.5:
		giro = rumo + clampf(wrapf(giro - rumo, -PI, PI), -2.2, 2.2)
	var b := base_visao()
	var alt: float = veiculo.altura if "altura" in veiculo else 1.5
	var comp: float = veiculo.comprimento if "comprimento" in veiculo else 4.2
	var centro := tv.origin + Vector3.UP * (alt * 0.7 + 0.55)
	var quer := comp * 0.6 + 2.9 + clampf(kmh / 60.0, 0.0, 1.0) * 0.8
	var livre := _livre(centro, b.z * quer, ignorar, 1)
	_dist = _amolecer(_dist, quer * livre, delta)
	_aperto = lerpf(_aperto, clampf((0.75 - livre) / 0.75, 0.0, 1.0), 1.0 - exp(-delta * 5.0))
	var subida := Vector3.UP * 2.4 * _aperto
	var fora := centro + b.z * _dist
	fora += subida * _livre(fora, subida, ignorar, 1)
	# Na 1ª pessoa a visão balança com o carro.
	var inclinacao := tv.basis * Basis(Vector3.UP, rumo).inverse()
	var olho := assento * Vector3(0, 0.70, -0.04 if moto else 0.02) + b * Vector3(0, 0.0, -0.09)
	var vista := b * Basis(Vector3.RIGHT, -0.42 * _aperto)
	global_transform = Transform3D(vista.slerp((inclinacao * b).orthonormalized(), t), fora.lerp(olho, t))
	_abrir(lerpf(64.0, 72.0, t) + clampf(kmh / 100.0, 0.0, 1.0) * 6.0, delta)


func _abrir(alvo: float, delta: float) -> void:
	fov = lerpf(fov, alvo, 1.0 - exp(-delta * 10.0))


## Aproxima na hora (não atravessa parede) e volta devagar.
func _amolecer(atual: float, alvo: float, delta: float) -> float:
	return alvo if alvo < atual else lerpf(atual, alvo, 1.0 - exp(-delta * 7.0))


## Fração livre do caminho para uma bolinha do tamanho da câmera.
func _livre(de: Vector3, caminho: Vector3, ignorar: Array[RID], mascara: int = 0b1001) -> float:
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _esfera
	q.transform.origin = de
	q.motion = caminho
	q.collision_mask = mascara
	q.exclude = ignorar
	var r := get_world_3d().direct_space_state.cast_motion(q)
	return r[0] if not r.is_empty() else 1.0


## Vira a câmera para um ponto do mundo.
func olhar_para(ponto: Vector3) -> void:
	var d := ponto - global_position
	if d.length() > 0.05:
		giro = atan2(-d.x, -d.z)
		incl = clampf(asin(d.normalized().y), LIMITE_BAIXO, LIMITE_CIMA)
