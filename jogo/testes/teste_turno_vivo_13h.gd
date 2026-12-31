extends "res://testes/turno_vivo_base.gd"
## Pedaço 4 de 6 do turno das 7h às 19h, na velocidade normal do relógio.


func teste_das_13h_as_15h() -> void:
	await _pedaco("13h às 15h", 360)
