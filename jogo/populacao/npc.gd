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
signal desistiu() ## chamou e ninguém veio (acabou o tempo, fugiu ou caiu); quem é atendido não desiste
signal assustou(origem: Vector3) ## ouviu tiro (só avisa quem tem dono; o resto reage sozinho)

const Corpo := preload("res://populacao/corpo.gd")
const PASSO := 1.35
const CORRIDA := 4.7
const GRAVIDADE := 9.8
const FORA_DE_ACAO := ["caido", "morto"]
## Poses de quem não pode simplesmente dar um passo para o lado.
const POSES_FIXAS := ["ajoelhado", "sentar_chao", "refem", "imobilizado", "imobilizar", "algemar", "revistado", "dormir", "caido", "mirar", "atirar", "bloquear", "sentar"]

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
## Distância que mantém de quem segue e lado em que fica (-1 esquerda, 1 direita, 0 atrás).
var distancia_seguir := 2.2
var lado_seguir := 0.0
var corpo: Corpo
## Quanto o corpo fica para trás do próprio eixo enquanto sentado: o assento é sólido e quem colide fica na frente dele.
var recuo_sentado := 0.0
## Trabalha parado num lugar apertado (guarita, balcão): não sai para dar passagem a carro.
var plantado := false

var _rota := PackedVector3Array()
var _passo_rota := 0
var _correndo := false
var _ritmo := 0.0 ## m/s de correr_ate(); 0 = o passo de sempre
var _gesto := "" ## toca por cima do andar
var _t_gesto := 0.0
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
var _destino := Vector3.INF
var _sair_para := Vector3.INF ## saindo da frente de um carro; o estado e a rota ficam como estavam
var _t_sair := 0.0
var _cedeu_para: Node3D ## carro que está deixando passar
var _t_ceder := 0.0 ## quanto ainda espera por ele
var _t_cruzar := 0.0 ## esperou e o carro não foi: atravessa na frente dele parado
# Chamando alguém com o braço
var _chamando := false
var _chamado: Node3D
var _t_chamar := 0.0
var _fala_chamar := ""
var _t_gritar := 0.0
var _na_beira := false
var _beira := Vector3.INF ## onde vai ficar para chamar
var _t_beira := 0.0
# Confusão que está vendo
var _foco := Vector3.INF
var _t_foco := 0.0
var _apontando := false
# Passeio pelas calçadas
var _passeio := false
var _no := -1
var _no_antes := -1
var _faixa_lado := randf_range(0.2, 0.55) ## cada um anda a uma distância do meio da calçada, sempre à direita
var _pausa := 0.0 ## segundos parado por vontade própria
var _t_pressa := 0.0
var _t_reparo := 0.0
var _t_ocioso := 0.0
var _desvio := 0.0
var _freio := 1.0
var _no_celular := randf() < 0.14
var _viu_policia := false
var _distancia := 0.0 ## até o jogador; define o cuidado com a física
var _som_passo := 0.0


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
	parar_de_chamar()
	_passeio = false
	_destino = Vector3.INF
	if estado in ["parado", "andando", "seguindo", "abordado", "rendido"]:
		_mudar("algemado" if algemado else "andando")
	alvo = null if estado != "agredindo" else alvo
	_pose = ""
	_tracar(pos, correndo)


## Trajeto já pronto, sem procurar caminho: para quem conhece o lugar por dentro. Emite chegou() no último ponto.
func ir_por(pontos: PackedVector3Array, correndo := false) -> void:
	if estado not in ["parado", "andando"] or veiculo or pontos.is_empty():
		return
	parar_de_chamar()
	_passeio = false
	_pose = ""
	_mudar("andando")
	_correndo = correndo
	_ritmo = 0.0
	_destino = pontos[-1]
	_rota = pontos.duplicate()
	_passo_rota = 0


