extends Node
## Conduz uma luta corpo a corpo no mundo: poses, leitura das teclas, tempo e tela. A conta fica em luta_regras.gd.

signal terminou(resultado: String)

const Regras := preload("res://combate/luta_regras.gd")
const Forca := preload("res://combate/forca.gd")
const AVISOS := {"soco": "Ele armou um soco", "agarrao": "Ele te agarrou", "aberto": "Ele abriu a guarda",
	"cansado": "Ele cansou", "rendido": "Ele levantou as mãos"}
const POSE_DELE := {"soco": "soco", "agarrao": "algemar", "aberto": "bloquear", "cansado": "nervoso", "rendido": "rendido"}
const POSE_SUA := {Regras.GOLPEAR: "soco", Regras.BLOQUEAR: "bloquear", Regras.IMOBILIZAR: "imobilizar", Regras.SOLTAR: "bloquear"}
const ENTRADA := {"atirar": Regras.GOLPEAR, "mirar": Regras.BLOQUEAR, "interagir": Regras.IMOBILIZAR, "pular": Regras.SOLTAR}
const DISTANCIA := 0.95

var npc: Node3D
var jogador: Node3D
var regras: Regras
var tela: Control
var _camera: Camera3D
var _camera_antes: Camera3D
var _lado := 1.0
## Chamada antes de `terminou`, para o estado do mundo já estar certo quando quem espera acordar.
var ao_acabar: Callable


func conduzir() -> void:
	var r: String = await _lutar()
	tela.hide()
	_devolver_camera()
	Jogo.destravar("luta")
	ao_acabar.call(r)
	terminou.emit(r)
	queue_free()


func _vale() -> bool:
	return is_instance_valid(npc) and is_instance_valid(jogador) and jogador == Jogo.jogador \
		and Jogo.estado in [Jogo.Estado.JOGANDO, Jogo.Estado.PAUSADO]


func _lutar() -> String:
	if not await _aproximar():
		return "fugiu"
	Jogo.travar("luta")
	Combate.guardar()
	_enquadrar()
	while _vale() and npc.estado not in ["caido", "morto"] and Vida.saude > 0.0:
		var intencao := regras.nova_intencao()
		npc.animar(POSE_DELE[intencao])
		jogador.animar("bloquear") # guarda alta enquanto lê o outro
		var janela := regras.janela()
		_mostrar(AVISOS[intencao], "", false)
		var acao := Regras.NADA
		var t := 0.0
		var soltou := false # precisa largar a tecla da troca anterior
		while t < janela and acao == Regras.NADA:
			await get_tree().physics_frame
			if not _vale():
				return "perdeu"
			if not can_process():
				continue
			t += get_physics_process_delta_time()
			_encostar()
			if soltou:
				acao = _ler(t / janela)
			soltou = soltou or not _alguma_tecla()
			tela.resta = 1.0 - t / janela
			tela.queue_redraw()
		var dano_antes := regras.dano
		var golpe_antes := regras.dano_dele
		var res := regras.resolver(acao, 1.0 - t / janela)
		if acao != Regras.NADA:
			jogador.animar(POSE_SUA[acao], 0.55)
		var levou := regras.dano - dano_antes
		if levou > 0.0:
			Audio.tocar("soco", jogador.global_position)
			Combate.ferir_jogador(levou, "faca" if regras.faca else "soco", npc)
		elif res.deu:
			Audio.tocar("soco" if acao == Regras.GOLPEAR else "bloqueio", npc.global_position)
		if regras.dano_dele > golpe_antes:
			npc.levar_dano(regras.dano_dele - golpe_antes, "soco", jogador)
		_mostrar(res.texto, acao, true)
		t = 0.0
		while t < 0.6:
			await get_tree().physics_frame
			if not _vale():
				return "perdeu"
			if can_process():
				t += get_physics_process_delta_time()
		if regras.fim != "":
			return regras.fim
	return "venceu" if _vale() and Vida.saude > 0.0 else "perdeu"


## Espera ele chegar perto; quem chama pode estar a alguns metros.
func _aproximar() -> bool:
	if npc.estado != "agredindo":
		npc.agredir(jogador)
	var t := 0.0
	while _vale() and jogador.global_position.distance_to(npc.global_position) > 1.6:
		await get_tree().physics_frame
		if not _vale() or npc.estado != "agredindo":
			return false
		t += get_physics_process_delta_time()
		if t > 8.0:
			return false
	return _vale()


