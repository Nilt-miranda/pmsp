extends RefCounted
## Opções do jogador: guarda em Salvamento.pasta() e aplica de verdade no motor.

const RESOLUCOES := [Vector2i(1280, 720), Vector2i(1366, 768), Vector2i(1600, 900), Vector2i(1920, 1080), Vector2i(2560, 1440), Vector2i(3840, 2160)]
const TEXTOS := [1.0, 1.15, 1.3]
const TEMPOS := [15.0, 30.0, 45.0]
const BUSES := {"vol_geral": "Master", "vol_efeitos": "Efeitos", "vol_ambiente": "Ambiente", "vol_radio": "Radio"}
const PADRAO := {
	"qualidade": 1, "resolucao": -1, "tela_cheia": true, "vsync": true,
	"vol_geral": 0.8, "vol_efeitos": 1.0, "vol_ambiente": 0.8, "vol_radio": 0.9,
	"sensibilidade": 1.0, "inverter_y": false, "texto": 0, "tempo": 1, "radio_completo": false}

var valores: Dictionary = PADRAO.duplicate()


func arquivo() -> String:
	return Salvamento.pasta() + "opcoes.cfg"


func ler() -> void:
	var c := ConfigFile.new()
	if c.load(arquivo()) != OK:
		return
	for k in PADRAO:
		var v: Variant = c.get_value("opcoes", k, PADRAO[k])
		if typeof(v) == typeof(PADRAO[k]):
			valores[k] = v
	valores.qualidade = clampi(valores.qualidade, 0, 2)
	valores.texto = clampi(valores.texto, 0, TEXTOS.size() - 1)
	valores.tempo = clampi(valores.tempo, 0, TEMPOS.size() - 1)
	valores.resolucao = clampi(valores.resolucao, -1, RESOLUCOES.size() - 1)


func gravar() -> void:
	var c := ConfigFile.new()
	for k in valores:
		c.set_value("opcoes", k, valores[k])
	c.save(arquivo())


func criar_buses() -> void:
	for k in BUSES:
		if AudioServer.get_bus_index(BUSES[k]) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, BUSES[k])


func aplicar_som() -> void:
	for k in BUSES:
		var i := AudioServer.get_bus_index(BUSES[k])
		if i >= 0:
			AudioServer.set_bus_volume_linear(i, valores[k])
			AudioServer.set_bus_mute(i, valores[k] <= 0.001)


func aplicar_jogo(janela: Window) -> void:
	janela.content_scale_factor = TEXTOS[valores.texto]
	Relogio.escala = TEMPOS[valores.tempo]


## "Média" repete o project.godot; "Baixa" e "Alta" mexem em sombra, serrilhado, detalhe e nitidez.
## Resolução escolhida: na janela é o tamanho dela; em tela cheia é a resolução em que o 3D é desenhado.
func aplicar_video(janela: Window, mexer_janela: bool) -> void:
	var q: int = valores.qualidade
	var tela := DisplayServer.screen_get_size(janela.current_screen)
	var res: Vector2i = tela if valores.resolucao < 0 else RESOLUCOES[valores.resolucao]
	if mexer_janela:
		if valores.tela_cheia:
			janela.mode = Window.MODE_FULLSCREEN
		else:
			janela.mode = Window.MODE_WINDOWED
			janela.size = res.min(tela - Vector2i(0, 80)) if valores.resolucao < 0 or res >= tela else res
			janela.move_to_center()
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if valores.vsync else DisplayServer.VSYNC_DISABLED)
		var escala := clampf(float(res.y) / maxf(1.0, tela.y), 0.35, 1.0) if valores.tela_cheia else 1.0
		escala *= [0.75, 1.0, 1.0][q]
		janela.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if escala < 0.99 else Viewport.SCALING_3D_MODE_BILINEAR
		janela.scaling_3d_scale = escala
	janela.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][q]
	janela.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if q == 0 else Viewport.SCREEN_SPACE_AA_DISABLED
	janela.mesh_lod_threshold = [4.0, 2.0, 1.0][q]
	janela.positional_shadow_atlas_size = [1024, 2048, 4096][q]
	janela.anisotropic_filtering_level = [Viewport.ANISOTROPY_2X, Viewport.ANISOTROPY_4X, Viewport.ANISOTROPY_16X][q]
	RenderingServer.directional_shadow_atlas_set_size([2048, 4096, 4096][q], true)
	var filtro: RenderingServer.ShadowQuality = [RenderingServer.SHADOW_QUALITY_HARD, RenderingServer.SHADOW_QUALITY_SOFT_LOW, RenderingServer.SHADOW_QUALITY_SOFT_HIGH][q]
	RenderingServer.directional_soft_shadow_filter_set_quality(filtro)
	RenderingServer.positional_soft_shadow_filter_set_quality(filtro)
