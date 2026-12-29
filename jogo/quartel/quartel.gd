extends Node
## CONTRATO do agente `quartel`: escala, turno, farda, armaria, preleção, equipe da viatura.

const ESCALAS := {"12x36": [12, 36], "12x24": [12, 24], "12x48": [12, 48], "24x48": [24, 48]}
var tipo_escala := "12x36"
var em_servico := false
## {"inicio": min totais, "fim": min totais, "posto": "patrulha"|"blitz"|"rocam"|"base", "viatura": prefixo}
var turno_atual := {}
## Colegas do turno: [{"id","nome","posto_grad","funcao","temperamento"}]
var equipe := []


## Próximo turno a partir de agora: {"inicio","fim","posto"}.
func proximo_turno() -> Dictionary:
	return {"inicio": 7 * 60, "fim": 19 * 60, "posto": "patrulha"}


func esta_de_folga() -> bool:
	return not em_servico


func iniciar_servico() -> void:
	em_servico = true
	turno_atual = proximo_turno()
	Eventos.servico_iniciado.emit(turno_atual)


func encerrar_servico() -> void:
	em_servico = false
	Eventos.servico_encerrado.emit({})


func exportar() -> Dictionary:
	return {"tipo_escala": tipo_escala, "em_servico": em_servico, "turno_atual": turno_atual, "equipe": equipe}


func importar(d: Dictionary) -> void:
	for k in d:
		set(k, d[k])
