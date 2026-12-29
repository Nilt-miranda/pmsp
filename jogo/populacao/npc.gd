extends CharacterBody3D
## Uma pessoa. Contrato em populacao.gd. Frente = -Z, origem no chão.
##
## Estados: "parado","andando","seguindo","abordado","rendido","algemado","fugindo","agredindo","caido","morto".
## Com dono, só faz o que mandam. Sem dono, é pedestre: passeia e reage sozinho.

signal chegou()
signal caiu()
signal rendeu()
signal estado_mudou(novo: String)
signal escapou() ## fugiu para longe de quem perseguia

const Corpo := preload("res://populacao/corpo.gd")
const PASSO := 1.35
const CORRIDA := 4.7
const GRAVIDADE := 9.8
const FORA_DE_ACAO := ["caido", "morto"]

var ficha := {}
var estado := "parado"
var saude := 100.0
var algemado := false
var dono := ""
## Preenchidos pelo `veiculos`; com veículo, quem move o corpo é ele.
var veiculo: Node3D: set = _definir_veiculo
var assento := ""
## Quem está sendo seguido ou agredido.
var alvo: Node3D
var corpo: Corpo

var _rota := PackedVector3Array()
var _passo_rota := 0
var _correndo := false
var _pose := "" ## animação pedida por animar(), vale enquanto estiver parado
var _olhar: Variant = null
var _ameaca: Variant = null ## Node3D ou Vector3 de quem foge
var _folego := 20.0
var _tentativas := 0
var _teimosia := randf()
var _t_pensar := randf() * 0.3
var _t_golpe := 0.0
var _t_acuado := 0.0
var _t_preso := 0.0
var _pos_preso := Vector3.ZERO
var _lutando := false


func preparar(f: Dictionary) -> void:
	ficha = f
	add_to_group("npc")
	collision_layer = 1 << 2
	collision_mask = 0b1001
	floor_snap_length = 0.3
	var c := CollisionShape3D.new()
	c.shape = CapsuleShape3D.new()
	c.shape.radius = 0.28
	c.shape.height = 1.76 * f.aparencia.altura
	c.position.y = c.shape.height / 2.0
	add_child(c)
	corpo = Corpo.new()
	add_child(corpo)
	corpo.montar(f)
	_folego = clampf(24.0 - f.idade * 0.18 + randf_range(-3, 6) - f.embriaguez * 9.0, 4.0, 28.0)


# --- Ordens ---------------------------------------------------------------

func ir_para(pos: Vector3, correndo := false) -> void:
	if estado in FORA_DE_ACAO or veiculo:
		return
	if estado in ["parado", "andando", "seguindo", "abordado", "rendido"]:
		_mudar("algemado" if algemado else "andando")
	alvo = null if estado != "agredindo" else alvo
	_pose = ""
	_tracar(pos, correndo)


func seguir(quem: Node3D) -> void:
	if estado in FORA_DE_ACAO:
		return
	alvo = quem
	_pose = ""
	_mudar("seguindo")


func parar() -> void:
	_rota.clear()
	if estado in FORA_DE_ACAO or estado == "agredindo":
		return # em luta, para no lugar sem desistir; quem encerra é render/soltar/fugir_de
	alvo = null
	if estado != "rendido" and estado != "abordado":
		_mudar("algemado" if algemado else "parado")


func olhar_para(pos: Vector3) -> void:
	_olhar = pos


## Ordem de parada. Devolve "obedeceu","ignorou","fugiu","reagiu" e já executa a reação.
func mandar_parar(autor: Node3D) -> String:
	if estado in FORA_DE_ACAO or algemado or estado in ["rendido", "abordado"]:
		return "obedeceu"
	var r: String = ficha.get("reacao_forcada", "")
	if r == "":
		r = _decidir(autor)
	_tentativas += 1
	match r:
		"obedeceu":
			_rota.clear()
			alvo = null
			_olhar = autor.global_position
			_mudar("abordado")
		"fugiu":
			fugir_de(autor)
		"reagiu":
			agredir(autor)
		_:
			_olhar = autor.global_position if estado == "parado" else null
	return r


