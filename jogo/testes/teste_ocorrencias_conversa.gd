extends "res://testes/ocorrencias_comum.gd"


func teste_violencia_domestica() -> void:
	await _varrer(["violencia_domestica"])


func teste_atitude_suspeita() -> void:
	await _varrer(["atitude_suspeita"])
