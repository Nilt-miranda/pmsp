extends "res://testes/turno_vivo_base.gd"
## Pedaço 5 de 6 do turno das 7h às 19h, na velocidade normal do relógio.


func teste_das_15h_as_17h() -> void:
	await _pedaco("15h às 17h", 480)
