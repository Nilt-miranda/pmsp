extends Node
## Cena de refém: sequestrador escondido atrás da vítima, conversa que acalma ou irrita, linha de tiro real.
## `calma` 0..100: perto de 100 ele solta; em 0 ele se desespera e há poucos segundos para agir.

const Forca := preload("res://combate/forca.gd")
const ALCANCE_VOZ := 22.0
const PERTO_DEMAIS := 5.0
const DESESPERO := 5.0
const CEDEU := 98.0

var sequestrador: Node3D
var refem: Node3D
var preso := true ## o refém ainda está nas mãos dele
var calma := 30.0
var _resultado := ""
var _negociou := false
var _conversando := false
var _cancelada := false
var _usadas := {}
var _promessa := false
var _t_desespero := -1.0
var _t_espera := 0.0
var _t_fala := 6.0
var _lado := 1.0
var _t_lado := 3.0
var _saude := 100.0


func conduzir(quem: Node3D, vitima: Node3D, opcoes: Dictionary) -> Dictionary:
	sequestrador = quem
	refem = vitima
	_saude = quem.saude
	calma = clampf(float(opcoes.get("calma", 30.0)), 10.0, 80.0)
	if opcoes.get("apoio", false):
		calma += 5.0
	if sequestrador.ficha.armado == "":
		sequestrador.ficha.armado = "revolver"
	sequestrador.ficha["arma_na_mao"] = true
	Combate.pendurar_arma(sequestrador, sequestrador.ficha.armado)
	sequestrador.parar()
	refem.parar()
	sequestrador.animar("mirar")
	refem.animar("refem")
	(refem as CollisionObject3D).add_collision_exception_with(sequestrador)
	(sequestrador as CollisionObject3D).add_collision_exception_with(refem)
	Interface.definir_objetivo("Converse com E, de longe. Arma apontada irrita.", sequestrador.global_position)
	sequestrador.falar("Não chega perto! Fica aí!", 4.0)
	while _resultado == "":
		await get_tree().physics_frame
		if _cancelada or Jogo.jogador == null or Jogo.estado in [Jogo.Estado.FIM, Jogo.Estado.MENU] \
				or not is_instance_valid(sequestrador) or not is_instance_valid(refem):
			return _saida("cancelado", false, "")
		if can_process():
			_quadro(get_physics_process_delta_time())
	return _fechar()


func cancelar() -> void:
	_cancelada = true


func _quadro(delta: float) -> void:
	var j := Jogo.jogador
	if sequestrador.estado == "morto":
		_resultado = "alvejado_morto"
		return
	if sequestrador.estado == "caido":
		_resultado = "alvejado"
		return
	if refem.estado in ["caido", "morto"]:
		_resultado = "refem_ferido"
		return
	if sequestrador.saude < _saude:
		# Atingido de raspão: a arma cai e ele se entrega.
		preso = false
		_resultado = "alvejado"
		Combate.largar_arma(sequestrador)
		sequestrador.render()
		return
	_t_espera -= delta
	Combate.ameacou(sequestrador, refem)
	_segurar(j, delta)
	_reagir(j, delta)
	if _t_desespero >= 0.0:
		_t_desespero -= delta
		if calma > 12.0:
			_t_desespero = -1.0
		elif _t_desespero <= 0.0:
			_perder_o_controle()
		return
	if calma <= 0.0:
		_t_desespero = DESESPERO
		sequestrador.falar("Acabou! Vocês que pediram!", 4.0)
		Interface.notificar(_dele("Ele se desesperou. Fale com ele agora ou prepare-se."), "ruim")
	elif calma >= CEDEU:
		preso = false
		_resultado = "rendido"
	elif not _conversando and _t_espera <= 0.0 and Jogo.controle_livre() and j.get("alvo_interacao") == null \
			and Input.is_action_just_pressed("interagir"):
		negociar()