## Linha reta, em chão que quem manda já sabe que é livre (a quadra), a `ritmo` m/s.
func correr_ate(pos: Vector3, ritmo: float) -> void:
	ir_por(PackedVector3Array([pos]))
	_ritmo = ritmo


## Gesto curto que aparece mesmo andando.
func gesto(nome: String, segundos: float) -> void:
	_gesto = nome
	_t_gesto = segundos
	corpo.repetir(nome)


func seguir(quem: Node3D) -> void:
	if estado in FORA_DE_ACAO:
		return
	alvo = quem
	_pose = ""
	_passeio = false
	_destino = Vector3.INF
	# Colega de farda nunca tranca o jogador numa porta nem contra a viatura.
	if quem == Jogo.jogador and ficha.papel == "policial":
		add_collision_exception_with(quem)
		(quem as CharacterBody3D).add_collision_exception_with(self)
	_mudar("seguindo")


## Fica na calçada, de frente para o alvo, acenando com os dois braços no alto. Quem atender chama parar_de_chamar();
## se acabar o tempo, solta desistiu(). A fala aparece quando o jogador passa a menos de 45 m.
func chamar(quem: Node3D, fala: String, segundos: float) -> void:
	if estado not in ["parado", "andando"] or algemado or veiculo or quem == null:
		return
	_passeio = false
	_pausa = 0.0
	_rota.clear()
	_foco = Vector3.INF
	alvo = null
	_mudar("parado")
	_chamando = true
	_chamado = quem
	_fala_chamar = fala
	_t_chamar = segundos
	_t_gritar = 0.0
	_na_beira = false
	_beira = Vector3.INF
	_t_beira = 6.0
	_pose = "chamar"
	_olhar = quem.global_position


func parar_de_chamar() -> void:
	if not _chamando:
		return
	_chamando = false
	_chamado = null
	_t_ocioso = 4.0
	if _pose == "chamar":
		_pose = ""


func chamando() -> bool:
	return _chamando


func parar() -> void:
	parar_de_chamar()
	_rota.clear()
	_passeio = false
	_t_ocioso = 4.0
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
			_passeio = false
			_t_ocioso = 25.0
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
	_passeio = false
	alvo = null
	_pose = "rendido"
	_mudar("rendido")
	rendeu.emit()


## `de` pode ser Vector3 ou o nó de quem persegue.
func fugir_de(de: Variant) -> void:
	if estado in FORA_DE_ACAO or algemado or veiculo:
		return
	_ameaca = de
	_passeio = false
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
	_passeio = false
	_destino = Vector3.INF
	_rota.clear()
	_pose = ""
	_mudar("agredindo")
	if ficha.armado != "" and Combate.has_method("assumir_npc"):
		Combate.call("assumir_npc", self, quem)


func algemar() -> void:
	if estado == "morto" or algemado:
		return
	algemado = true
	_passeio = false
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
	_t_ocioso = 1.5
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
	_passeio = false
	_t_ocioso = 25.0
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
		Interface.legenda(_como_aparece(), texto, segundos)
	if estado in ["parado", "abordado"] and _pose == "":
		_pose = "conversar"
		get_tree().create_timer(segundos).timeout.connect(_parar_de_falar)


## Nome na legenda. De quem ainda não se identificou, a `abordagem` grava "rotulo"; de quem só passa, não se sabe o nome.
func _como_aparece() -> String:
	if ficha.has("rotulo"):
		return ficha.rotulo
	if (_passeio or _chamando) and ficha.papel != "policial" and not ficha.conhece_jogador:
		return "Mulher" if ficha.genero == "f" else "Homem"
	return ficha.get("nome_guerra", ficha.nome.get_slice(" ", 0))


func _parar_de_falar() -> void:
	if _pose == "conversar":
		_pose = ""


## Pose ou gesto enquanto estiver parado. "parado" ou "" desfaz.
func animar(nome: String) -> void:
	_pose = "" if nome == "parado" else nome
	if _pose != "" and corpo.atual == _pose:
		corpo.repetir(_pose)