func _decidir(autor: Node3D) -> String:
	var t: String = ficha.temperamento
	var ruim: float = 1.0 - ficha.cooperacao / 100.0
	var bebida: float = ficha.embriaguez
	var reagir: float = {"agressivo": 0.2, "folgado": 0.05, "nervoso": 0.03}.get(t, 0.004) + bebida * 0.1
	var ignorar: float = {"folgado": 0.4, "agressivo": 0.25, "nervoso": 0.08}.get(t, 0.04) + bebida * 0.3
	var fugir: float = {"nervoso": 0.06, "assustado": 0.06}.get(t, 0.015)
	if ficha.procurado:
		fugir += 0.4
		reagir *= 1.6
	if ficha.armado != "" and ficha.papel != "policial":
		fugir += 0.2
		reagir *= 1.8
	if ficha.itens.any(func(i): return i in Populacao.Fichas.ILICITOS):
		fugir += 0.14
	fugir *= 1.0 - bebida * 0.6
	if ficha.idade > 55:
		fugir *= 0.15
		reagir *= 0.4
	var firmeza := 0.0
	if autor == Jogo.jogador and autor != null:
		if autor.fardado:
			firmeza = Vida.atributo("comunicacao") * 0.004 + Vida.atributo("controle_emocional") * 0.002
			reagir *= 1.15 - Vida.atributo("forca") * 0.004 - Vida.atributo("defesa_pessoal") * 0.002
			if Vida.estresse > 60.0:
				firmeza += 0.12 # fala grossa: o folgado não cresce
		else:
			ignorar += 0.35 # à paisana, ninguém é obrigado a saber que é polícia
		if Combate.arma_atual != "":
			firmeza += 0.25
			fugir += 0.05
	elif autor and autor.is_in_group("npc") and autor.ficha.papel == "policial":
		firmeza = 0.2
	# Insistir cansa quem ignora, mas não muda quem já decidiu fugir ou brigar.
	ignorar *= (1.0 - firmeza) * pow(0.6, _tentativas) * (0.6 + ruim)
	reagir *= (1.0 - firmeza * 0.6) * (0.5 + ruim)
	var r := randf() * 0.5 + _teimosia * 0.5
	if r > 1.0 - reagir:
		return "reagiu"
	if r > 1.0 - reagir - fugir:
		return "fugiu"
	if r > 1.0 - reagir - fugir - ignorar:
		return "ignorou"
	return "obedeceu"


func render() -> void:
	if estado in FORA_DE_ACAO or algemado or estado == "rendido":
		return
	_rota.clear()
	alvo = null
	_pose = "rendido"
	_mudar("rendido")
	rendeu.emit()


## `de` pode ser Vector3 ou o nó de quem persegue.
func fugir_de(de: Variant) -> void:
	if estado in FORA_DE_ACAO or algemado or veiculo:
		return
	_ameaca = de
	alvo = null
	_pose = ""
	_t_acuado = 0.0
	_mudar("fugindo")
	_rota = Populacao.rota_fuga(global_position, _pos_ameaca())
	_passo_rota = 0
	_correndo = true


func agredir(quem: Node3D) -> void:
	if estado in FORA_DE_ACAO or algemado or veiculo or quem == null:
		return
	alvo = quem
	_rota.clear()
	_pose = ""
	_mudar("agredindo")
	if ficha.armado != "" and Combate.has_method("assumir_npc"):
		Combate.call("assumir_npc", self, quem)


func algemar() -> void:
	if estado == "morto" or algemado:
		return
	algemado = true
	alvo = null
	_rota.clear()
	_pose = "algemado"
	_mudar("algemado")


## Tira a algema e encerra a abordagem: a pessoa volta a cuidar da vida.
func soltar() -> void:
	algemado = false
	_tentativas = 0
	_olhar = null
	_pose = ""
	if estado in FORA_DE_ACAO:
		return
	alvo = null
	_rota.clear()
	_mudar("parado")


## Desmaiado (não morto) volta a ficar em pé.
func levantar() -> void:
	if estado != "caido":
		return
	saude = maxf(saude, 25.0)
	collision_layer = 1 << 2
	_pose = ""
	_mudar("algemado" if algemado else "parado")


