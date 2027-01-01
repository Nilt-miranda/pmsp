extends Node
## Várias vistas do distrito numa rodada só, em folhas de 2 x 3.
## jogo.py foto capturas/mundo/fim.png --so=mundo cena=res://mundo/exterior.tscn codigo=res://testes/foto_mundo.gd [vistas=rua,noite]

const Planta := preload("res://mundo/planta.gd")
const Quadras := preload("res://mundo/quadras.gd")
const Mobiliario := preload("res://mundo/mobiliario.gd")
## Esquinas fotografadas de perto: cruzamento [i, j] e canto [x, z]. Vistas "esquinas_dia" e "esquinas_noite".
const ESQUINAS := [[1, 1, 1, 1], [2, 2, 1, -1], [2, 1, -1, 1], [4, 3, -1, 1], [3, 3, -1, -1], [0, 0, 1, 1]]
## Lugares abertos da 0.4, da rua e de dentro. Vistas "novos_dia" e "novos_noite".
const NOVOS := [[Vector3(-76, 1.9, 3), Vector3(-98, 3, -16)], [Vector3(-123, 1.9, -6), Vector3(-98, 2.6, -21)], [Vector3(-90, 1.75, -17), Vector3(-101, 1.9, -29)],
	[Vector3(47, 1.9, -117), Vector3(60, 1.6, -138)], [Vector3(171, 2.0, 121), Vector3(186, 2, 100)], [Vector3(138, 1.9, 3), Vector3(148, 3, -11)]]
## Os mesmos do alto e por dentro: "novos_alto".
const NOVOS_ALTO := [[Vector3(-70, 22, 14), Vector3(-98, 0, -22)], [Vector3(40, 26, -98), Vector3(58, 0, -140)], [Vector3(160, 20, 128), Vector3(183, 0, 100)],
	[Vector3(58, 1.75, -130), Vector3(50, 1.2, -150)], [Vector3(183, 1.75, 109), Vector3(170, 1.6, 98)], [Vector3(174, 1.75, 104), Vector3(184, 1.5, 91)]]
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
	var quais := PackedStringArray(VISTAS.keys() + ["esquinas_dia", "esquinas_noite"])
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
	var vistas := VISTAS.duplicate()
	for hora: int in [10, 21]:
		vistas["esquinas_dia" if hora == 10 else "esquinas_noite"] = ESQUINAS.map(func(e: Array) -> Array: return _esquina(e, hora))
	for par: Array in [["novos_dia", NOVOS, 10], ["novos_noite", NOVOS, 21], ["novos_alto", NOVOS_ALTO, 15]]:
		vistas[par[0]] = par[1].map(func(v: Array) -> Array: return [par[2], v[0], v[1]])
	if quais.has("placas"):
		Mundo.sair_interior()
		vistas["placas"] = _frente_e_verso()
	if OS.get_cmdline_user_args().has("sem_novos=1"):
		# A mesma vista sem os lugares da 0.4, para comparar o custo.
		for id: String in ["posto", "estacionamento", "quadra", "farmacia"]:
			Dados.mapa().lugares.erase(id)
		for f in _raiz.get_children():
			if f.scene_file_path == "res://mundo/exterior.tscn":
				f.free()
		add_child(load("res://mundo/exterior.tscn").instantiate())
	for nome in quais:
		var folha := Image.create_empty(960 * 2, 540 * 3, false, Image.FORMAT_RGB8)
		for i in 6:
			var v: Array = vistas[nome][i]
			Relogio.reiniciar(v[0], 1 + i)
			cam.global_position = v[1]
			cam.look_at(v[2])
			cam.make_current()
			if v.size() > 3:
				Jogo.jogador.teleportar(Transform3D(Basis.looking_at(v[3] - v[1]), v[3]))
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


## Da pista, na altura dos olhos, olhando para o poste das placas de rua daquele canto.
func _esquina(e: Array, hora: int) -> Array:
	var ns: Dictionary = Planta.ns()[e[0]]
	var lo: Dictionary = Planta.lo()[e[1]]
	var poste := Vector3(ns.x + e[2] * (ns.largura / 2.0 + 2.1), 2.5, lo.z + e[3] * (lo.largura / 2.0 + 0.55))
	return [hora, Vector3(poste.x - e[2] * 2.6, 1.9, poste.z - e[3] * 2.4), poste]


## Vista "placas": orelhão, PARE e placa de rua, cada um de frente e de costas, com o jogador ao lado para comparar o tamanho (pede partida=1 no lugar de cena=).
func _frente_e_verso() -> Array:
	var quadras := Quadras.new()
	quadras.planejar()
	Mobiliario.new().planejar(quadras)
	var saida := []
	for peca: String in ["orelhao", "pare", "poste_placa"]:
		var t := Transform3D()
		for chave: String in quadras.kit._lotes:
			if chave.get_slice("|", 0) == peca:
				t = quadras.kit._lotes[chave][0][0]
				break
		for lado: float in [1.0, -1.0]:
			# Na frente do orelhão e da placa de rua a parede está perto: a câmera chega mais e olha de lado.
			var de := Vector3(0.9, 1.6, 4.0 * lado) if lado < 0.0 or peca == "pare" else (Vector3(-0.7, 1.5, 1.8) if peca == "orelhao" else Vector3(-2.2, 1.6, 1.7))
			saida.append([10, t * de, t * Vector3(0.3, 1.5, 0), t * Vector3(0.9, 0.05, 0)])
	return saida
