extends "res://comum/componentes/interativo.gd"
## Ponto do batalhão ou colega com quem falar: texto e disponibilidade calculados na hora.

var texto_vivo: Callable ## () -> String
var pode: Callable ## () -> bool


func pode_interagir(_jogador: Node3D) -> bool:
	return ativo and (not pode.is_valid() or pode.call())


func texto_interacao(_jogador: Node3D) -> String:
	return texto_vivo.call() if texto_vivo.is_valid() else texto