## Segura os dois frente a frente, sem atravessar parede.
func _encostar() -> void:
	npc.olhar_para(jogador.global_position)
	var d := npc.global_position - jogador.global_position
	d.y = 0.0
	if d.length_squared() < 0.01:
		return
	jogador.rotation.y = lerp_angle(jogador.rotation.y, atan2(-d.x, -d.z), 0.15)
	if absf(d.length() - DISTANCIA) > 0.12:
		var passo: Vector3 = (jogador.global_position + d.normalized() * DISTANCIA - npc.global_position) * 0.12
		passo.y = 0.0
		(npc as CharacterBody3D).move_and_collide(passo)


## Em 3ª pessoa o policial taparia o adversário: a câmera vai para o lado dos dois. Em 1ª, já está de frente para ele.
func _enquadrar() -> void:
	_camera_antes = get_viewport().get_camera_3d()
	if jogador.get("primeira_pessoa") or _camera_antes == null:
		return
	_camera = Camera3D.new()
	_camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_camera)
	_camera.global_transform = _camera_antes.global_transform
	_camera.fov = _camera_antes.fov
	if _folga(1.0) < _folga(-1.0):
		_lado = -1.0
	_camera.make_current()


func _meio() -> Vector3:
	return (jogador.global_position + npc.global_position) / 2.0 + Vector3.UP * 1.05


func _para_o_lado(lado: float) -> Vector3:
	var d := (npc.global_position - jogador.global_position).slide(Vector3.UP).normalized()
	return (d.cross(Vector3.UP) * lado * 0.88 - d * 0.42 + Vector3.UP * 0.12).normalized()


## Metros livres para a câmera naquele lado (até 2,7).
func _folga(lado: float) -> float:
	var q := PhysicsRayQueryParameters3D.create(_meio(), _meio() + _para_o_lado(lado) * 3.0, 0b1001)
	var r := jogador.get_world_3d().direct_space_state.intersect_ray(q)
	return 2.7 if r.is_empty() else maxf(0.8, _meio().distance_to(r.position) - 0.3)


func _process(delta: float) -> void:
	if _camera == null or not _vale():
		return
	var olhar := _meio() + Vector3.DOWN * 0.48 # sobra espaço para o painel e as falas embaixo
	var quer := Transform3D(Basis.IDENTITY, _meio() + _para_o_lado(_lado) * _folga(_lado)).looking_at(olhar)
	_camera.global_transform = _camera.global_transform.interpolate_with(quer, 1.0 - exp(-delta * 7.0))


func _devolver_camera() -> void:
	if _camera == null:
		return
	if is_instance_valid(_camera_antes) and _camera.is_current():
		_camera_antes.make_current()
	_camera.queue_free()
	_camera = null


func _alguma_tecla() -> bool:
	return ENTRADA.keys().any(func(a): return Input.is_action_pressed(a))


func _ler(andamento: float) -> String:
	if Combate.luta_automatica >= 0.0:
		# Jogador simulado (testes): responde na metade da janela, certo na proporção pedida.
		if andamento < 0.5:
			return Regras.NADA
		if randf() < Combate.luta_automatica:
			return Regras.RESPOSTA[regras.intencao]
		return [Regras.GOLPEAR, Regras.BLOQUEAR, Regras.SOLTAR].pick_random()
	for a in ENTRADA:
		if Input.is_action_pressed(a):
			return ENTRADA[a]
	return Regras.NADA


func _mostrar(aviso: String, acao: String, retorno: bool) -> void:
	tela.aviso = Forca.no_genero(aviso, npc.ficha.get("genero", "m"))
	tela.nome_dele = Forca.no_genero("Ele", npc.ficha.get("genero", "m"))
	tela.escolhida = acao
	tela.certa = Regras.RESPOSTA[regras.intencao]
	tela.retorno = retorno
	tela.resta = 1.0
	tela.seu = regras.folego / 100.0
	tela.dele = regras.folego_dele / 100.0
	tela.show()
	tela.queue_redraw()
