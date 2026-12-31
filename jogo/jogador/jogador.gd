extends CharacterBody3D
## Jogador: controle a pé, câmeras, roupa, gestos, interação e veículo. Contrato em docs/CONTRATOS.md. Frente do personagem = -Z.
## Peças: corpo.gd (modelo e animações), camera.gd, interacao.gd.

const Corpo := preload("res://jogador/corpo.gd")
const Camera := preload("res://jogador/camera.gd")
const Interacao := preload("res://jogador/interacao.gd")

const ANDAR := 1.6
const TROTE := 3.2
const CORRER := 5.8
const AGACHADO := 1.0
const MIRANDO := 1.4
const ACELERA := 9.0
const FREIA := 13.0
const GIRO := 10.0 ## rad/s ao virar o corpo
const PULO := 4.1
const PULO_CORRENDO := 3.8 ## salto mais baixo e comprido
const PREPARO := 0.09 ## segundos dobrando os joelhos antes do pulo parado
const DEGRAU := 0.36
const ALTURA_EM_PE := 1.78
const ALTURA_AGACHADO := 1.2
const RAIO := 0.27
const FOLEGO_BASE := 14.0 ## segundos de corrida com resistência média
const ALTURA_BANCO := 0.45 ## contato do banco nas animações sentadas
const TOQUE := 0.22 ## Shift mais curto que isto troca entre andar e trotar

## Nomes das roupas civis, na ordem de escolher_roupa().
var ROUPAS_CIVIS: Array = Corpo.ROUPAS.map(func(r: Dictionary) -> String: return r.nome)

## Alvo sob a mira de interação (nó do grupo "interativo") ou null.
var alvo_interacao: Node3D
## Veículo em que está (null a pé) e assento ("motorista", "passageiro"...).
var veiculo: Node3D
var assento := ""
var primeira_pessoa := false
var fardado := false
var roupa_civil := 0
## O Combate liga e desliga: aproxima a câmera, vira o corpo para a mira e limita a andar.
var mirando := false
var agachado := false
## Altura (m) da cama ou do banco sob o corpo em "dormir" e "supino".
var altura_apoio := 0.0
## 0–1. Acaba correndo, volta andando.
var folego := 1.0

var _corpo: Corpo
var _camera: Camera
var _interacao := Interacao.new()
var _forma: CollisionShape3D
var _capsula := CapsuleShape3D.new()
var _giro := 0.0 ## giro do corpo no mundo
var _giro_antes := 0.0
var _ag := 0.0
var _correndo := false
var _cansado := false
var _trotando := false
var _shift := 0.0
var _y_suave := 0.0
var _y_pronto := false
var _tempo_no_ar := 0.0
var _queda := 0.0
var _pulando := false ## saiu do chão por vontade própria
var _preparo := 0.0
var _gesto_fixo := ""
var _gesto_tempo := 0.0
var _acao_tempo := 0.0
var _no_lugar := 0.0 ## velocidade fingida (esteira)
var _veiculo_antes: Node3D
var _fase_antes := 0.0
var _dica_ligada := false


func _ready() -> void:
	add_to_group("jogador")
	collision_layer = 1 << 1
	collision_mask = 0b1101
	floor_max_angle = deg_to_rad(47.0)
	floor_snap_length = 0.36
	floor_stop_on_slope = true
	safe_margin = 0.01
	_capsula.radius = RAIO
	_capsula.height = ALTURA_EM_PE
	_forma = CollisionShape3D.new()
	_forma.shape = _capsula
	_forma.position.y = ALTURA_EM_PE / 2.0
	add_child(_forma)
	_corpo = Corpo.new()
	_corpo.top_level = true
	_corpo.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_corpo)
	_corpo.escrever_nome(Jogo.nome_guerra)
	_camera = Camera.new()
	add_child(_camera)
	_camera.make_current()
	_alinhar()


# ---------- entrada ----------

