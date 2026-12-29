extends Node
## CONTRATO do agente `abordagem`: abordar pessoas e veículos, conversa, busca, algema, decisão.

var em_andamento := false


## Tecla F com alguém/veículo na mira chama isto. alvo: nó de NPC ou de veículo.
## contexto: {"ocorrencia": oc, "motivo": String, "blitz": bool}
## Devolve {"decisao": "liberado"|"detido"|"autuado"|"fugiu"|"luta", "correto": bool, "excessos": int, "achados": []}
func abordar(alvo: Node3D, contexto: Dictionary = {}) -> Dictionary:
	var r := {"decisao": "liberado", "correto": true, "excessos": 0, "achados": []}
	Eventos.abordagem_iniciada.emit(alvo)
	Eventos.abordagem_encerrada.emit(alvo, r)
	return r


func exportar() -> Dictionary:
	return {}


func importar(_d: Dictionary) -> void:
	pass
