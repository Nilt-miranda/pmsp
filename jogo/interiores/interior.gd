extends Node3D
## Raiz de todo interior: porta de saída, luz conforme a hora, ambiente próprio e peças que giram.
## Cenas geradas por fontes_3d/interiores/cenas.py: mude a planta lá, não no .tscn.

const JANELA := preload("res://interiores/materiais/janela.tres")
## Casas com interruptor; nos outros lugares a luz fica acesa.
const COM_INTERRUPTOR := ["casa"]
const COR_DIA := Color(0.80, 0.88, 1.0)
const COR_TARDE := Color(1.0, 0.66, 0.40)

@export var id := ""
## Sala -> camada visual. Cada sala tem a sua, para a lâmpada não atravessar a parede.
@export var camadas := {}

static var _ambiente_de_fora: Environment

var _ambiente: Environment
var _energia := {}
var _acesa := {}
var _giram: Array[Node3D] = []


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
		if m.name.begins_with("sala_"):
			var sala := m.name.trim_prefix("sala_")
			(m as MeshInstance3D).layers = 1 << (int(camadas[sala]) - 1)
		elif m.name.begins_with("gira_"):
			_giram.append(m)
	for luz: Light3D in $Luzes.get_children():
		_energia[luz] = luz.light_energy
	for sala: String in camadas:
		_acesa[sala] = true
	Relogio.minuto_passou.connect(func(_m: int) -> void: _pela_hora())
	_pela_hora()


func _process(delta: float) -> void:
	for g in _giram:
		g.rotate_y(delta * 7.0)


## 0 = noite fechada, 1 = dia claro.
func claridade() -> float:
	var h := Relogio.hora_decimal()
	return smoothstep(5.3, 7.2, h) * (1.0 - smoothstep(17.3, 19.0, h))


func acender(sala: String, sim: bool) -> void:
	_acesa[sala] = sim
	_pela_hora()


func _pela_hora() -> void:
	var c := claridade()
	var h := Relogio.hora_decimal()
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
			acesas += float(sim)
	acesas /= maxf(1.0, camadas.size())
	_ambiente.ambient_light_color = Color(0.93, 0.95, 1.0).lerp(Color(1.0, 0.93, 0.84), 1.0 - c)
	_ambiente.ambient_light_energy = 0.10 + 0.22 * minf(acesas, 1.0) + 0.20 * c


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
