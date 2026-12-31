extends "res://testes/ocorrencias_comum.gd"


func teste_furto_comercio() -> void:
	await _varrer(["furto_comercio"])


func teste_roubo_pedestre() -> void:
	await _varrer(["roubo_pedestre"])