func ponto_mao() -> Node3D:
	return corpo.ponto_mao()


# --- Movimento e decisão --------------------------------------------------

func _physics_process(delta: float) -> void:
	if veiculo:
		corpo.tocar(_pose if _pose != "" else "sentar")
		return
	_t_pensar -= delta
	_t_golpe -= delta
	if _t_pensar <= 0.0:
		var ritmo := 0.2 if _distancia < 30.0 or not _passeio else 0.5
		_pensar(ritmo - _t_pensar)
		_t_pensar = ritmo
	if _t_sair > 0.0:
		_passo_de_saida(delta)
		return
	var v := _direcao_rota() * _velocidade() if _t_ceder <= 0.0 else Vector3.ZERO
	if _passeio:
		_passo_de_passeio(delta, v)
	elif v.length_squared() < 0.01 and velocity.length_squared() < 0.01 and is_on_floor():
		_virar(delta, Vector3.ZERO)
	else:
		var h := Vector3(velocity.x, 0, velocity.z).lerp(v, minf(1.0, delta * 9.0))
		velocity = Vector3(h.x, velocity.y - GRAVIDADE * delta, h.z)
		move_and_slide()
		_virar(delta, v)
	_animar_corpo()


func _passo_de_saida(delta: float) -> void:
	_t_sair -= delta
	var d := (_sair_para - global_position).slide(Vector3.UP)
	if d.length_squared() < 0.04:
		_t_sair = 0.0
	var v := d.normalized() * 2.6 * (0.7 if ficha.idade > 62 or algemado else 1.0)
	velocity = Vector3(v.x, velocity.y - GRAVIDADE * delta, v.z)
	move_and_slide()
	_virar(delta, v)
	_animar_corpo()


## Na calçada conhecida não é preciso colisão: anda sobre a linha, desviando de lado. Custa quase nada.
func _passo_de_passeio(delta: float, v: Vector3) -> void:
	v *= _freio
	velocity = velocity.lerp(v, minf(1.0, delta * 6.0))
	if velocity.length_squared() < 0.0004:
		_virar(delta, Vector3.ZERO)
		return
	var p := global_position + velocity * delta
	if v != Vector3.ZERO:
		p += v.cross(Vector3.UP).normalized() * _desvio_possivel(p) * delta
		if _passo_rota < _rota.size():
			p.y = move_toward(p.y, _altura_na_rota(p), delta * 1.6)
	global_position = p
	_virar(delta, v)


## Desviar de gente não pode levar para cima do poste, do muro ou da rua: no máximo 0,6 m da linha da calçada.
func _desvio_possivel(p: Vector3) -> float:
	if _no_antes < 0 or _desvio == 0.0:
		return 0.0
	var pts: PackedVector3Array = Populacao.calcadas().pontos
	var lado := (pts[_no] - pts[_no_antes]).slide(Vector3.UP).normalized().cross(Vector3.UP)
	var fora := (p - pts[_no_antes]).dot(lado)
	return 0.0 if fora * _desvio > 0.0 and absf(fora) > 0.6 else _desvio


