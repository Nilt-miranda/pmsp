extends Node3D
## Sol, céu, bruma e a hora das luzes, conforme Relogio.hora_decimal().

## Hora -> [topo, horizonte, brilho do sol, nuvem, cor da luz, força da luz, energia ambiente]
const QUADROS := [
	[0.0, "#0a0d16", "#2a2420", "#000000", "#1b1a1c", "#8fa6d8", 0.16, 1.0],
	[5.0, "#121a2b", "#3a3236", "#40241a", "#25222a", "#8fa6d8", 0.16, 1.0],
	[6.0, "#41608c", "#d79a72", "#ff8a4a", "#a98a86", "#ffb27a", 0.45, 0.7],
	[7.2, "#5f8cbb", "#cfc6b4", "#ffd09a", "#d8cfc6", "#ffdcb4", 1.15, 0.95],
	[10.0, "#5288c2", "#b9c9d3", "#fff0d8", "#eceeee", "#fff3e2", 1.65, 1.0],
	[14.5, "#5288c2", "#bccad2", "#fff0d8", "#eeeeec", "#fff1dc", 1.65, 1.0],
	[16.6, "#5a86b8", "#d2c3a6", "#ffd296", "#eedcc4", "#ffd9a0", 1.35, 0.95],
	[17.7, "#50658f", "#e59a5c", "#ff8a3c", "#c98f74", "#ff9a55", 0.75, 0.75],
	[18.5, "#26304e", "#9a5e4c", "#c0502a", "#5d4650", "#c98a80", 0.16, 0.85],
	[19.4, "#0e1424", "#3b2c26", "#201008", "#221f24", "#8fa6d8", 0.16, 1.0],
	[24.0, "#0a0d16", "#2a2420", "#000000", "#1b1a1c", "#8fa6d8", 0.16, 1.0]]

var sol: DirectionalLight3D
var ambiente: Environment
## 0 = dia claro, 1 = noite fechada.
var noite := 0.0
var _ceu: ShaderMaterial
var _materiais: Array[ShaderMaterial] = []
var _ultimo := -1
var _espera := 0.0


func preparar(materiais: Array[ShaderMaterial], ruido: Texture2D) -> void:
	_materiais = materiais
	_ceu = ShaderMaterial.new()
	_ceu.shader = preload("res://mundo/shaders/ceu.gdshader")
	_ceu.set_shader_parameter("ruido", ruido)
	ambiente = Environment.new()
	ambiente.background_mode = Environment.BG_SKY
	ambiente.sky = Sky.new()
	ambiente.sky.sky_material = _ceu
	ambiente.sky.radiance_size = Sky.RADIANCE_SIZE_128
	ambiente.sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	ambiente.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	ambiente.ambient_light_sky_contribution = 0.55
	ambiente.tonemap_mode = Environment.TONE_MAPPER_AGX
	ambiente.tonemap_exposure = 1.25
	ambiente.ssao_enabled = true
	ambiente.ssao_radius = 1.4
	ambiente.ssao_intensity = 1.6
	ambiente.adjustment_enabled = true
	ambiente.adjustment_contrast = 1.06
	ambiente.adjustment_saturation = 1.0
	ambiente.fog_enabled = true
	ambiente.fog_mode = Environment.FOG_MODE_DEPTH
	ambiente.fog_depth_begin = 40.0
	ambiente.fog_depth_end = 620.0
	ambiente.fog_depth_curve = 1.0
	ambiente.fog_density = 0.55
	ambiente.fog_sky_affect = 0.0
	var we := WorldEnvironment.new()
	we.environment = ambiente
	add_child(we)
	sol = DirectionalLight3D.new()
	sol.shadow_enabled = true
	sol.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sol.directional_shadow_max_distance = 90.0
	sol.directional_shadow_split_1 = 0.25
	sol.directional_shadow_blend_splits = false
	sol.shadow_bias = 0.05
	sol.shadow_normal_bias = 2.2
	sol.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	add_child(sol)
	atualizar()


func _process(delta: float) -> void:
	_espera -= delta
	if Relogio.minutos != _ultimo and _espera <= 0.0:
		_espera = 0.3
		atualizar()


## Fora da rua (interiores) o céu sai de cena e sobra uma luz neutra fraca.
func modo_interno(sim: bool) -> void:
	ambiente.background_mode = Environment.BG_COLOR if sim else Environment.BG_SKY
	ambiente.background_color = Color("#0d0e10")
	ambiente.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR if sim else Environment.AMBIENT_SOURCE_SKY
	ambiente.ambient_light_color = Color("#cfd2d6")
	ambiente.ambient_light_energy = 0.35
	ambiente.fog_enabled = not sim
	if not sim:
		atualizar()


func atualizar() -> void:
	_ultimo = Relogio.minutos
	var h := Relogio.hora_decimal()
	var i := 0
	while QUADROS[i + 1][0] <= h:
		i += 1
	var t: float = (h - QUADROS[i][0]) / (QUADROS[i + 1][0] - QUADROS[i][0])
	var c: Array = []
	for k in range(1, 6):
		c.append(Color(QUADROS[i][k]).lerp(Color(QUADROS[i + 1][k]), t))
	var forca := lerpf(QUADROS[i][6], QUADROS[i + 1][6], t)
	noite = maxf(smoothstep(17.6, 18.6, h), 1.0 - smoothstep(5.6, 6.5, h))
	# Nasce às 6h a leste, passa ao norte (hemisfério sul), some às 18h a oeste.
	var ang := (h - 6.0) / 12.0 * PI
	var dir := Vector3(cos(ang), sin(ang) * 0.92, -0.38 - 0.2 * sin(ang)).normalized()
	_ceu.set_shader_parameter("sol_dir", dir)
	if dir.y < 0.07:
		var lua := Vector3(-0.35, 0.8, 0.45).normalized()
		dir = lua if h > 18.4 or h < 5.7 else Vector3(dir.x, 0.07, dir.z).normalized()
	sol.basis = Basis.looking_at(-dir, Vector3.UP if absf(dir.y) < 0.98 else Vector3.BACK)
	sol.light_color = c[4]
	sol.light_energy = forca
	var nomes := ["topo", "horizonte", "brilho", "nuvem"]
	for k in 4:
		_ceu.set_shader_parameter(nomes[k], c[k])
	_ceu.set_shader_parameter("noite", noite)
	ambiente.ambient_light_energy = lerpf(QUADROS[i][7], QUADROS[i + 1][7], t)
	var gris: float = (c[1] as Color).get_luminance()
	ambiente.ambient_light_color = (c[1] as Color).lerp(Color(gris, gris, gris), 0.4).lightened(0.12)
	ambiente.fog_light_color = c[1]
	ambiente.fog_light_energy = 0.85
	var janelas := 0.0
	if h >= 17.5:
		janelas = lerpf(0.55, 0.3, smoothstep(21.5, 24.0, h)) * smoothstep(17.5, 19.0, h)
	elif h < 7.0:
		janelas = lerpf(0.1, 0.3, smoothstep(4.5, 6.0, h)) * (1.0 - smoothstep(6.2, 7.0, h))
	for m in _materiais:
		m.set_shader_parameter("noite", noite)
		m.set_shader_parameter("janelas", janelas)
