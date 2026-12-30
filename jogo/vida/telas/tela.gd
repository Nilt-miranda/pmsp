extends Control
## Base das telas da vida: abre com Interface.abrir_painel e devolve uma decisão. Fechar por fora vale null.

signal decidido(valor: Variant)

const Estilo := preload("res://interface/estilo.gd")
const Folha := preload("res://interface/folha.gd")

var _pronto := false


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = Estilo.tema()
	process_mode = Node.PROCESS_MODE_PAUSABLE


func decidir(valor: Variant) -> void:
	if _pronto:
		return
	_pronto = true
	decidido.emit(valor)


func _exit_tree() -> void:
	decidir(null)


func _unhandled_input(evento: InputEvent) -> void:
	if evento.is_action_pressed("pausar"):
		get_viewport().set_input_as_handled()
		decidir(null)
