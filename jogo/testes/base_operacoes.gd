extends "res://testes/caso.gd"
## Apoio dos testes de operações: partida na rua de serviço e respostas de um policial aplicado.

const Casos := preload("res://operacoes/casos.gd")
const SEXTA := 3 * 1440

var perguntas := {} ## título -> quantas vezes
var preferir := {} ## título -> texto da resposta


## Policial aplicado: motivo verdadeiro, bafômetro em todos, medida conforme a leitura.
func _responder(titulo: String, texto: String, opcoes: Array) -> int:
	perguntas[titulo] = perguntas.get(titulo, 0) + 1
	var livre := func(t: String) -> int:
		for i in opcoes.size():
			if opcoes[i].texto.begins_with(t) and opcoes[i].get("bloqueada", "") == "":
				return i
		return -1
	if preferir.has(titulo):
		return livre.call(preferir[titulo])
	var b: Node = Operacoes.controle()
	match titulo:
		"Motivo da parada":
			var sinais: Array = b.na_baia.caso.sinais
			return livre.call(Casos.dados().sinais[sinais[0]].motivo) if not sinais.is_empty() else 0
		"Fiscalização":
			for t in ["Pedir CNH", "Convidar", "Esperar 15", "Conduzir", "Autuar"]:
				if t == "Autuar" and not ("Infração" in texto or "Recusa" in texto or "vencido" in texto):
					continue
				var i: int = livre.call(t)
				if i >= 0:
					return i
			return livre.call("Liberar")
		"Quem tira o carro daqui?":
			return 0
		"Furou a blitz!":
			return 0
		"Qual é a placa?":
			return 0
	# Menus da abordagem completa: ordem clara, detém e encerra.
	for t in ["Deter", "Encerrar a abordagem", "Dar ordem", "Falar direto"]:
		var i: int = livre.call(t)
		if i >= 0:
			return i
	return livre.call("")


func _na_rua(minutos: int) -> void:
	await iniciar_partida()
	Relogio.minutos = minutos
	Mundo.sair_interior()
	Jogo.jogador.vestir(true)
	Quartel.em_servico = true
	Quartel.turno_atual = {"inicio": minutos - 60, "fim": minutos + 600, "posto": "patrulha"}
	Interface.responder_teste = _responder
	Abordagem.set("ritmo", 0.0)
	await quadros(5)


func _sobras() -> Array:
	var r := []
	for c in Operacoes.get_children():
		if not c.is_queued_for_deletion():
			r.append(c)
	if Jogo.principal and Jogo.principal.exterior.has_node("Operacao"):
		r.append("Operacao")
	return r
