extends "res://testes/caso.gd"
## Apoio dos testes da carreira: respostas por texto, passar dias, ocorrência pronta.

const DIA := 1440
var _punicoes: Array = []


func _init() -> void:
	limite_segundos = 120.0


func _partida() -> void:
	await iniciar_partida()
	Carreira.automatico = false
	Eventos.punicao_aplicada.connect(_anotar)


func _anotar(p: Dictionary) -> void:
	_punicoes.append(p)


func _exit_tree() -> void:
	if Eventos.punicao_aplicada.is_connected(_anotar):
		Eventos.punicao_aplicada.disconnect(_anotar)
	Carreira.automatico = false
	Carreira.bar.resultado_teste = ""
	Interface.responder_teste = Callable()


## Responde pelo começo do texto da opção; o que não estiver na lista vai na primeira.


func _responder(preferidas: Array) -> void:
	Interface.responder_teste = func(_t: String, _x: String, opcoes: Array) -> int:
		for p: String in preferidas:
			for i in opcoes.size():
				if opcoes[i].texto.begins_with(p) and opcoes[i].get("bloqueada", "") == "":
					return i
		return 0


func _pular(dias: float) -> void:
	for h in roundi(dias * 24.0):
		Relogio.minutos += 60
		Carreira._ao_hora(0)
		if (Relogio.minutos / 60) % 24 == 0:
			Carreira._ao_dia(0)


func _ocorrencia(nota: float, detidos: int = 0, bairro: String = "centro") -> void:
	Eventos.ocorrencia_encerrada.emit({"id": 1, "tipo": "furto", "natureza": "Furto em comércio", "bairro": bairro},
		{"exito": nota >= 60.0, "nota": nota, "detidos": detidos, "resumo": ""})
