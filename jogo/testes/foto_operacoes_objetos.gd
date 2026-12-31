extends Node
## Bancada dos objetos da blitz, para conferir modelagem.


func preparar(raiz: Node) -> void:
	var amb := WorldEnvironment.new()
	amb.environment = Environment.new()
	amb.environment.background_mode = Environment.BG_COLOR
	amb.environment.background_color = Color("8fa3b0")
	amb.environment.ambient_light_color = Color.WHITE
	amb.environment.ambient_light_energy = 0.5
	raiz.add_child(amb)
	var sol := DirectionalLight3D.new()
	sol.rotation_degrees = Vector3(-48, 150, 0)
	sol.shadow_enabled = true
	raiz.add_child(sol)
	var chao := MeshInstance3D.new()
	chao.mesh = PlaneMesh.new()
	chao.mesh.size = Vector2(20, 20)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("3A3B3C")
	chao.material_override = m
	raiz.add_child(chao)
	var x := -2.6
	for nome in ["cone", "cavalete", "placa_blitz", "torre_luz"]:
		var o: Node3D = load("res://operacoes/modelos/%s.glb" % nome).instantiate()
		raiz.add_child(o)
		o.position = Vector3(-x, 0, 0)
		x += {"cone": 1.4, "cavalete": 1.8, "placa_blitz": 1.5, "torre_luz": 1.0}[nome]
	# Os dois de mão, ampliados 5x na frente.
	for i in 2:
		var o: Node3D = load("res://operacoes/modelos/%s.glb" % ["bafometro", "bastao"][i]).instantiate()
		raiz.add_child(o)
		o.scale = Vector3.ONE * 4.0
		o.position = Vector3(1.6 - i * 0.6, 0, -1.6)