func _altura_na_rota(p: Vector3) -> float:
	if _no_antes < 0 or _rota.size() != 1:
		return _rota[_passo_rota].y
	var pts: PackedVector3Array = Populacao.calcadas().pontos
	var a := pts[_no_antes]
	var total := Vector2(a.x, a.z).distance_to(Vector2(_rota[0].x, _rota[0].z))
	return lerpf(_rota[0].y, a.y, clampf(Vector2(p.x, p.z).distance_to(Vector2(_rota[0].x, _rota[0].z)) / maxf(total, 0.1), 0.0, 1.0))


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
	if _ritmo > 0.0 and estado == "andando":
		return _ritmo
	var v := PASSO
	if estado == "fugindo":
		v = CORRIDA if _folego > 0.0 else 2.1
	elif _correndo:
		v = CORRIDA * 0.85
	elif _t_pressa > 0.0:
		v = PASSO * 1.5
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
	if recuo_sentado > 0.0:
		var recuo := recuo_sentado if corpo.atual == "sentar" else 0.0
		corpo.position.z = move_toward(corpo.position.z, recuo, 2.0 * get_physics_process_delta_time())
	if estado in FORA_DE_ACAO:
		corpo.tocar("caido" if _pose == "" else _pose)
		return
	if _t_gesto > 0.0:
		_t_gesto -= get_physics_process_delta_time()
		corpo.tocar(_gesto)
		return
	var v := Vector2(velocity.x, velocity.z).length()
	if v > 0.15:
		if v > 3.0:
			corpo.tocar("correr", v)
		elif algemado:
			corpo.tocar("andar_algemado", v)
		elif v > 2.0:
			corpo.tocar("trotar", v)
		else:
			corpo.tocar("andar_celular" if _passeio and _no_celular and _t_reparo <= 0.0 else "andar", v)
		# Bêbado balança; o corpo pende sem mudar a rota.
		corpo.rotation.z = sin(Time.get_ticks_msec() * 0.0021 + _teimosia * 9.0) * ficha.embriaguez * 0.16
		if _distancia < 14.0:
			_som_passo += v * get_physics_process_delta_time()
			if _som_passo > 0.71:
				_som_passo = 0.0
				Audio.tocar("passo_asfalto" if global_position.y > -250.0 else "passo_piso", global_position, -14.0)
	else:
		corpo.tocar(_pose if _pose != "" else ("algemado" if algemado else "parado"))


func _pensar(passou: float) -> void:
	var j := Jogo.jogador
	_distancia = global_position.distance_to(j.global_position) if j else 0.0
	_t_reparo -= passou
	_t_pressa -= passou
	if _t_reparo <= 0.0 and estado != "abordado":
		corpo.olhar = null
	if alvo != null and not is_instance_valid(alvo):
		alvo = null
		if estado in ["seguindo", "agredindo"]:
			_rota.clear()
			_mudar("algemado" if algemado else "parado")
	if _chamando:
		_pensar_chamado(passou)
	if not plantado and estado in ["parado", "andando", "seguindo"] and _distancia < 60.0 and _dar_passagem(passou):
		return
	match estado:
		"seguindo":
			_pensar_seguir()
		"fugindo":
			_pensar_fuga(passou)
		"agredindo":
			_pensar_agressao()
		"abordado":
			if j:
				corpo.olhar = j.global_position
			# Pedestre esquecido no meio da abordagem vai embora sozinho.
			var foi_embora: bool = j != null and j.veiculo != null
			if dono == "" and not Abordagem.em_andamento and (foi_embora or _distancia > 25.0):
				_t_ocioso -= passou * (6.0 if foi_embora else 1.0)
				if _t_ocioso <= 0.0:
					soltar()
		"caido":
			if dono == "" and saude <= 0.0 and not algemado:
				_t_ocioso -= passou
				if _t_ocioso <= 0.0:
					levantar()
		"parado", "andando":
			if _passeio:
				_pensar_passeio(passou, j)
			elif dono == "" and estado == "parado" and not algemado and not _chamando:
				_t_ocioso -= passou
				if _t_ocioso <= 0.0 and global_position.y > -250.0:
					passear()
	if not _passeio:
		_destravar(passou)


