extends Node3D
## ferramentas/jogo.py desempenho [fase=dia|noite] [rota=a|b] [segundos=20] [sem=npc,veiculo,sombra,interface,luzes]
## Partida real, câmera percorrendo as ruas a 20 m/s com o jogador junto (é em volta dele que o trânsito,
## os pedestres e os postes trabalham). Mede cada quadro e resume. `sem` desliga uma parte para achar o culpado.

const VELOCIDADE := 20.0
const AQUECIMENTO := 3.0
const ENGASGO_MS := 50.0
## Rota A: Jardim das Palmeiras, avenidas e Centro. Rota B: Vila Operária, avenida e Vila Aurora.
const ROTAS := {
	"a": [Vector3(-110, 0, 120), Vector3(0, 0, 120), Vector3(0, 0, 0), Vector3(120, 0, 0), Vector3(120, 0, -120)],
	"b": [Vector3(120, 0, 230), Vector3(120, 0, 120), Vector3(0, 0, 120), Vector3(0, 0, 0), Vector3(-120, 0, 0), Vector3(-120, 0, -60)],
}
const FASES := {"dia": {"hora": 14, "rota": "a"}, "noite": {"hora": 21, "rota": "b"}}

var _args := {}
var _camera: Camera3D
var _curva: Curve3D
var _andado := 0.0
var _seguir := false


func _ready() -> void:
	for s in OS.get_cmdline_user_args():
		if s.contains("="):
			_args[s.get_slice("=", 0)] = s.substr(s.find("=") + 1)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	# O Windows encolhe a janela para caber a barra de tarefas; assim a imagem é sempre desenhada em 1920x1080.
	get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
	get_window().content_scale_aspect = Window.CONTENT_SCALE_ASPECT_IGNORE
	get_window().content_scale_size = Vector2i(1920, 1080)
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	var inicio := Time.get_ticks_msec()
	add_child(load("res://cenas/principal.tscn").instantiate())
	await Jogo.novo_jogo("SOUZA")
	Mundo.sair_interior()
	Jogo.travar("desempenho")
	Jogo.jogador.collision_layer = 0 # o trânsito não freia por causa da medição
	_camera = Camera3D.new()
	_camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_camera)
	print("CARGA %.1f s | imagem %s | placa %s" % [(Time.get_ticks_msec() - inicio) / 1000.0,
		get_viewport().get_texture().get_size(), RenderingServer.get_video_adapter_name()])
	for fase in FASES:
		if _args.get("fase", fase) == fase:
			await _medir(fase)
	await Audio.encerrar()
	get_tree().quit()


func _medir(fase: String) -> void:
	Relogio.reiniciar(FASES[fase].hora, 0)
	_curva = Curve3D.new()
	for p in ROTAS[_args.get("rota", FASES[fase].rota)]:
		_curva.add_point(p)
	_andado = 0.0
	_seguir = true
	_posicionar(1.0)
	await get_tree().create_timer(AQUECIMENTO).timeout
	_desligar_partes()
	var vp := get_viewport().get_viewport_rid()
	var quadros := PackedFloat32Array()
	var lugares := PackedVector3Array()
	var nasceu: Array[Vector3i] = [] # npcs, veículos e nós no total: mostra o que entrou no quadro lento
	var soma := {"gpu": 0.0, "render_cpu": 0.0, "desenhos": 0.0, "primitivas": 0.0, "npc": 0.0, "veiculo": 0.0}
	var pior_script := 0.0
	var pior_fisica := 0.0
	var segundos := float(_args.get("segundos", "20"))
	var comeco := Time.get_ticks_usec()
	var antes := comeco
	while antes - comeco < segundos * 1e6:
		await get_tree().process_frame
		var agora := Time.get_ticks_usec()
		var delta := (agora - antes) / 1e6
		antes = agora
		quadros.append(delta * 1000.0)
		_andado += delta * VELOCIDADE
		_posicionar(1.0 - exp(-4.0 * delta))
		lugares.append(_camera.global_position)
		nasceu.append(Vector3i(get_tree().get_node_count_in_group("npc"), get_tree().get_node_count_in_group("veiculo"), get_tree().get_node_count()))
		soma.gpu += RenderingServer.viewport_get_measured_render_time_gpu(vp)
		soma.render_cpu += RenderingServer.viewport_get_measured_render_time_cpu(vp) + RenderingServer.get_frame_setup_time_cpu()
		soma.desenhos += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		soma.primitivas += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
		soma.npc += get_tree().get_node_count_in_group("npc")
		soma.veiculo += get_tree().get_node_count_in_group("veiculo")
		pior_script = maxf(pior_script, Performance.get_monitor(Performance.TIME_PROCESS))
		pior_fisica = maxf(pior_fisica, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS))
	_seguir = false
	_relatar(fase, quadros, lugares, nasceu, soma, pior_script, pior_fisica)
	if get_viewport().get_camera_3d() != _camera:
		print("  ATENÇÃO: outra câmera assumiu a tela; a medição não vale.")
	await RenderingServer.frame_post_draw
	if _args.has("saida"):
		get_viewport().get_texture().get_image().save_png("%s_%s.png" % [_args.saida, fase])


