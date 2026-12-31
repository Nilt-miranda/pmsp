extends "res://testes/turno_vivo_base.gd"
## Pedaço 3 de 6 do turno das 7h às 19h, na velocidade normal do relógio.


func teste_das_11h_as_13h() -> void:
	await _pedaco("11h às 13h", 240)
