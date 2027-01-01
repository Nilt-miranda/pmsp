extends "res://testes/ocorrencias_comum.gd"
## Casos do posto, do estacionamento, da quadra e da farmácia, do despacho ao BO.


func teste_furto_no_posto() -> void:
	await _varrer(["furto_comercio"], ["posto_sem_pagar"])


func teste_furto_na_farmacia() -> void:
	await _varrer(["furto_comercio"], ["farmacia"])
