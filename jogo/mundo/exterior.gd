extends Node3D
## PROVISÓRIO — o agente `mundo` substitui.

const Interativo := preload("res://comum/componentes/interativo.gd")


func _ready() -> void:
	var sol := DirectionalLight3D.new()
	sol.rotation_degrees = Vector3(-50, 30, 0)
	add_child(sol)
	var chao := StaticBody3D.new()
	var f := CollisionShape3D.new()
	f.shape = WorldBoundaryShape3D.new()
	chao.add_child(f)
	var m := MeshInstance3D.new()
	m.mesh = PlaneMesh.new()
	m.mesh.size = Vector2(524, 524)
	chao.add_child(m)
	add_child(chao)
	for id in Dados.mapa().lugares:
		var l := Dados.lugar(id)
		if not l.interior:
			continue
		var a := Interativo.new()
		a.raio = 1.2
		a.texto = "Entrar: " + l.nome
		a.position = Dados.vetor(l.porta) + Vector3.UP
		a.acionado.connect(func(_j): Mundo.entrar_interior(id))
		add_child(a)
