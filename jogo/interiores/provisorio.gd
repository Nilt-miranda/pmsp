extends Node3D
## PROVISÓRIO — sala vazia com chão e porta de saída.

const Interativo := preload("res://comum/componentes/interativo.gd")


func _ready() -> void:
	var chao := StaticBody3D.new()
	var c := CollisionShape3D.new()
	c.shape = BoxShape3D.new()
	c.shape.size = Vector3(12, 0.2, 12)
	c.position.y = -0.1
	chao.add_child(c)
	var m := MeshInstance3D.new()
	m.mesh = BoxMesh.new()
	m.mesh.size = c.shape.size
	m.position.y = -0.1
	chao.add_child(m)
	add_child(chao)
	var luz := OmniLight3D.new()
	luz.position.y = 2.8
	luz.omni_range = 10
	add_child(luz)
	var p := Interativo.new()
	p.raio = 1.0
	p.texto = "Sair"
	p.position = Vector3(0, 1, 5)
	p.acionado.connect(func(_j): Mundo.sair_interior())
	add_child(p)
