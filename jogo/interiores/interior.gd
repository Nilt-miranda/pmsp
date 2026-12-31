extends Node3D
## Raiz de todo interior: porta de saída, luz conforme a hora, ambiente próprio e peças que giram.
## Cenas geradas por fontes_3d/interiores/cenas.py: mude a planta lá, não no .tscn.

const JANELA := preload("res://interiores/materiais/janela.tres")
const FONTE := preload("res://comum/fontes/OverpassMono.ttf")
const Interativo := preload("res://comum/componentes/interativo.gd")
const MESES := ["Janeiro", "Fevereiro", "Março", "Abril", "Maio", "Junho", "Julho", "Agosto", "Setembro", "Outubro", "Novembro", "Dezembro"]
const COR_DIA := Color(0.80, 0.88, 1.0)
const COR_TARDE := Color(1.0, 0.66, 0.40)

@export var id := ""
## Sala -> camada visual. Cada sala tem a sua, para a lâmpada não atravessar a parede.
@export var camadas := {}

static var _ambiente_de_fora: Environment

var _ambiente: Environment
var _folhinha: Label3D
var _escala: Label3D
var _retrato := -1.0 ## claridade + lâmpadas quando os reflexos foram feitos
var _energia := {}
var _acesa := {}
var _giram: Array[Node3D] = [] ## pás de teto, em torno de Y
var _giram_z: Array[Node3D] = [] ## ventilador de coluna, em torno do próprio eixo
var _ponteiros: Array[Node3D] = []


func _enter_tree() -> void:
	var mundo := get_world_3d()
	if mundo.environment == null or not mundo.environment.has_meta("interior"):
		_ambiente_de_fora = mundo.environment
	_ambiente = _criar_ambiente()
	mundo.environment = _ambiente


func _exit_tree() -> void:
	var mundo := get_world_3d()
	if mundo.environment == _ambiente:
		mundo.environment = _ambiente_de_fora


