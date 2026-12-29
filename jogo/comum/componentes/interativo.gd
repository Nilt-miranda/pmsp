extends Area3D
## Objeto com que o jogador interage (tecla E). Camada 5, grupo "interativo".
## Use este componente em portas, camas, armários... ou implemente os mesmos três métodos no seu nó.

signal acionado(jogador: Node3D)

@export var texto := "Interagir"
@export var ativo := true
@export var raio := 0.0 ## > 0 cria sozinho uma esfera de colisão.


func _ready() -> void:
	add_to_group("interativo")
	collision_layer = 1 << 4
	collision_mask = 0
	monitoring = false
	if raio > 0.0:
		var c := CollisionShape3D.new()
		c.shape = SphereShape3D.new()
		c.shape.radius = raio
		add_child(c)


func pode_interagir(_jogador: Node3D) -> bool:
	return ativo


func texto_interacao(_jogador: Node3D) -> String:
	return texto


func interagir(jogador: Node3D) -> void:
	acionado.emit(jogador)
