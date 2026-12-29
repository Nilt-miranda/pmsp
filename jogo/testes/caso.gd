extends Node

var erros: Array[String] = []


func conferir(condicao: bool, mensagem: String) -> void:
	if not condicao:
		erros.append(mensagem)


func igual(obtido: Variant, esperado: Variant, mensagem: String) -> void:
	conferir(obtido == esperado, "%s: esperado %s, veio %s" % [mensagem, esperado, obtido])


## Partida completa em memória (cena principal, sem menu). Já com o jogador em casa.
func iniciar_partida() -> void:
	var p: Node = load("res://cenas/principal.tscn").instantiate()
	add_child(p)
	await Jogo.novo_jogo("TESTE")
	await quadros(3)


func quadros(n: int) -> void:
	for i in n:
		await get_tree().physics_frame