func _unhandled_input(ev: InputEvent) -> void:
	if not Jogo.controle_livre():
		return
	if ev is InputEventMouseMotion:
		_camera.mover_mouse((ev as InputEventMouseMotion).screen_relative)
	elif ev.is_action_pressed("alternar_camera"):
		primeira_pessoa = not primeira_pessoa
	elif ev.is_action_pressed("interagir") and veiculo == null:
		_atualizar_alvo()
		if alvo_interacao:
			alvo_interacao.interagir(self)
	elif ev.is_action_pressed("abordar"):
		_abordar()
	elif ev.is_action_pressed("agachar") and veiculo == null and _corpo.acao == "":
		if not agachado:
			agachado = true
		elif _cabe_em_pe():
			agachado = false


func _abordar() -> void:
	if Operacoes.usar_tecla_abordar():
		return
	if Abordagem.em_andamento:
		return
	var alvo := _interacao.alvo_abordagem(self, _camera, veiculo)
	if alvo:
		Abordagem.abordar(alvo)
	else:
		Interface.notificar("Ninguém na mira para abordar.")


func _atualizar_alvo() -> void:
	alvo_interacao = _interacao.procurar(self, _camera, -global_basis.z)


func _mostrar_dica() -> void:
	if veiculo != null or not Jogo.controle_livre() or _corpo.acao != "":
		alvo_interacao = null
		if _dica_ligada:
			_dica_ligada = false
			Interface.mostrar_dica("")
		return
	_atualizar_alvo()
	_dica_ligada = alvo_interacao != null
	Interface.mostrar_dica(alvo_interacao.texto_interacao(self) if alvo_interacao else "")


# ---------- física ----------

func _physics_process(delta: float) -> void:
	if veiculo != null and not is_instance_valid(veiculo):
		veiculo = null
		assento = ""
	if veiculo != _veiculo_antes:
		_trocar_veiculo()
	if Engine.get_physics_frames() % 5 == 0:
		_mostrar_dica()
	if veiculo != null:
		velocity = Vector3.ZERO
		_recuperar(delta)
		return
	if _corpo.acao == "dormir" or _corpo.acao == "supino":
		velocity = Vector3.ZERO
		return
	var livre := Jogo.controle_livre() and _corpo.acao == ""
	var e := Input.get_vector("mover_esquerda", "mover_direita", "mover_frente", "mover_tras") if livre else Vector2.ZERO
	var quer := Basis(Vector3.UP, _camera.giro) * Vector3(e.x, 0, e.y)
	var maximo := _velocidade_maxima(delta, livre, e)
	_andar(delta, quer * maximo)
	_virar(delta, quer)
	_agachar(delta)
	var no_chao := is_on_floor()
	if no_chao:
		if livre and Input.is_action_just_pressed("pular"):
			_pular()
		if not livre:
			_preparo = 0.0
		if _preparo > 0.0:
			_preparo -= delta
			if _preparo <= 0.0:
				_sair_do_chao(PULO, 0.0)
	else:
		_preparo = 0.0
		velocity.y -= 9.8 * delta * (1.25 if velocity.y < 0.0 else 1.0)
		_queda = maxf(_queda, -velocity.y)
	if no_chao:
		_subir_degrau(delta)
	move_and_slide()
	if is_on_floor():
		if not no_chao:
			_aterrissar()
		_pulando = false
		_tempo_no_ar = 0.0
	else:
		_tempo_no_ar += delta


func _velocidade_maxima(delta: float, livre: bool, e: Vector2) -> float:
	# Segurar Shift corre; um toque curto troca o passo entre andar e trotar.
	if livre and Input.is_action_pressed("correr"):
		_shift += delta
	else:
		if livre and _shift > 0.0 and _shift < TOQUE:
			_trotando = not _trotando
		_shift = 0.0
	var pode := livre and not mirando and not agachado and e.length() > 0.3 and (_camera_solta() or e.y < 0.3)
	_correndo = pode and _shift >= TOQUE and not _cansado
	if _correndo and Vector2(velocity.x, velocity.z).length() > TROTE:
		folego -= delta / (FOLEGO_BASE * Vida.fator_folego())
		Vida.registrar_corrida(delta)
		if folego <= 0.0:
			folego = 0.0
			_cansado = true
	else:
		_recuperar(delta)
	if mirando:
		return MIRANDO
	if agachado:
		return AGACHADO
	if _correndo:
		return CORRER * Vida.fator_corrida()
	return TROTE if pode and (_trotando or _shift >= TOQUE) else ANDAR


