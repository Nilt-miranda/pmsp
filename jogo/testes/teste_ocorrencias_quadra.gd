extends "res://testes/ocorrencias_comum.gd"
## Quadra (briga e som alto) e cliente exaltado na farmácia, do despacho ao BO.


func teste_briga_na_quadra() -> void:
	await _varrer(["briga_bar"], ["quadra"])


func teste_som_na_quadra() -> void:
	await _varrer(["perturbacao"], ["quadra"])


func teste_cliente_exaltado() -> void:
	await _varrer(["perturbacao"], ["farmacia"])
