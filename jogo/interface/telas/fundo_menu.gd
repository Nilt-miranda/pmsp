extends Node3D
## Cena do menu: o policial parado na calçada do distrito ao amanhecer. Some quando a partida é montada.

var _camera: Camera3D
var _luz: OmniLight3D
var _policial: Node3D
var _viatura: Node3D
var _base := Transform3D.IDENTITY
var _t := 0.0


func _ready() -> void:
	Relogio.reiniciar(6, 20)
	add_child(load("res://mundo/exterior.tscn").instantiate())
	_policial = load("res://jogador/modelos/policial.glb").instantiate()
	add_child(_policial)
	var anim: AnimationPlayer = _policial.find_child("AnimationPlayer", true, false)
	if anim and anim.has_animation("Parado"):
		anim.get_animation("Parado").loop_mode = Animation.LOOP_LINEAR
		anim.play("Parado")
	# De frente para a câmera, encostada na guia da avenida.
	_viatura = Veiculos.criar("viatura_sw4", Transform3D(Basis.IDENTITY, Vector3(6.6, 0.1, 30.5)))
	_camera = Camera3D.new()
	_camera.fov = 34.0
	add_child(_camera)
	# Luz de padaria aberta: tira o rosto da sombra sem apagar o amanhecer.
	_luz = OmniLight3D.new()
	_luz.light_color = Color("#FFD9A8")
	_luz.light_energy = 2.2
	_luz.omni_range = 7.0
	_luz.shadow_enabled = false
	add_child(_luz)
	enquadrar(Vector3(8.9, 0.15, 25.8), Vector3(10.2, 1.35, 21.8), Vector3(9.6, 1.35, 26.0))
	_camera.make_current()


## Policial de frente para a câmera, um pouco de lado.
func enquadrar(policial: Vector3, de: Vector3, para: Vector3) -> void:
	_policial.position = policial
	_camera.look_at_from_position(de, para)
	_base = _camera.transform
	_luz.position = de + _camera.basis * Vector3(-1.6, 1.0, 0.4)
	var olhar := de - policial
	_policial.rotation.y = atan2(olhar.x, olhar.z) + 0.3


func _exit_tree() -> void:
	if is_instance_valid(_viatura):
		Veiculos.remover(_viatura)


func definir_nome(nome: String) -> void:
	Interface.por_tarja(_policial, nome if nome != "" else "SOUZA")


## Respiro leve da câmera na mão.
func _process(delta: float) -> void:
	_t += delta
	_camera.transform = _base * Transform3D(Basis.from_euler(Vector3(sin(_t * 0.31) * 0.004, sin(_t * 0.23) * 0.006, 0)), Vector3(sin(_t * 0.19) * 0.02, sin(_t * 0.27) * 0.01, 0))