func _recuperar(delta: float) -> void:
	folego = minf(1.0, folego + delta / 11.0 * Vida.fator_recuperacao())
	if folego > 0.3:
		_cansado = false


func _andar(delta: float, alvo: Vector3) -> void:
	var h := Vector3(velocity.x, 0, velocity.z)
	var taxa := ACELERA if alvo.length() > h.length() else FREIA
	if not is_on_floor():
		taxa = 2.5
	h = h.move_toward(alvo, taxa * delta)
	velocity.x = h.x
	velocity.z = h.z


## Em 3ª pessoa solta o corpo vira para onde anda; mirando, lutando ou em 1ª pessoa, para onde se olha.
func _camera_solta() -> bool:
	return not (primeira_pessoa or mirando or _corpo.gesto in ["mirar", "mirar_fuzil", "soco", "bloquear"])


func _virar(delta: float, quer: Vector3) -> void:
	if not _camera_solta():
		if Jogo.controle_livre() and _corpo.acao == "":
			_giro = _camera.giro if primeira_pessoa else _giro + clampf(wrapf(_camera.giro - _giro, -PI, PI), -16.0 * delta, 16.0 * delta)
	elif quer.length() > 0.1:
		var falta := wrapf(atan2(-quer.x, -quer.z) - _giro, -PI, PI)
		_giro += clampf(falta * (1.0 - exp(-GIRO * delta)) * 1.2, -GIRO * delta, GIRO * delta)
	_giro = wrapf(_giro, -PI, PI)
	rotation = Vector3(0, _giro, 0)


func _agachar(delta: float) -> void:
	if agachado and _corpo.acao != "":
		agachado = false
	_ag = move_toward(_ag, 1.0 if agachado else 0.0, delta * 4.5)
	var h := lerpf(ALTURA_EM_PE, ALTURA_AGACHADO, _ag)
	if not is_equal_approx(h, _capsula.height):
		_capsula.height = h
		_forma.position.y = h / 2.0


func _cabe_em_pe() -> bool:
	return not test_move(global_transform, Vector3.UP * (ALTURA_EM_PE - _capsula.height))


func _pular() -> void:
	if agachado:
		if _cabe_em_pe():
			agachado = false
		return
	if folego < 0.08:
		return
	if _preparo > 0.0:
		return
	folego = maxf(0.0, folego - 0.06 / Vida.fator_folego())
	var rapidez := Vector2(velocity.x, velocity.z).length()
	# Correndo o impulso vem da própria passada; parado os joelhos dobram antes.
	if rapidez > 2.4:
		_sair_do_chao(PULO_CORRENDO, clampf((rapidez - 1.6) / 2.0, 0.0, 1.0))
	else:
		_preparo = PREPARO


func _sair_do_chao(forca: float, correndo: float) -> void:
	_preparo = 0.0
	_pulando = true
	velocity.y = forca
	_queda = 0.0
	_corpo.impulso = forca
	_corpo.pulo_correndo = correndo


func _aterrissar() -> void:
	if _pulando or _tempo_no_ar > 0.14:
		# Em movimento as pernas já seguem o passo: dobra pouco.
		var solto := 1.0 - 0.65 * clampf(Vector2(velocity.x, velocity.z).length() / 3.0, 0.0, 1.0)
		_corpo.aterrissar(clampf(_queda / 4.5, 0.25, 1.0) * solto)
	if _queda > 2.5:
		Audio.tocar("queda" if _queda > 6.0 else "passo_asfalto", global_position)
	if _queda > 8.5:
		levar_dano((_queda - 8.5) * 11.0, "queda", self)
	_queda = 0.0