func _pensar_chamado(passou: float) -> void:
	_t_chamar -= passou
	if not is_instance_valid(_chamado) or _t_chamar <= 0.0:
		parar_de_chamar()
		desistiu.emit()
		return
	_olhar = _chamado.global_position
	if not _rota.is_empty() or _t_sair > 0.0 or _t_ceder > 0.0:
		return
	# Chama da beira da calçada, onde árvore e poste não escondem; nunca do asfalto.
	if not _na_beira and global_position.y > -250.0:
		if _beira == Vector3.INF:
			var trajeto := Populacao.beira_para_chamar(global_position, _chamado)
			_beira = trajeto[-1]
			if _beira.distance_to(global_position) > 0.3:
				_tracar(trajeto[0], false)
				return
		if (_beira - global_position).slide(Vector3.UP).length() > 0.3 and _t_beira > 0.0:
			_t_beira -= passou
			_tracar(_beira, false)
			return
		_na_beira = true
	_pose = "chamar"
	_t_gritar -= passou
	if _fala_chamar != "" and _t_gritar <= 0.0 and _distancia < 45.0:
		_t_gritar = 9.0
		Interface.legenda(_como_aparece(), _fala_chamar, 3.5)


## Carro querendo andar e a pessoa no caminho dele: sai para o lado e espera ele passar. Devolve se está cedendo.
func _dar_passagem(passou: float) -> bool:
	if _t_sair > 0.0:
		return true
	_t_cruzar -= passou
	if _pose in POSES_FIXAS:
		return false
	var carro: Node3D = Populacao.carro_pedindo(global_position, ficha.papel == "policial")
	if carro == null:
		return _esperar_passar(passou)
	var devagar: bool = carro.velocidade_kmh() < 5.0
	if devagar and _t_cruzar > 0.0:
		return false
	var fora: Vector3 = Populacao.ao_lado_do_carro(carro, global_position)
	if fora == global_position:
		return false
	# Quem já está atravessando na frente de carro parado termina de atravessar, em vez de voltar.
	if _passeio and _pausa <= 0.0 and _freio > 0.0 and devagar and absf(velocity.dot((fora - global_position).normalized())) > 0.5:
		_t_pressa = 1.0
		return false
	_sair_para = fora
	_na_beira = false # empurrado por um carro, escolhe outro ponto da beira depois
	_beira = Vector3.INF
	_t_beira = 6.0
	_t_sair = 2.0
	_cedeu_para = carro
	_t_ceder = 4.0
	_pausa = 0.0
	if _pose in ["celular", "telefone", "filmar", "olhar_em_volta", "conversar"]:
		_pose = ""
	return true


## Já ao lado: só retoma o caminho depois que o carro passa. Se ele não vai, atravessa.
func _esperar_passar(passou: float) -> bool:
	if _t_ceder <= 0.0:
		return false
	_t_ceder -= passou
	if _rota.is_empty() or not is_instance_valid(_cedeu_para) or not Populacao.ainda_vai_passar(_cedeu_para, global_position):
		_t_ceder = 0.0
	elif _t_ceder <= 0.0:
		_t_cruzar = 6.0
	return _t_ceder > 0.0


## Acompanha de longe e do lado, sem ficar no caminho; se quem é seguido vem para cima, dá passagem.
func _pensar_seguir() -> void:
	var dele := alvo.global_position
	var d := global_position.distance_to(dele)
	var carro: Variant = alvo.get("veiculo")
	if is_instance_valid(carro):
		# Quem ele segue está num carro: espera ao lado da porta, nunca na frente nem atrás.
		if d < 5.0:
			_rota.clear()
		else:
			var lado := 1.0 if (carro as Node3D).to_local(global_position).x >= 0.0 else -1.0
			_tracar((carro as Node3D).to_global(Vector3(lado * (float(carro.largura) / 2.0 + 1.1), 0, 0)), d > 9.0)
		return
	if d < 1.25:
		var sai := (global_position - dele).slide(Vector3.UP).normalized()
		if sai == Vector3.ZERO:
			sai = alvo.global_basis.x
		_tracar(global_position + sai * 1.6, false)
	elif d > distancia_seguir + 1.4:
		var ponto := dele + alvo.global_basis * Vector3(lado_seguir * distancia_seguir * 0.75, 0, distancia_seguir * 0.65)
		if lado_seguir == 0.0 or not Populacao.passagem_livre(dele, ponto):
			ponto = dele + (global_position - dele).slide(Vector3.UP).normalized() * distancia_seguir * 0.8
		_tracar(Populacao.fora_do_caminho(ponto, ficha.papel == "policial"), d > 6.5)
	elif d < distancia_seguir + 0.3:
		_rota.clear()


