extends Node
## CONTRATO do agente `ocorrencias`: geração por bairro/horário, roteiro de cada tipo, relatório (BO).
##
## oc = {"id": int, "tipo": String, "natureza": String, "pos": Vector3, "endereco": String, "bairro": String,
##       "prioridade": 1..3, "criada": min, "prazo": min, "estado": "nova|aceita|no_local|encerrada", "dados": {}}
## resultado = {"exito": bool, "nota": 0..100, "detidos": int, "resumo": String}

var ativa := {}


## Cria ocorrência (tipo "" = sorteio ponderado pelo bairro e hora).
func criar(tipo: String = "", pos: Variant = null) -> Dictionary:
	return {}


func encerrar(resultado: Dictionary) -> void:
	Eventos.ocorrencia_encerrada.emit(ativa, resultado)
	ativa = {}


## Índice de crime recente do bairro (0–3); o COPOM usa para distribuir efetivo.
func indice_crime(bairro: String) -> float:
	return Dados.mapa().bairros.get(bairro, {}).get("crime", 1.0)


func exportar() -> Dictionary:
	return {}


func importar(_d: Dictionary) -> void:
	pass
