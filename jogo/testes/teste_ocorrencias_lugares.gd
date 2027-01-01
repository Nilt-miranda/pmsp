extends "res://testes/ocorrencias_comum.gd"
## Casos do posto, do estacionamento, da quadra e da farmácia, do despacho ao BO.


func teste_furto_no_posto() -> void:
	await _varrer(["furto_comercio"], ["posto_sem_pagar"])


func teste_furto_na_farmacia() -> void:
	await _varrer(["furto_comercio"], ["farmacia"])


func teste_roubo_no_posto() -> void:
	await _varrer(["roubo_comercio"], ["saiu", "no_caixa"], Vector3(-97, 0, -9))
	igual(_ultimo.oc.dados.lugar, "posto", "no posto")


func teste_roubo_na_farmacia() -> void:
	await _varrer(["roubo_comercio"], ["saiu", "no_caixa"], Vector3(147, 0, -9))
	igual(_ultimo.oc.dados.lugar, "farmacia", "na farmácia")