# --- Passeio --------------------------------------------------------------

func passeando() -> bool:
	return _passeio


## Anda sem rumo pelas calçadas. Sem argumentos, começa pelo ponto mais próximo.
func passear(de := -1, para := -1) -> void:
	var c: RefCounted = Populacao.calcadas()
	if c.pontos.is_empty():
		_t_ocioso = 10.0
		return
	if de < 0:
		para = c.mais_perto(global_position)
		de = -1
	_no_antes = de
	_no = para
	_pose = ""
	_olhar = null
	if de < 0 and global_position.distance_to(c.pontos[para]) > 2.5:
		_tracar(c.pontos[para], false) # longe da calçada: chega andando com colisão
		_mudar("andando")
		return
	_passeio = true
	_rota_do_trecho()
	_mudar("andando")


func _rota_do_trecho() -> void:
	var pts: PackedVector3Array = Populacao.calcadas().pontos
	var alvo_ := pts[_no]
	if _no_antes >= 0:
		var lado := (alvo_ - pts[_no_antes]).slide(Vector3.UP).normalized().cross(Vector3.UP)
		# Haste no meio da calçada (mastro, coluna de marquise): anda por outra faixa neste trecho.
		for f: float in [_faixa_lado, 0.5, -0.2, 0.0]:
			if Populacao.passagem_livre(pts[_no_antes] + lado * f, pts[_no] + lado * f) or f == 0.0:
				alvo_ += lado * f
				break
	_rota = PackedVector3Array([alvo_])
	_passo_rota = 0


func _fim_do_trecho() -> void:
	var c: RefCounted = Populacao.calcadas()
	var novo: int = c.proximo(_no, _no_antes)
	_no_antes = _no
	_no = novo
	_rota_do_trecho()
	if randf() < 0.05 and not c.e_travessia(_no_antes, _no):
		_pausar(randf_range(4.0, 14.0), ["celular", "olhar_em_volta", "telefone", ""].pick_random())
	elif randf() < 0.1:
		_no_celular = not _no_celular


func _pausar(segundos: float, pose: String) -> void:
	_pausa = segundos
	_pose = pose


func _pensar_passeio(passou: float, j: Node3D) -> void:
	_freio = 1.0
	_desvio = move_toward(_desvio, 0.0, 0.3)
	if _t_foco > 0.0:
		_t_foco -= passou
		if _t_foco <= 0.0:
			_dar_as_costas(_foco)
			_foco = Vector3.INF
			_pose = ""
			_olhar = null
		elif _pensar_foco(j):
			return
	if _pausa > 0.0:
		_pausa -= passou
		_freio = 0.0
		if _pausa <= 0.0:
			_pose = ""
			_olhar = null
		return
	if _distancia > 45.0:
		return
	# Carro parado em cima da faixa ou da calçada: dá a volta em vez de atravessar a lataria.
	if _rota.size() == 1 and Populacao.veiculo_no_meio(global_position, global_position + (_rota[0] - global_position).limit_length(3.0)):
		_passeio = false
		_no_antes = -1
		_tracar(Populacao.calcadas().pontos[_no], false)
		return
	var frente := -global_basis.z
	# Desvia de gente à frente; o jogador conta.
	for n in Populacao.perto(global_position, 2.2) + ([j] if j and _distancia < 2.2 else []):
		if n == self:
			continue
		var d: Vector3 = n.global_position - global_position
		d.y = 0.0
		var adiante := d.dot(frente)
		if adiante <= 0.0:
			continue
		var lateral := d.dot(frente.cross(Vector3.UP))
		if absf(lateral) < 0.65:
			_desvio = (-1.0 if lateral >= 0.0 else 1.0) * 0.8
			if adiante < 0.75:
				_freio = 0.0
	# Antes de pôr o pé na rua, espera o carro passar.
	if _no_antes >= 0 and Populacao.calcadas().e_travessia(_no_antes, _no):
		var ini: Vector3 = Populacao.calcadas().pontos[_no_antes]
		if ini.distance_to(global_position) < 1.6:
			for v in Veiculos.perto(global_position, 16.0):
				if v.velocidade_kmh() > 6.0:
					_freio = 0.0
					corpo.olhar = v.global_position
					_t_reparo = 1.0
	if _t_reparo <= 0.0 and j and _distancia < 5.0 and randf() < 0.12:
		reparar(j.global_position, 1.8)
		if j.fardado and _distancia < 3.5:
			Populacao.cumprimentar(self)


