extends "res://testes/turno_vivo_base.gd"
## Pedaço 6 de 6 do turno das 7h às 19h, na velocidade normal do relógio.


func teste_das_17h_as_19h() -> void:
	await _pedaco("17h às 19h", 600)
