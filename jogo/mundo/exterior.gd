extends Node3D
## O distrito visto da rua. Monta tudo por código a partir do mapa.json e do kit de peças.

const Interativo := preload("res://comum/componentes/interativo.gd")
const Planta := preload("res://mundo/planta.gd")
const Chao := preload("res://mundo/chao.gd")
const Ceu := preload("res://mundo/ceu.gd")
const Mobiliario := preload("res://mundo/mobiliario.gd")
const Luzes := preload("res://mundo/luzes.gd")
const Quadras := preload("res://mundo/quadras.gd")

var ceu: Ceu


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var ruido: Texture2D = load("res://mundo/texturas/ruido.png")
	var mat_rua := _material("res://mundo/shaders/rua.gdshader", ruido)
	var mat_piso := _material("res://mundo/shaders/piso.gdshader", ruido)
	var mat_kit := _material("res://mundo/shaders/kit.gdshader", ruido)
	var mat_folha := _material("res://mundo/shaders/folha.gdshader", ruido)
	mat_folha.set_shader_parameter("folha", load("res://mundo/texturas/folha.png"))
	var quadras := Quadras.new()
	quadras.planejar()
	var mobiliario := Mobiliario.new()
	mobiliario.planejar(quadras)
	Chao.montar(self, mat_rua, mat_piso, quadras.rebaixos)
	quadras.kit.montar(self, mat_kit, mat_folha)
	var mat_placa := _material("res://mundo/shaders/placa.gdshader", null)
	mat_placa.set_shader_parameter("atlas", load("res://mundo/texturas/placas.png"))
	mobiliario.montar(self, mat_placa, mat_piso)
	ceu = Ceu.new()
	ceu.name = "Ceu"
	add_child(ceu)
	ceu.preparar([mat_rua, mat_piso, mat_kit, mat_placa], ruido)
	var luzes := Luzes.new()
	luzes.name = "Luzes"
	add_child(luzes)
	luzes.preparar(mobiliario.lampadas, mobiliario.lentes, ceu)
	_portas()
	Eventos.interior_entrou.connect(func(_id: String) -> void: ceu.modo_interno(true))
	Eventos.interior_saiu.connect(func(_id: String) -> void: ceu.modo_interno(false))


static func _material(caminho: String, ruido: Texture2D) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(caminho)
	if ruido:
		m.set_shader_parameter("ruido", ruido)
	return m


func _portas() -> void:
	for id: String in Dados.mapa().lugares:
		var l := Dados.lugar(id)
		if not l.interior:
			continue
		var a := Interativo.new()
		a.raio = 1.2
		a.texto = "Entrar: " + l.nome
		a.position = Dados.vetor(l.porta) + Vector3.UP
		a.acionado.connect(func(_j: Node3D) -> void: Mundo.entrar_interior(id))
		add_child(a)