func _ready() -> void:
	$Porta.acionado.connect(func(_jogador: Node3D) -> void: Mundo.sair_interior())
	for m: Node in $Modelo.find_children("*", "MeshInstance3D", true, false):
		if m.name.begins_with("sala_") or m.name.begins_with("luz_"):
			var sala := m.name.get_slice("_", 1)
			(m as MeshInstance3D).layers = 1 << (int(camadas[sala]) - 1)
		elif m.name.begins_with("gira_"):
			_giram.append(m)
		elif m.name.begins_with("giraz_"):
			_giram_z.append(m)
		elif m.name.begins_with("ponteiro_"):
			_ponteiros.append(m)
			m.set_meta("base", m.basis)
		# Peça que se mexe não faz sombra: obrigaria a refazer o mapa de sombra das lâmpadas a cada quadro.
		if not m.name.begins_with("sala_") and m.name != "comum":
			(m as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for luz: Light3D in $Luzes.get_children():
		_energia[luz] = luz.light_energy
	for sala: String in camadas:
		_acesa[sala] = true
	for marca: Node3D in $Marcas.get_children():
		if marca.name.begins_with("folhinha"):
			_folhinha = _escrever(marca, 32, 0.0006)
			_folhinha.position.x = -0.5 * 0.0006 * FONTE.get_string_size(" D  S  T  Q  Q  S  S", HORIZONTAL_ALIGNMENT_LEFT, -1, 32).x
		elif marca.name.begins_with("escala"):
			_escala = _escrever(marca, 40, 0.0014)
			_escala.vertical_alignment = VERTICAL_ALIGNMENT_TOP
			_escala.line_spacing = 0.1063 / 0.0014 - FONTE.get_height(40)
		elif marca.name.begins_with("interruptor_"):
			_ligar_interruptor(marca)
	Relogio.minuto_passou.connect(func(_m: int) -> void: _pela_hora())
	Relogio.dia_passou.connect(func(_d: int) -> void: _virar_folhinha())
	_virar_folhinha()
	_pela_hora()


func _process(delta: float) -> void:
	for g in _giram:
		g.rotate_y(delta * 7.0)
	for g in _giram_z:
		g.rotate_object_local(Vector3.BACK, delta * 16.0)


## 0 = noite fechada, 1 = dia claro.
func claridade() -> float:
	var h := Relogio.hora_decimal()
	return smoothstep(5.3, 7.2, h) * (1.0 - smoothstep(17.3, 19.0, h))


func _luminaria(sala: String) -> MeshInstance3D:
	return $Modelo.find_child("luz_" + sala, true, false)


func acender(sala: String, sim: bool) -> void:
	_acesa[sala] = sim
	_pela_hora()


## Preenche o quadro de escala do batalhão, uma linha de texto por linha do quadro (até 9).
func definir_escala(linhas: PackedStringArray) -> void:
	if _escala:
		_escala.text = "\n".join(linhas.slice(0, 9))


func _escrever(marca: Node3D, tamanho: int, pixel: float) -> Label3D:
	var l := Label3D.new()
	l.font = FONTE
	l.font_size = tamanho
	l.pixel_size = pixel
	l.outline_size = 0
	l.modulate = Color("#1B1E21")
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	l.shaded = true
	l.double_sided = false
	l.visibility_range_end = 12.0
	marca.add_child(l)
	return l


func _virar_folhinha() -> void:
	if _folhinha == null:
		return
	var d := Relogio.data()
	var dias: int = [31, 29 if d.year % 4 == 0 else 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31][d.month - 1]
	var vazio := posmod(d.weekday - (d.day - 1), 7)
	var texto := "%s %d\n D  S  T  Q  Q  S  S\n" % [MESES[d.month - 1], d.year]
	for i in vazio + dias:
		texto += "   " if i < vazio else "%2d " % (i - vazio + 1)
		if i % 7 == 6:
			texto = texto.strip_edges(false, true) + "\n"
	_folhinha.text = texto.strip_edges(false, true)


func _ligar_interruptor(marca: Node3D) -> void:
	var sala := marca.name.trim_prefix("interruptor_")
	var i := Interativo.new()
	i.raio = 0.3
	i.texto = "Apagar a luz"
	i.acionado.connect(func(_jogador: Node3D) -> void:
		acender(sala, not _acesa[sala])
		i.texto = "Apagar a luz" if _acesa[sala] else "Acender a luz")
	marca.add_child(i)


func _pela_hora() -> void:
	var c := claridade()
	var h := Relogio.hora_decimal()
	for p in _ponteiros:
		var volta := h / 12.0 if p.name.begins_with("ponteiro_hora") else fmod(h, 1.0)
		p.basis = p.get_meta("base") * Basis(Vector3.BACK, -TAU * volta)
	var dourado := clampf(1.0 - absf(h - 17.6) / 1.4, 0.0, 1.0) + clampf(1.0 - absf(h - 6.4) / 1.0, 0.0, 1.0) * 0.6
	var tom := COR_DIA.lerp(COR_TARDE, dourado)
	JANELA.set_shader_parameter("claridade", c)
	JANELA.set_shader_parameter("tom", Color.WHITE.lerp(COR_TARDE, dourado * 0.6))
	var acesas := 0.0
	for luz: Light3D in _energia:
		if luz.name.begins_with("Janela"):
			luz.light_energy = _energia[luz] * c
			luz.light_color = tom
			luz.visible = c > 0.01
		else:
			var sim: bool = _acesa[luz.get_meta("sala")]
			luz.visible = sim
			_luminaria(luz.get_meta("sala")).set_instance_shader_parameter("energia", float(sim))
			acesas += float(sim)
	acesas /= maxf(1.0, camadas.size())
	_ambiente.ambient_light_color = Color(0.93, 0.95, 1.0).lerp(Color(1.0, 0.93, 0.84), 1.0 - c)
	_ambiente.ambient_light_energy = 0.10 + 0.22 * minf(acesas, 1.0) + 0.20 * c
	# Dentro da caixa do reflexo vale a luz ambiente dele, por sala.
	for r: ReflectionProbe in $Reflexos.get_children():
		r.ambient_color = _ambiente.ambient_light_color
		r.ambient_color_energy = 0.04 + 0.16 * float(_acesa[r.name.trim_prefix("Reflexo_")]) + 0.14 * c
	var retrato := c + acesas
	if absf(retrato - _retrato) > 0.2: # a luz mudou bastante: refaz a imagem dos espelhos e metais
		_retrato = retrato
		for r: ReflectionProbe in $Reflexos.get_children():
			r.max_distance = 18.0 if r.max_distance > 18.0 else 18.1


func _criar_ambiente() -> Environment:
	var e := Environment.new()
	e.set_meta("interior", true)
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.02, 0.02, 0.025)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.tonemap_mode = Environment.TONE_MAPPER_AGX
	e.tonemap_exposure = 1.0
	e.ssao_enabled = true
	e.ssao_radius = 0.7
	e.ssao_intensity = 1.6
	return e
