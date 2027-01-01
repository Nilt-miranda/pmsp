extends Node3D
## ferramentas/jogo.py vistoria [so=casa,centro,...]
## Fotografa cada interior (da entrada e do ponto mais distante) e cada bairro (3 ruas), de dia e de noite.
## O jogo.py junta tudo em capturas/vistoria/interiores.png e bairros.png.

const INTERIORES := ["casa", "academia", "batalhao", "delegacia", "padaria", "bar", "mercado", "hospital", "farmacia"]
const HORAS := {"dia": 14, "noite": 21}

var _pasta := ""
var _so: PackedStringArray = []
var _camera: Camera3D


func _ready() -> void:
	for s in OS.get_cmdline_user_args():
		if s.begins_with("saida="):
			_pasta = s.trim_prefix("saida=")
		elif s.begins_with("so="):
			_so = s.trim_prefix("so=").split(",")
	add_child(load("res://cenas/principal.tscn").instantiate())
	await Jogo.novo_jogo("SOUZA")
	Mundo.sair_interior()
	Jogo.travar("vistoria")
	Interface.visible = false
	_camera = Camera3D.new()
	_camera.fov = 70.0
	_camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_camera)
	for quando in HORAS:
		for b in Dados.mapa().bairros:
			if _quero(b):
				await _bairro(b, quando)
		for id in INTERIORES:
			if _quero(id):
				await _interior(id, quando)
	await Audio.encerrar()
	get_tree().quit()


func _quero(id: String) -> bool:
	return _so.is_empty() or id in _so


func _bairro(id: String, quando: String) -> void:
	var b: Dictionary = Dados.mapa().bairros[id]
	var sx := signf(b.x[0] + b.x[1])
	var sz := signf(b.z[0] + b.z[1])
	# Rua de dentro do bairro, avenida na divisa e a rua da borda, sempre olhando ao longo da via.
	var vistas := [
		[Vector3(sx * 123, 0, sz * 100), Vector3(sx * 118, 0, sz * 20)],
		[Vector3(sx * 20, 0, sz * 6), Vector3(sx * 120, 0, sz * 14)],
		[Vector3(sx * 226, 0, sz * 123), Vector3(sx * 140, 0, sz * 118)]]
	for i in vistas.size():
		Relogio.reiniciar(HORAS[quando], 0)
		var de: Vector3 = vistas[i][0]
		var frente: Vector3 = (vistas[i][1] - de).normalized()
		Jogo.jogador.teleportar(Transform3D(Basis.looking_at(frente), de + frente * 5.0 + Vector3.UP * 0.2))
		await _fotografar("bairro_%s_%s_%d" % [id, quando, i + 1], de + Vector3.UP * 1.9, vistas[i][1] + Vector3.UP * 3.0, 90)


func _interior(id: String, quando: String) -> void:
	Relogio.reiniciar(HORAS[quando], 0)
	Mundo.entrar_interior(id)
	for i in 20:
		await get_tree().process_frame # os atendentes entram depois do interior
	var entrada: Node3D = Jogo.principal.interior.find_child("Entrada", true, false)
	var longe := entrada.global_position
	for p in Jogo.principal.interior.find_child("Pontos", true, false).get_children():
		if p is Node3D and Populacao.perto(p.global_position, 1.8).is_empty() and p.global_position.distance_to(entrada.global_position) > longe.distance_to(entrada.global_position):
			longe = p.global_position
	Jogo.jogador.visible = false
	var olho := Vector3.UP * 1.65
	await _fotografar("interior_%s_%s_1" % [id, quando], entrada.global_position + olho,
		entrada.global_position + olho * 0.9 - entrada.global_basis.z * 3.0, 40)
	await _fotografar("interior_%s_%s_2" % [id, quando], longe + olho, entrada.global_position + olho * 0.6, 20)
	Jogo.jogador.visible = true
	Mundo.sair_interior()
	await get_tree().process_frame


func _fotografar(nome: String, de: Vector3, para: Vector3, quadros: int) -> void:
	_camera.global_position = de
	_camera.look_at(para)
	for i in quadros:
		_camera.make_current()
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_pasta, nome])