## Sobe guia de calçada e degrau que a cápsula sozinha não venceria.
func _subir_degrau(delta: float) -> void:
	var h := Vector3(velocity.x, 0, velocity.z)
	if h.length() < 0.15:
		return
	var dir := h.normalized()
	var passo := dir * maxf(h.length() * delta, 0.03)
	if not test_move(global_transform, passo):
		return
	# Tem piso firme logo à frente, um pouco mais alto?
	var de := global_position + dir * (RAIO + 0.10) + Vector3.UP * (DEGRAU + 0.05)
	var r := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(de, de + Vector3.DOWN * (DEGRAU + 0.02), collision_mask & ~0b100, [get_rid()]))
	if r.is_empty() or (r.normal as Vector3).y < 0.7:
		return
	var sobe: float = r.position.y - global_position.y
	if sobe < 0.02 or sobe > DEGRAU:
		return
	var t := global_transform
	if test_move(t, Vector3.UP * (sobe + 0.02)):
		return
	t.origin.y += sobe + 0.02
	if test_move(t, passo):
		return
	global_position = t.origin + passo


# ---------- quadro a quadro ----------

func _process(delta: float) -> void:
	_contar_gestos(delta)
	if veiculo != null and is_instance_valid(veiculo):
		_processar_veiculo(delta)
		return
	var t := get_global_transform_interpolated()
	# Degrau e guia não dão tranco na câmera.
	if not _y_pronto or absf(t.origin.y - _y_suave) > 0.7:
		_y_suave = t.origin.y
		_y_pronto = true
	_y_suave = lerpf(_y_suave, t.origin.y, 1.0 - exp(-delta * (14.0 if is_on_floor() else 40.0)))
	var pe := Vector3(t.origin.x, _y_suave, t.origin.z)
	var deitado: bool = _corpo.acao in ["dormir", "supino"]
	var giro := _camera.giro if primeira_pessoa and Jogo.controle_livre() and _corpo.acao == "" else t.basis.get_euler().y
	_corpo.global_transform = Transform3D(Basis(Vector3.UP, giro), pe + Vector3.UP * (altura_apoio if deitado else 0.0))
	var v := Vector2(velocity.x, velocity.z).rotated(giro)
	v = Vector2(v.x, -v.y)
	# Virar parado em cima dos pés pede passinhos de lado.
	var vira := clampf(wrapf(giro - _giro_antes, -PI, PI) / maxf(delta, 0.001), -4.0, 4.0)
	_giro_antes = giro
	if not _camera_solta() and v.length() < 0.3 and absf(vira) > 0.7:
		v.x = -vira * 0.22
	_corpo.velocidade = Vector2(0, _no_lugar) if _no_lugar > 0.0 else v
	_corpo.agachado = _ag
	_corpo.no_ar = _pulando or _tempo_no_ar > 0.14
	_corpo.subida = velocity.y
	_corpo.preparando = _preparo > 0.0
	if not _corpo.no_ar and not _corpo.preparando:
		_corpo.pulo_correndo = clampf((v.length() - 1.6) / 2.0, 0.0, 1.0)
	var estado := {"primeira": primeira_pessoa and _corpo.acao == "", "mirando": mirando, "correndo": _correndo, "agachado": _ag,
		"fase": _corpo.fase, "rapidez": v.length()}
	_camera.atualizar(delta, pe, estado, [get_rid()])
	_corpo.esconder_cabeca(_camera.primeira > 0.55 or _camera.global_position.distance_to(pe + Vector3.UP * lerpf(1.62, 1.2, _ag)) < 0.42)
	_ajustar_olhar(estado, pe)
	_som_dos_passos(pe)