## Mantém o refém na frente, entre ele e o policial, e troca de ombro de tempos em tempos.
func _segurar(j: Node3D, delta: float) -> void:
	_t_lado -= delta
	if _t_lado <= 0.0:
		_t_lado = randf_range(3.0, 6.0) + calma * 0.03
		_lado = -_lado
	var d := j.global_position - sequestrador.global_position
	d.y = 0.0
	if d.length_squared() < 0.04:
		return
	d = d.normalized()
	sequestrador.olhar_para(j.global_position)
	refem.olhar_para(j.global_position)
	# Quanto mais calmo, mais ele se descuida e aparece de lado.
	var aberto := 0.24 + calma * 0.0016
	var certo := sequestrador.global_position + d * 0.42 + d.cross(Vector3.UP) * aberto * _lado
	var passo := (certo - refem.global_position) * minf(1.0, delta * 3.0)
	passo.y = 0.0
	(refem as CharacterBody3D).move_and_collide(passo)


func _reagir(j: Node3D, delta: float) -> void:
	var dist := j.global_position.distance_to(sequestrador.global_position)
	var muda := -0.25
	if dist < PERTO_DEMAIS:
		muda -= 4.0
	if Combate.mirando():
		muda -= 1.6
	elif Combate.arma_atual != "":
		muda -= 0.4
	calma = clampf(calma + muda * delta, 0.0, 100.0)
	_t_fala -= delta
	if _t_fala <= 0.0 and not _conversando:
		_t_fala = randf_range(9.0, 14.0)
		if dist < PERTO_DEMAIS:
			sequestrador.falar("Se afasta! Mais um passo e eu atiro!")
		elif Combate.mirando():
			sequestrador.falar("Abaixa essa arma!")
		elif calma > 65.0:
			sequestrador.falar("Eu não queria que fosse assim...")
		else:
			sequestrador.falar("Ninguém se mexe!")


func assustar(quanto: float) -> void:
	calma = maxf(0.0, calma - quanto)


func negociar() -> void:
	if _conversando or _resultado != "" or _cancelada:
		return
	var j := Jogo.jogador
	if j.global_position.distance_to(sequestrador.global_position) > ALCANCE_VOZ:
		Interface.notificar(_dele("Longe demais para ele ouvir."))
		return
	_conversando = true
	var ops := _opcoes()
	var r: int = await Interface.escolher(_dele(_humor()), "O que você diz?", ops, 12.0, true)
	_conversando = false
	_t_espera = 1.2
	if _cancelada or Jogo.jogador != j or not is_instance_valid(sequestrador) or sequestrador.estado in ["caido", "morto"]:
		return
	if r < 0:
		calma -= 3.0
		return
	_dizer(ops[r].id)


func _dele(texto: String) -> String:
	return Forca.no_genero(texto, sequestrador.ficha.get("genero", "m"))


func _humor() -> String:
	if calma < 20.0:
		return "Ele está no limite"
	if calma < 45.0:
		return "Ele está nervoso"
	return "Ele está ouvindo" if calma < 75.0 else "Ele está cedendo"


func _opcoes() -> Array:
	var o := []
	if Combate.arma_atual != "":
		o.append({"id": "abaixar", "texto": "Estou guardando a arma. Olha."})
	if not _usadas.has("nome"):
		o.append({"id": "nome", "texto": "Meu nome é %s. Como posso te chamar?" % Jogo.nome_guerra.capitalize()})
	o.append({"id": "ouvir", "texto": "Me conta o que aconteceu. Estou ouvindo."})
	if not _usadas.has("ferido"):
		o.append({"id": "ferido", "texto": "Tem alguém machucado aí? Precisa de água?"})
	o.append({"id": "soltar", "texto": "Solta a pessoa e ninguém se machuca."})
	if not _promessa:
		o.append({"id": "prometer", "texto": "Solta que eu te deixo ir embora."})
	o.append({"id": "ordem", "texto": "Larga a arma agora!"})
	return o


