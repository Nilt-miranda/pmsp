extends "res://testes/ocorrencias_comum.gd"


func teste_veiculo_localizado() -> void:
	await _varrer(["veiculo_localizado"])


func teste_acidente_transito() -> void:
	await _varrer(["acidente_transito"])