## qtd já vem multiplicada pela parte do corpo. Só "tiro", "faca" e "atropelamento" matam; o resto derruba.
func levar_dano(qtd: float, tipo: String, autor: Node, parte := "tronco") -> void:
	if estado == "morto" or qtd <= 0.0:
		return
	var contexto := {"tipo": tipo, "parte": parte, "dano": qtd, "estado": estado, "armado": ficha.armado, "algemado": algemado}
	if Combate.has_method("contexto_dano"):
		contexto.merge(Combate.call("contexto_dano", self, tipo, autor), true)
	var letal := tipo in ["tiro", "faca", "atropelamento"]
	saude = maxf(0.0, saude - qtd)
	Eventos.npc_ferido.emit(self, autor, contexto)
	if saude <= 0.0:
		_cair("morto" if letal else "caido")
		if letal:
			Eventos.npc_morto.emit(self, autor, contexto)
		return
	if estado == "caido" or algemado or estado == "rendido" or veiculo:
		return
	if letal and saude < 35.0:
		_cair("caido")
	elif dono == "" and estado != "agredindo" and autor is Node3D:
		# Pedestre atingido revida ou corre; quem tem dono espera a ordem dele.
		if ficha.temperamento == "agressivo" and tipo == "soco":
			agredir(autor)
		else:
			fugir_de(autor)


func _cair(novo: String) -> void:
	_rota.clear()
	alvo = null
	_pose = "caido"
	velocity = Vector3.ZERO
	_mudar(novo)
	caiu.emit()


func falar(texto: String, segundos := 3.0) -> void:
	if estado in FORA_DE_ACAO:
		return
	var j := Jogo.jogador
	if j and j.global_position.distance_to(global_position) < 18.0:
		Interface.legenda(ficha.get("nome_guerra", ficha.nome.get_slice(" ", 0)), texto, segundos)
	if estado in ["parado", "abordado"] and _pose == "":
		_pose = "conversar"
		get_tree().create_timer(segundos).timeout.connect(_parar_de_falar)


func _parar_de_falar() -> void:
	if _pose == "conversar":
		_pose = ""


## Pose ou gesto enquanto estiver parado. "parado" ou "" desfaz.
func animar(nome: String) -> void:
	_pose = "" if nome == "parado" else nome


func ponto_mao() -> Node3D:
	return corpo.ponto_mao()


# --- Movimento e decisão --------------------------------------------------

func _physics_process(delta: float) -> void:
	if veiculo:
		return
	_t_pensar -= delta
	_t_golpe -= delta
	if _t_pensar <= 0.0:
		_pensar(0.2 - _t_pensar)
		_t_pensar = 0.2
	var v := _direcao_rota() * _velocidade()
	if v.length_squared() < 0.01 and velocity.length_squared() < 0.01 and is_on_floor():
		_virar(delta, Vector3.ZERO)
	else:
		var h := Vector3(velocity.x, 0, velocity.z).lerp(v, minf(1.0, delta * 9.0))
		velocity = Vector3(h.x, velocity.y - GRAVIDADE * delta, h.z)
		move_and_slide()
		_virar(delta, v)
	_animar_corpo()


func _direcao_rota() -> Vector3:
	while _passo_rota < _rota.size():
		var d := _rota[_passo_rota] - global_position
		d.y = 0.0
		if d.length_squared() > 0.09:
			return d.normalized()
		_passo_rota += 1
		if _passo_rota >= _rota.size():
			_rota.clear()
			_ao_chegar()
			return Vector3.ZERO
	return Vector3.ZERO


func _velocidade() -> float:
	if _rota.is_empty():
		return 0.0
	if algemado:
		return PASSO * 0.9
	var v := PASSO
	if estado == "fugindo":
		v = CORRIDA if _folego > 0.0 else 2.1
	elif _correndo:
		v = CORRIDA * 0.85
	return v * (1.0 - ficha.embriaguez * 0.35) * (0.8 if ficha.idade > 62 else 1.0)


func _virar(delta: float, v: Vector3) -> void:
	var d := v
	if d == Vector3.ZERO:
		if alvo and is_instance_valid(alvo):
			d = alvo.global_position - global_position
		elif _olhar != null:
			d = _olhar - global_position
	d.y = 0.0
	if d.length_squared() > 0.01:
		rotation.y = lerp_angle(rotation.y, atan2(-d.x, -d.z), minf(1.0, delta * 7.0))


func _animar_corpo() -> void:
	if estado in FORA_DE_ACAO:
		corpo.tocar("caido")
		return
	var v := Vector2(velocity.x, velocity.z).length()
	if v > 2.4:
		corpo.tocar("correr", v)
	elif v > 0.15:
		corpo.tocar("andar_algemado" if algemado else "andar", v)
	else:
		corpo.tocar(_pose if _pose != "" else ("algemado" if algemado else "parado"))


