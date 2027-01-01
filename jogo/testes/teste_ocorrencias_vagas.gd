extends "res://testes/ocorrencias_comum.gd"
## Estacionamento: furto de dentro do carro e o dono que esqueceu a vaga, do despacho ao BO.


func teste_furto_veiculo() -> void:
	await _varrer(["furto_veiculo"], ["vidro", "longe", "esqueceu"])
