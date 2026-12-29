extends Node

## Tempo real máximo de cada teste deste arquivo (troque no _init do seu teste se precisar).
var limite_segundos := 90.0
var erros: Array[String] = []
var erros_esperados: Array[String] = []


func conferir(condicao: bool, mensagem: String) -> void:
	if not condicao:
		erros.append(mensagem)


func igual(obtido: Variant, esperado: Variant, mensagem: String) -> void:
	conferir(obtido == esperado, "%s: esperado %s, veio %s" % [mensagem, esperado, obtido])


## O teste vai provocar de propósito um erro de console que contém `trecho`.
func espera_erro(trecho: String) -> void:
	erros_esperados.append(trecho)


## Partida completa em memória (cena principal, sem menu). Já com o jogador em casa.
func iniciar_partida() -> void:
	var p: Node = load("res://cenas/principal.tscn").instantiate()
	add_child(p)
	await Jogo.novo_jogo("TESTE")
	await quadros(3)


func quadros(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


## Espera `condicao` virar verdade, até `segundos` de jogo. Devolve se virou.
func ate(condicao: Callable, segundos: float = 5.0) -> bool:
	for i in int(segundos * Engine.physics_ticks_per_second):
		if condicao.call():
			return true
		await get_tree().physics_frame
	return condicao.call()
