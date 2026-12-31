extends "res://testes/turno_vivo_base.gd"
## Pedaço 2 de 6 do turno das 7h às 19h, na velocidade normal do relógio.


func teste_das_09h_as_11h() -> void:
	await _pedaco("09h às 11h", 120)