func _pensar(passou: float) -> void:
	if alvo != null and not is_instance_valid(alvo):
		alvo = null
		if estado in ["seguindo", "agredindo"]:
			_rota.clear()
			_mudar("algemado" if algemado else "parado")
	match estado:
		"seguindo":
			var d := global_position.distance_to(alvo.global_position)
			if d > 2.2:
				_tracar(alvo.global_position, d > 5.0)
			elif d < 1.7:
				_rota.clear()
		"fugindo":
			_pensar_fuga(passou)
		"agredindo":
			_pensar_agressao()
	_destravar(passou)


func _pos_ameaca() -> Vector3:
	return _ameaca if _ameaca is Vector3 else (_ameaca.global_position if is_instance_valid(_ameaca) else global_position + Vector3(0, 0, 1))


func _pensar_fuga(passou: float) -> void:
	_folego -= passou
	var d := global_position.distance_to(_pos_ameaca())
	if d > (45.0 if _ameaca is Vector3 else 75.0) or (_ameaca is Object and not is_instance_valid(_ameaca)):
		_rota.clear()
		_ameaca = null
		_folego = maxf(_folego, 8.0)
		_mudar("parado")
		escapou.emit()
		return
	if _rota.is_empty():
		_rota = Populacao.rota_fuga(global_position, _pos_ameaca())
		_passo_rota = 0
	# Cansado e com alguém na cola: entrega-se ou encara.
	_t_acuado = _t_acuado + passou if _folego <= 0.0 and _ameaca is Node3D and d < 5.0 else 0.0
	if _t_acuado > 1.2:
		if ficha.temperamento == "agressivo" and randf() < 0.4:
			agredir(_ameaca)
		else:
			render()


func _pensar_agressao() -> void:
	if Combate.has_method("npc_controlado") and Combate.call("npc_controlado", self):
		return
	if alvo.is_in_group("npc") and alvo.estado in FORA_DE_ACAO:
		_rota.clear()
		_mudar("parado")
		return
	var d := global_position.distance_to(alvo.global_position)
	if d > 1.3:
		_tracar(alvo.global_position, true)
		return
	_rota.clear()
	if alvo == Jogo.jogador:
		if not _lutando:
			_lutar_com_jogador()
	elif _t_golpe <= 0.0:
		_t_golpe = randf_range(0.9, 1.5)
		corpo.tocar("soco")
		if alvo.has_method("levar_dano") and randf() < 0.65:
			alvo.levar_dano(randf_range(5, 11), "soco", self)


func _lutar_com_jogador() -> void:
	_lutando = true
	var r: String = await Combate.lutar(self)
	if not is_inside_tree():
		return
	_lutando = false
	if estado != "agredindo":
		return
	match r:
		"venceu":
			render()
		"perdeu", "fugiu":
			fugir_de(Jogo.jogador if Jogo.jogador else global_position)


## Contorna obstáculo quando a rota não rende.
func _destravar(passou: float) -> void:
	if _rota.is_empty():
		_t_preso = 0.0
		_pos_preso = global_position
		return
	_t_preso += passou
	if global_position.distance_to(_pos_preso) > 0.5:
		_t_preso = 0.0
		_pos_preso = global_position
	elif _t_preso > 1.2:
		_t_preso = 0.0
		var d := _direcao_rota()
		if d == Vector3.ZERO:
			return
		var lado := d.cross(Vector3.UP) * (1.6 if randf() < 0.5 else -1.6)
		_rota.insert(_passo_rota, global_position + lado - d * 0.3)


func _tracar(pos: Vector3, correndo: bool) -> void:
	_correndo = correndo
	_rota = Populacao.caminho(global_position, pos)
	_passo_rota = 0


func _ao_chegar() -> void:
	if estado == "andando":
		_mudar("parado")
	if estado != "fugindo" and estado != "seguindo" and estado != "agredindo":
		chegou.emit()


func _mudar(novo: String) -> void:
	if estado == novo:
		return
	estado = novo
	estado_mudou.emit(novo)


func _definir_veiculo(v: Node3D) -> void:
	veiculo = v
	_rota.clear()
	velocity = Vector3.ZERO
	# A origem no banco é o quadril; em pé, é o chão.
	if corpo:
		corpo.position.y = -0.95 * corpo.scale.y if v else 0.0