func _dizer(id: String) -> void:
	_negociou = true
	var jeito := 0.7 + Vida.atributo("comunicacao") * 0.006 + Vida.atributo("controle_emocional") * 0.003 - Vida.estresse * 0.003
	if Combate.mirando():
		jeito *= 0.5
	var vezes := int(_usadas.get(id, 0))
	_usadas[id] = vezes + 1
	var ganho := 0.0
	var fala := ""
	match id:
		"abaixar":
			Combate.guardar()
			ganho = 14.0 * jeito
			fala = "Isso. Deixa ela guardada."
		"nome":
			ganho = 12.0 * jeito
			fala = "%s. Me chama de %s." % ["Tá", String(sequestrador.ficha.nome).get_slice(" ", 0)]
		"ouvir":
			ganho = (13.0 - vezes * 2.5) * jeito
			fala = ["Deu tudo errado. Era só pegar o dinheiro.", "Eu tenho filho pequeno, sabia?", "Eu não sei mais o que fazer.", "Já falei tudo."][mini(vezes, 3)]
		"ferido":
			ganho = 9.0 * jeito
			fala = "Ninguém se machucou. Ainda."
		"soltar":
			ganho = (22.0 if calma >= 60.0 else -7.0) * (jeito if calma >= 60.0 else 1.0)
			fala = "Você promete que não atira?" if calma >= 60.0 else "E ficar sem garantia? Tá achando que eu sou trouxa?"
		"prometer":
			_promessa = true
			# Promessa que ninguém pode cumprir: metade das vezes ele percebe.
			ganho = 18.0 if randf() < 0.35 + Vida.atributo("comunicacao") * 0.003 else -20.0
			fala = "Jura?" if ganho > 0.0 else "Mentira! Tá cheio de polícia aí fora!"
		"ordem":
			Combate.verbalizou(sequestrador)
			ganho = 16.0 if calma >= 75.0 else -14.0
			fala = "Calma, calma..." if ganho > 0.0 else "Quem manda aqui sou eu!"
	calma = clampf(calma + ganho, 0.0, 100.0)
	sequestrador.falar(fala)


## Fim do prazo: ele fere o refém e parte para o confronto. Sem cena explícita.
func _perder_o_controle() -> void:
	preso = false
	_resultado = "refem_ferido"
	Combate.tiro_de_npc(sequestrador, refem, "revolver" if sequestrador.ficha.armado == "faca" else sequestrador.ficha.armado, 0.01)
	if refem.saude > 34.0:
		refem.levar_dano(refem.saude - 20.0, "faca" if sequestrador.ficha.armado == "faca" else "tiro", sequestrador)
	sequestrador.agredir(Jogo.jogador)


func _fechar() -> Dictionary:
	preso = false
	Interface.definir_objetivo("")
	(refem as CollisionObject3D).remove_collision_exception_with(sequestrador)
	(sequestrador as CollisionObject3D).remove_collision_exception_with(refem)
	var disparos := Combate.disparos_da_ocorrencia()
	var legitimo := false
	for d: Dictionary in disparos:
		if d.acertou == "alvo" and d.refem:
			legitimo = d.legitimo
	match _resultado:
		"rendido":
			sequestrador.falar("Tá bom. Eu solto. Não atira.")
			Combate.largar_arma(sequestrador)
			sequestrador.render()
			_libertar()
			return _saida("rendido", false, "O autor libertou o refém e se entregou após negociação.")
		"alvejado", "alvejado_morto":
			_libertar()
			return _saida(_resultado, legitimo, "O autor foi atingido enquanto ameaçava o refém, que saiu sem ferimentos.")
		_:
			return _saida("refem_ferido", false, "O autor feriu o refém antes de ser contido.")


func _libertar() -> void:
	if refem.estado in ["caido", "morto"]:
		return
	refem.animar("parado")
	var d := (refem.global_position - sequestrador.global_position).slide(Vector3.UP).normalized()
	refem.ir_para(refem.global_position + d * 6.0, true)


func _saida(resultado: String, legitimo: bool, resumo: String) -> Dictionary:
	return {"resultado": resultado, "tiro_legitimo": legitimo, "negociou": _negociou, "resumo": resumo}
