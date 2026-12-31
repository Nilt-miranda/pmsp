extends "res://testes/ocorrencias_comum.gd"


func teste_violencia_domestica() -> void:
	await _varrer(["violencia_domestica"])


func teste_atitude_suspeita() -> void:
	await _varrer(["atitude_suspeita"])


## Quem ainda não foi ouvido vai embora: a ocorrência continua tendo fim.
func teste_companheiro_vai_embora() -> void:
	await _partida()
	_modo = "completo"
	if await _chegar("violencia_domestica", "discussao", 0):
		Ocorrencias.roteiro.escapou("autor")
		if await _jogar_cena("companheiro foi embora"):
			await _terminar("companheiro foi embora")
