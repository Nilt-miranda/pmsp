extends Node
## Folhas de contato: jogo.py foto x.png codigo=res://testes/foto_interiores.gd pasta=D:/pmsp/capturas hora=12
##   vistas="casa:x,y,z,olharx,olhary,olharz;casa:...;bar:..." [gente=ponto1,ponto2] [noite=1: última vista de cada lugar às 22h]
## Grava pasta/i_<id>.png, quatro vistas por lugar em 2x2.

const LADO := Vector2i(960, 540)


func preparar(raiz: Node) -> void:
	var a := {}
	for s in OS.get_cmdline_user_args():
		if s.contains("="):
			a[s.get_slice("=", 0)] = s.substr(s.find("=") + 1)
	for f in Interface.get_children():
		if f is CanvasLayer or f is CanvasItem:
			f.visible = false
	var por_lugar := {}
	for v: String in a.vistas.split(";", false):
		por_lugar.get_or_add(v.get_slice(":", 0), []).append(v.get_slice(":", 1).split_floats(","))
	var cam := Camera3D.new()
	cam.fov = float(a.get("fov", "70"))
	raiz.add_child(cam)
	cam.make_current()
	for id: String in por_lugar:
		await _lugar(raiz, id, por_lugar[id], cam, a)


func _lugar(raiz: Node, id: String, vistas: Array, cam: Camera3D, a: Dictionary) -> void:
	Relogio.reiniciar(int(a.get("hora", "12")), 10)
	var cena: Node3D = load("res://interiores/%s.tscn" % id).instantiate()
	raiz.add_child(cena)
	var gente: Array[Node] = []
	for nome: String in a.get("gente", "").split(",", false):
		if cena.has_node("Pontos/" + nome):
			var g: Node3D = load("res://jogador/modelos/policial.glb").instantiate()
			raiz.add_child(g)
			g.global_transform = cena.get_node("Pontos/" + nome).global_transform * Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)
			gente.append(g)
	var folha := Image.create(LADO.x * 2, LADO.y * ceili(vistas.size() / 2.0), false, Image.FORMAT_RGB8)
	for i in vistas.size():
		if a.has("noite") and i == vistas.size() - 1:
			Relogio.reiniciar(22, 0)
			cena.call("_pela_hora")
		var v: PackedFloat64Array = vistas[i]
		cam.global_position = Vector3(v[0], v[1], v[2])
		cam.look_at(Vector3(v[3], v[4], v[5]))
		for q in (30 if i == 0 else 8):
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var im := get_viewport().get_texture().get_image()
		im.convert(Image.FORMAT_RGB8)
		im.resize(LADO.x, LADO.y, Image.INTERPOLATE_LANCZOS)
		folha.blit_rect(im, Rect2i(Vector2i.ZERO, LADO), Vector2i(i % 2, i / 2) * LADO)
		print("%s %d: %d draw calls, %d mil primitivas" % [id, i, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000])
	folha.save_png("%s/i_%s.png" % [a.pasta, id])
	for g in gente:
		g.queue_free()
	cena.queue_free()
	await get_tree().process_frame