## Diz ao corpo para onde a cabeça e a arma apontam.
func _ajustar_olhar(estado: Dictionary, pe: Vector3) -> void:
	var a := _corpo.ajuste
	var esq := _corpo.esqueleto.global_transform
	var visao := _camera.base_visao() if mirando else Basis(Vector3.UP, _corpo.global_rotation.y)
	a.olhos_da_camera = _camera.primeira > 0.5
	a.olhos = esq.affine_inverse() * Transform3D(visao, _camera.olhos(pe, estado))
	var solta := _corpo.acao == "" and _corpo.gesto == "" and _camera.primeira < 0.5
	a.peso_cabeca = lerpf(a.peso_cabeca, 0.75 if solta else 0.0, 0.1)
	var rel := wrapf(_camera.giro - _corpo.global_rotation.y, -PI, PI)
	# Câmera olhando para a frente do rosto: não torce o pescoço para trás.
	var quer := rel if absf(rel) < 2.0 else 0.0
	a.cabeca_giro = lerpf(a.cabeca_giro, quer, 0.12)
	a.cabeca_incl = lerpf(a.cabeca_incl, _camera.incl if absf(rel) < 2.0 else 0.0, 0.12)


func _som_dos_passos(pe: Vector3) -> void:
	var f := _corpo.fase
	if is_on_floor() and _no_lugar <= 0.0 and Vector2(velocity.x, velocity.z).length() > 0.4 and _corpo.acao == "":
		if f < _fase_antes or (_fase_antes < 0.5 and f >= 0.5):
			Audio.passo(_chao(), pe, -8.0 if agachado else (0.0 if _correndo else -4.0))
	_fase_antes = f


func _chao() -> String:
	if Mundo.em_interior():
		return "piso"
	var r := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.3, global_position + Vector3.DOWN * 0.3, 1, [get_rid()]))
	return String(r.collider.get_meta("chao", "asfalto")) if r else "asfalto"


# ---------- veículo ----------

func _trocar_veiculo() -> void:
	_veiculo_antes = veiculo
	_pulando = false
	_preparo = 0.0
	agachado = false
	mirando = false
	_ag = 0.0
	if veiculo == null:
		_corpo.fazer_acao("")
		_corpo.ajuste.maos = []
		_corpo.ajuste.pes = []
		_giro = global_rotation.y
		_alinhar()
		return
	_soltar_gestos()
	var moto: bool = veiculo.has_method("eh_moto") and veiculo.eh_moto()
	var guia := assento == "motorista"
	_corpo.fazer_acao(("pilotar" if guia else "garupa") if moto else ("dirigir" if guia else "sentar"))
	if guia and veiculo.has_method("pegas"):
		_corpo.ajuste.maos = veiculo.pegas()
	if guia and moto and veiculo.has_method("pedais"):
		_corpo.ajuste.pes = veiculo.pedais()


func _processar_veiculo(delta: float) -> void:
	var t := get_global_transform_interpolated()
	_corpo.global_transform = t * Transform3D(Basis.IDENTITY, Vector3(0, -ALTURA_BANCO, 0))
	_corpo.velocidade = Vector2.ZERO
	_corpo.agachado = 0.0
	_corpo.no_ar = false
	_corpo.ajuste.peso_cabeca = 0.0
	_y_pronto = false
	var fora: Array[RID] = [get_rid()]
	if veiculo is CollisionObject3D:
		fora.append((veiculo as CollisionObject3D).get_rid())
	_camera.atualizar_veiculo(delta, veiculo, t, primeira_pessoa, fora)
	_corpo.esconder_cabeca(_camera.primeira > 0.55)


# ---------- gestos ----------

func _contar_gestos(delta: float) -> void:
	if _gesto_tempo > 0.0:
		_gesto_tempo -= delta
		if _gesto_tempo <= 0.0:
			_corpo.fazer_gesto(_gesto_fixo)
	if _acao_tempo > 0.0:
		_acao_tempo -= delta
		if _acao_tempo <= 0.0 and veiculo == null:
			_corpo.fazer_acao("")


func _soltar_gestos() -> void:
	_gesto_fixo = ""
	_gesto_tempo = 0.0
	_acao_tempo = 0.0
	_no_lugar = 0.0
	_corpo.fazer_gesto("")


# ---------- contrato ----------

## Move sem interpolar (portas, camas, carregar save).
func teleportar(t: Transform3D) -> void:
	global_transform = Transform3D(Basis(Vector3.UP, t.basis.get_euler().y), t.origin)
	velocity = Vector3.ZERO
	_queda = 0.0
	_pulando = false
	_preparo = 0.0
	reset_physics_interpolation()
	_giro = rotation.y
	_alinhar()


