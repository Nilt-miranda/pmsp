extends Node3D
## Cena do menu: o policial parado na calçada do distrito ao amanhecer. Some quando a partida é montada.

var _camera: Camera3D
var _policial: Node3D
var _base := Transform3D.IDENTITY
var _t := 0.0


func _ready() -> void:
	Relogio.reiniciar(6, 20)
	add_child(load("res://mundo/exterior.tscn").instantiate())
	_policial = load("res://jogador/modelos/policial.glb").instantiate()
	add_child(_policial)
	_policial.position = Vector3(-122.2, 0.15, 114.5)
	var anim: AnimationPlayer = _policial.find_child("AnimationPlayer", true, false)
	if anim and anim.has_animation("Parado"):
		anim.get_animation("Parado").loop_mode = Animation.LOOP_LINEAR
		anim.play("Parado")
	_camera = Camera3D.new()
	_camera.fov = 34.0
	add_child(_camera)
	enquadrar(Vector3(-122.9, 1.45, 118.6), Vector3(-123.3, 1.35, 114.0))
	_camera.make_current()


## Câmera e policial de frente para ela, um pouco de lado.
func enquadrar(de: Vector3, para: Vector3) -> void:
	_camera.look_at_from_position(de, para)
	_base = _camera.transform
	var olhar := de - _policial.position
	_policial.rotation.y = atan2(olhar.x, olhar.z) + 0.35


func definir_nome(nome: String) -> void:
	Interface.por_tarja(_policial, nome if nome != "" else "SOUZA")


## Respiro leve da câmera na mão.
func _process(delta: float) -> void:
	_t += delta
	_camera.transform = _base * Transform3D(Basis.from_euler(Vector3(sin(_t * 0.31) * 0.004, sin(_t * 0.23) * 0.006, 0)), Vector3(sin(_t * 0.19) * 0.02, sin(_t * 0.27) * 0.01, 0))
