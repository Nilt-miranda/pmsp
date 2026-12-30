extends Node3D
## ferramentas/jogo.sh foto saida.png cena=res://x.tscn pos=0,2,5 olhar=0,1,0 hora=14 [partida=1] [quadros=40] [codigo=res://testes/foto_x.gd]
## partida=1 usa a partida real. `codigo`: script com func preparar(raiz) (pode await), para montar a situação.


func _ready() -> void:
	var a := {}
	for s in OS.get_cmdline_user_args():
		if s.contains("="):
			a[s.get_slice("=", 0)] = s.substr(s.find("=") + 1)
	if a.has("partida"):
		add_child(load("res://cenas/principal.tscn").instantiate())
		await Jogo.novo_jogo("SOUZA")
	if a.has("hora"):
		Relogio.reiniciar(int(a.hora), 0)
	if a.has("cena"):
		add_child(load(a.cena).instantiate())
	if a.has("codigo"):
		var c: Object = load(a.codigo).new()
		if c is Node:
			add_child(c)
		await c.preparar(self)
	if a.has("pos"):
		var cam := Camera3D.new()
		cam.fov = float(a.get("fov", "60"))
		add_child(cam)
		cam.global_position = _v(a.pos)
		cam.look_at(_v(a.get("olhar", "0,1,0")))
		cam.make_current()
	for i in int(a.get("quadros", "40")):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(a.saida)
	print("FOTO %s | %d fps, %d draw calls, %d mil primitivas, %d MB vídeo" % [a.saida, Engine.get_frames_per_second(),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000,
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576])
	await Audio.encerrar()
	get_tree().quit()


func _v(s: String) -> Vector3:
	var p := s.split_floats(",")
	return Vector3(p[0], p[1], p[2])
