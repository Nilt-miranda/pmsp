extends "res://testes/turno_vivo_base.gd"
## Pedaço 1 de 6 do turno das 7h às 19h, na velocidade normal do relógio.


func teste_das_07h_as_09h() -> void:
	await _pedaco("07h às 09h", 0)