func _posicionar(giro: float) -> void:
	var d := minf(_andado, _curva.get_baked_length() - 0.1)
	var p := _curva.sample_baked(d)
	var frente := _curva.sample_baked(minf(d + 10.0, _curva.get_baked_length())) - p
	if frente.length() < 0.5:
		frente = -_camera.global_basis.z
	frente.y = 0.0
	frente = frente.normalized()
	var alvo := Basis.looking_at(frente)
	_camera.global_basis = _camera.global_basis.orthonormalized().slerp(alvo, giro)
	_camera.global_position = p + Vector3(0, 2.2, 0) + alvo.x * 2.0
	_camera.make_current()


## O jogador vai junto, 5 m à frente, para custar o que custa no jogo.
func _physics_process(_delta: float) -> void:
	if _seguir and is_instance_valid(Jogo.jogador):
		var frente := -_camera.global_basis.z
		var p := _camera.global_position + frente * 5.0
		Jogo.jogador.teleportar(Transform3D(_camera.global_basis, Vector3(p.x, 0.05, p.z)))


func _desligar_partes() -> void:
	for parte in _args.get("sem", "").split(",", false):
		match parte:
			"npc", "veiculo":
				for n in get_tree().get_nodes_in_group(parte):
					n.visible = false
					n.process_mode = Node.PROCESS_MODE_DISABLED
			"sombra":
				for l in find_children("*", "Light3D", true, false):
					l.shadow_enabled = false
			"luzes":
				for l in find_children("*", "OmniLight3D", true, false) + find_children("*", "SpotLight3D", true, false):
					l.visible = false
			"interface":
				Interface.visible = false
			_:
				print("  sem=%s: não conheço essa parte" % parte)


func _relatar(fase: String, quadros: PackedFloat32Array, lugares: PackedVector3Array,
		nasceu: Array[Vector3i], soma: Dictionary,
		pior_script: float, pior_fisica: float) -> void:
	var n := quadros.size()
	var total := 0.0
	var ordem := []
	for i in n:
		total += quadros[i]
		ordem.append(i)
	ordem.sort_custom(func(a: int, b: int) -> bool: return quadros[a] > quadros[b])
	var qtd := maxi(1, n / 100)
	var piores := 0.0
	for i in qtd:
		piores += quadros[ordem[i]]
	var media := 1000.0 * n / total
	var um_por_cento := 1000.0 * qtd / piores
	var engasgos := 0
	for q in quadros:
		engasgos += int(q > ENGASGO_MS)
	print("%s: %.0f FPS médio, %.0f no pior 1%% | alvo 60/45: %s%s" % [fase.to_upper(), media, um_por_cento,
		"ATINGIDO" if media >= 60.0 and um_por_cento >= 45.0 else "NÃO ATINGIDO",
		" | sem " + _args.sem if _args.has("sem") else ""])
	print("  quadro %.1f ms | GPU %.1f ms | desenho na CPU %.1f ms | pior script %.1f ms | pior física %.1f ms" % [
		total / n, soma.gpu / n, soma.render_cpu / n, pior_script * 1000.0, pior_fisica * 1000.0])
	print("  %d desenhos, %d mil primitivas, %d MB de vídeo, %.0f npcs, %.0f veículos (médias) | %d engasgos > %d ms" % [
		soma.desenhos / n, soma.primitivas / n / 1000, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576,
		soma.npc / n, soma.veiculo / n, engasgos, int(ENGASGO_MS)])
	for i in mini(3, n):
		var p := lugares[ordem[i]]
		var antes := nasceu[maxi(0, ordem[i] - 1)]
		var agora := nasceu[ordem[i]]
		print("  pior quadro %d: %.1f ms aos %.0f%% do trajeto, %s (%.0f, %.0f) | npcs %+d, veículos %+d, nós %+d" % [i + 1, quadros[ordem[i]],
			100.0 * ordem[i] / n, Mundo.endereco_em(p), p.x, p.z, agora.x - antes.x, agora.y - antes.y, agora.z - antes.z])
