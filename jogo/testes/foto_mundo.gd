extends Node
## Várias vistas do distrito numa rodada só, em folhas de 2 x 3.
## jogo.py foto capturas/mundo/fim.png --so=mundo cena=res://mundo/exterior.tscn codigo=res://testes/foto_mundo.gd [vistas=rua,noite]

const VISTAS := {
	"dia": [[10, Vector3(-122, 1.9, 60), Vector3(-119, 1.8, 0)], [10, Vector3(-46, 1.9, -5), Vector3(-90, 3, -14)], [10, Vector3(30, 1.9, 3), Vector3(60, 4, -14)],
		[10, Vector3(118, 1.9, -30), Vector3(122, 6, -90)], [15, Vector3(-60, 2.4, 110), Vector3(-60, 2.5, 70)], [15, Vector3(180, 2.2, 121), Vector3(180, 5, 160)]],
	"lugares": [[10, Vector3(-172, 1.8, 121), Vector3(-182, 2, 110)], [15, Vector3(-160, 2, 117), Vector3(-149, 3, 130)], [14, Vector3(50, 2, 117), Vector3(61, 3, 130)],
		[14, Vector3(-74, 2, 0), Vector3(-58, 3.5, 13)], [15, Vector3(163, 2, 0), Vector3(182, 3.5, 13)], [10, Vector3(166, 2, 2), Vector3(182, 5, -13)]],
	"noite": [[20, Vector3(-122, 1.9, 60), Vector3(-119, 1.8, 0)], [20, Vector3(-46, 1.9, -5), Vector3(-90, 3, -14)], [21, Vector3(30, 1.9, 3), Vector3(60, 4, -14)],
		[23, Vector3(118, 1.9, -30), Vector3(122, 6, -90)], [20, Vector3(-60, 2.4, 110), Vector3(-60, 2.5, 70)], [22, Vector3(180, 2.2, 134), Vector3(180, 5, 160)]],
	"outros": [[17, Vector3(146, 5, 158), Vector3(146, 6, 200)], [18, Vector3(-3, 1.9, -200), Vector3(0, 5, -100)], [6, Vector3(200, 2.0, 121), Vector3(120, 3, 119)],
		[10, Vector3(-120, 60, 230), Vector3(-60, 0, 60)], [10, Vector3(-100, 2, -243), Vector3(-160, 3, -249)], [10, Vector3(92, 2, -13), Vector3(90, 1.8, -34)]]}


func preparar(_raiz: Node) -> void:
	var quais := PackedStringArray(VISTAS.keys())
	for s in OS.get_cmdline_user_args():
		if s.begins_with("vistas="):
			quais = s.trim_prefix("vistas=").split(",")
	var cam := Camera3D.new()
	cam.fov = 68
	add_child(cam)
	Interface.visible = false
	var antes := Time.get_ticks_msec()
	var copia: Node = load("res://mundo/exterior.tscn").instantiate()
	add_child(copia)
	print("montar o distrito: %d ms" % (Time.get_ticks_msec() - antes))
	copia.free()
	for nome in quais:
		var folha := Image.create_empty(960 * 2, 540 * 3, false, Image.FORMAT_RGB8)
		for i in 6:
			var v: Array = VISTAS[nome][i]
			Relogio.reiniciar(v[0], 1 + i)
			cam.global_position = v[1]
			cam.look_at(v[2])
			cam.make_current()
			await get_tree().create_timer(0.35).timeout
			for q in 8:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var im := get_viewport().get_texture().get_image()
			im.convert(Image.FORMAT_RGB8)
			im.resize(960, 540, Image.INTERPOLATE_LANCZOS)
			folha.blit_rect(im, Rect2i(0, 0, 960, 540), Vector2i(i % 2 * 960, i / 2 * 540))
			print("%s %d: %d draw calls, %d mil primitivas" % [nome, i, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000])
		folha.save_png("D:/pmsp/capturas/mundo/%s.png" % nome)