## Vira o rosto para algo por alguns segundos, sem parar de andar.
func reparar(pos: Vector3, segundos: float) -> void:
	corpo.olhar = pos
	_t_reparo = segundos


func apressar(segundos: float) -> void:
	_t_pressa = segundos


## Agacha protegendo a cabeça até passar o susto.
func encolher(segundos: float) -> void:
	if _chamando:
		parar_de_chamar()
		desistiu.emit()
	if _passeio:
		_pausar(segundos, "medo")
	elif estado == "parado":
		_pose = "medo"
		_t_ocioso = segundos


## Para e fica olhando a confusão de longe; às vezes filma.
func assistir(pos: Vector3, segundos: float) -> void:
	if _pausa > 0.0:
		return
	_pausar(segundos, "filmar" if randf() < 0.3 else "")
	_olhar = pos


## Crime acontecendo perto (Populacao.alertar): quem está colado se afasta pela calçada, quem está longe para e olha.
func notar(pos: Vector3, segundos: float, aponta: bool) -> void:
	if not _passeio or _foco != Vector3.INF:
		return
	if global_position.distance_to(pos) < 9.0 and (ficha.temperamento in ["assustado", "nervoso"] or ficha.idade > 65):
		fugir_de(pos)
		return
	_foco = pos
	_t_foco = segundos
	_apontando = aponta
	_pausa = 0.0


func esquecer() -> void:
	if _foco != Vector3.INF:
		_t_foco = minf(_t_foco, randf_range(0.3, 3.0))


## Se o passeio leva na direção do ponto, volta por onde veio.
func _dar_as_costas(pos: Vector3) -> void:
	if _no_antes < 0 or _rota.is_empty() or (_rota[0] - global_position).dot(pos - global_position) <= 0.0:
		return
	var volta := _no
	_no = _no_antes
	_no_antes = volta
	_rota_do_trecho()


## Devolve true se a confusão decidiu o que ele faz agora.
func _pensar_foco(j: Node3D) -> bool:
	var ate := (_foco - global_position).slide(Vector3.UP)
	if ate.length() < 12.0 and _no_antes >= 0:
		_pose = ""
		_olhar = null
		_t_pressa = 1.0
		_dar_as_costas(_foco)
		return false # segue o passeio, só que para longe
	if _no_antes >= 0 and Populacao.calcadas().e_travessia(_no_antes, _no):
		return false # não para no meio da rua para olhar
	_freio = 0.0
	_olhar = _foco
	_pose = "apontar" if _apontando else ("filmar" if _teimosia > 0.8 else "")
	if _apontando and j and _distancia < 40.0:
		corpo.olhar = j.global_position # mostra ao policial onde é
		_t_reparo = 0.5
	return true