func _alinhar() -> void:
	_y_pronto = false
	_giro = rotation.y
	_giro_antes = _giro
	if _camera:
		_camera.giro = _giro
		_camera.incl = -0.08


## Vira corpo e câmera para um ponto do mundo.
func virar_para(ponto: Vector3) -> void:
	var d := ponto - global_position
	if Vector2(d.x, d.z).length() > 0.05:
		_giro = atan2(-d.x, -d.z)
		rotation = Vector3(0, _giro, 0)
		_camera.olhar_para(ponto)


## Troca a roupa do modelo. true = farda, false = roupa civil.
func vestir(farda: bool) -> void:
	fardado = farda
	_corpo.vestir(farda, roupa_civil)
	if farda:
		_corpo.escrever_nome(Jogo.nome_guerra)
	Eventos.farda_mudou.emit(farda)


## Roupa civil do guarda-roupa: índice de ROUPAS_CIVIS. Veste à paisana.
func escolher_roupa(indice: int) -> void:
	roupa_civil = clampi(indice, 0, ROUPAS_CIVIS.size() - 1)
	vestir(false)


## Toca animação por nome lógico; "parado" volta ao normal. duracao 0 = segura até trocar.
## Tronco (dá para andar): mirar, mirar_fuzil, arma_baixa, fuzil_baixo, sacar, recarregar, soco, bloquear, algemar, radio.
## Corpo inteiro: imobilizar, sentar, dirigir, pilotar, garupa, dormir, caido, supino, agachamento. No lugar: andar, trotar, correr.
func animar(nome: String, duracao: float = 0.0) -> void:
	if nome == "parado":
		_soltar_gestos()
		if veiculo == null:
			_corpo.fazer_acao("")
	elif Corpo.GESTOS.has(nome):
		if veiculo != null and nome != "radio":
			return
		if veiculo == null and _acao_tempo <= 0.0:
			_corpo.fazer_acao("")
		_corpo.fazer_gesto(nome, duracao)
		_gesto_tempo = duracao
		if duracao <= 0.0:
			_gesto_fixo = nome
	elif Corpo.ACOES.has(nome):
		if veiculo != null:
			return
		_soltar_gestos()
		_corpo.fazer_acao(nome)
		_acao_tempo = duracao
	elif nome in ["andar", "trotar", "correr"]:
		_corpo.fazer_acao("")
		_corpo.fazer_gesto("")
		_no_lugar = {"andar": ANDAR, "trotar": TROTE, "correr": 3.6}[nome]
	else:
		push_error("Jogador.animar: não existe \"%s\"" % nome)


## Marcador na mão direita, onde o combate pendura a arma. -Z = cano, +Y = cima.
func ponto_mao() -> Node3D:
	return _corpo.ponto_mao()


## Raio da câmera: {"origem": Vector3, "direcao": Vector3}. Usado para mirar e abordar.
func mira() -> Dictionary:
	return {"origem": _camera.global_position, "direcao": -_camera.global_basis.z}


## Tranco na câmera, em radianos. Quem chama devolve com valor negativo.
func recuo(vertical: float, lateral: float) -> void:
	_camera.recuo(vertical, lateral)


## Dano vindo de npc/veículo/queda. Quem decide consequência é o Combate.
func levar_dano(qtd: float, tipo: String, autor: Node) -> void:
	Combate.ferir_jogador(qtd, tipo, autor)


func exportar() -> Dictionary:
	var o := global_position
	return {"pos": [o.x, o.y, o.z], "giro": global_rotation.y, "fardado": fardado, "roupa_civil": roupa_civil, "primeira_pessoa": primeira_pessoa, "folego": folego}


func importar(d: Dictionary) -> void:
	if d.is_empty():
		return
	teleportar(Transform3D(Basis(Vector3.UP, float(d.giro)), Dados.vetor(d.pos)))
	primeira_pessoa = d.primeira_pessoa
	roupa_civil = int(d.get("roupa_civil", 0))
	folego = float(d.get("folego", 1.0))
	vestir(d.fardado)
