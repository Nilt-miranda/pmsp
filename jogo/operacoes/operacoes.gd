extends Node
## CONTRATO do agente `operacoes`: blitz (21h–01h), ROCAM (motos, perseguição).

var atual := "" ## "", "blitz", "rocam"


func iniciar_blitz(ponto: String = "") -> void:
	atual = "blitz"
	Eventos.operacao_iniciada.emit("blitz")


func iniciar_rocam() -> void:
	atual = "rocam"
	Eventos.operacao_iniciada.emit("rocam")


func encerrar() -> void:
	Eventos.operacao_encerrada.emit(atual, {})
	atual = ""


func exportar() -> Dictionary:
	return {"atual": atual}


func importar(d: Dictionary) -> void:
	atual = d.get("atual", "")