## Primeira vez que nota a polícia. Quem deve costuma se mexer, mas inocente nervoso também:
## o que fica em ficha.sinais é só o que a pessoa de fato fez.
func ver_policia(pos: Vector3) -> void:
	if _viu_policia:
		return
	_viu_policia = true
	reparar(pos, 2.0)
	var deve: bool = ficha.procurado or ficha.itens.any(func(i): return i in Populacao.Fichas.ILICITOS)
	var chance := 0.55 if deve else (0.12 if ficha.temperamento in ["nervoso", "assustado"] else 0.02)
	if ficha.embriaguez > 0.5:
		_sinal("cambaleando")
	if randf() > chance:
		return
	if randf() < 0.6 or _no_antes < 0:
		_sinal("apertou_passo")
		apressar(14.0)
	else:
		# Dá meia-volta.
		_sinal("mudou_calcada")
		var volta := _no
		_no = _no_antes
		_no_antes = volta
		_rota_do_trecho()


func _sinal(nome: String) -> void:
	if not ficha.sinais.has(nome):
		ficha.sinais.append(nome)


# --- Fuga e briga ---------------------------------------------------------

func _pos_ameaca() -> Vector3:
	return _ameaca if _ameaca is Vector3 else (_ameaca.global_position if is_instance_valid(_ameaca) else global_position + Vector3(0, 0, 1))


func _pensar_fuga(passou: float) -> void:
	_folego -= passou
	if typeof(_ameaca) == TYPE_OBJECT and not is_instance_valid(_ameaca):
		_ameaca = global_position + Vector3(0, 0, 100) # quem perseguia sumiu: acabou a fuga
	var d := global_position.distance_to(_pos_ameaca())
	if d > (45.0 if _ameaca is Vector3 else 75.0):
		_rota.clear()
		_ameaca = null
		_folego = maxf(_folego, 8.0)
		_t_ocioso = randf_range(1.0, 4.0)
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
		animar("soco")
		Audio.tocar("soco", global_position)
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
		# Enroscado num veículo: refaz o caminho por fora dele.
		if Veiculos.perto(global_position, 6.0).size() > 0:
			_rota = Populacao.contornar_veiculos(global_position, _rota.slice(_passo_rota))
			_passo_rota = 0
			if _rota.size() > 1:
				return
		var lado := d.cross(Vector3.UP) * (1.6 if randf() < 0.5 else -1.6)
		_rota.insert(_passo_rota, global_position + lado - d * 0.3)


func _tracar(pos: Vector3, correndo: bool) -> void:
	_correndo = correndo
	_ritmo = 0.0
	if not _rota.is_empty() and _destino.distance_to(pos) < 0.8:
		return
	_destino = pos
	_rota = Populacao.contornar_veiculos(global_position, Populacao.caminho(global_position, pos))
	_passo_rota = 0


func _ao_chegar() -> void:
	_destino = Vector3.INF
	if _passeio:
		_fim_do_trecho()
		return
	if _chamando:
		return # era só o passo até a beira da calçada
	if dono == "" and estado == "andando" and _no >= 0:
		_t_ocioso = 0.0 # voltou à calçada
	if estado == "andando":
		_mudar("parado")
	if estado != "fugindo" and estado != "seguindo" and estado != "agredindo":
		chegou.emit()


func _mudar(novo: String) -> void:
	if estado == novo:
		return
	estado = novo
	if _chamando and novo not in ["parado", "andando"]:
		parar_de_chamar()
		if novo in ["fugindo", "agredindo", "caido", "morto"]:
			desistiu.emit()
	if novo not in ["parado", "andando", "seguindo"]:
		_t_sair = 0.0
		_t_ceder = 0.0
	estado_mudou.emit(novo)


func _definir_veiculo(v: Node3D) -> void:
	parar_de_chamar()
	veiculo = v
	_passeio = false
	_t_sair = 0.0
	_t_ceder = 0.0
	_rota.clear()
	velocity = Vector3.ZERO
	# No banco, a origem do nó é o assento, que nas poses sentadas fica 0,45 m acima do chão do modelo.
	if corpo:
		corpo.position.y = -0.45 * corpo.scale.y if v else 0.0
		corpo.rotation.z = 0.0
