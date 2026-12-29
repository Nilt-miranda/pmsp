extends Node
## CONTRATO do agente `carreira`: pontos, funções, disciplina, reputação por bairro, relações, ameaça/suborno.

const FUNCOES := ["P3", "P2", "motorista", "encarregado", "rocam"]
var pontos := 100
var funcao := "P3"
var ocorrencias_atendidas := 0
## 0–100 por bairro: quanto o policial está "marcado" (exposto) ali.
var exposicao := {"vila_aurora": 0.0, "centro": 0.0, "jardim_palmeiras": 0.0, "vila_operaria": 0.0}
## −100 a 100 por bairro: respeito da comunidade.
var reputacao := {"vila_aurora": 0.0, "centro": 0.0, "jardim_palmeiras": 0.0, "vila_operaria": 0.0}
## −100 a 100 por pessoa conhecida (dono da padaria, colegas...).
var relacoes := {}
## Datas (minutos totais) até quando está preso administrativamente / suspenso. 0 = livre.
var detido_ate := 0


func pontuar(delta: int, motivo: String) -> void:
	pontos = maxi(0, pontos + delta)
	Eventos.pontos_mudaram.emit(delta, motivo, pontos)


## gravidade: "leve","media","grave","gravissima". Ex.: punir("grave", "Abuso de autoridade").
func punir(gravidade: String, motivo: String) -> void:
	Eventos.punicao_aplicada.emit({"gravidade": gravidade, "motivo": motivo})


func pode_dirigir_viatura() -> bool:
	return ocorrencias_atendidas >= 5


func pode_fuzil() -> bool:
	return pontos >= 400


func pode_rocam() -> bool:
	return pontos >= 600


func mudar_relacao(quem: String, delta: float) -> void:
	relacoes[quem] = clampf(relacoes.get(quem, 0.0) + delta, -100.0, 100.0)


func relacao(quem: String) -> float:
	return relacoes.get(quem, 0.0)


func mudar_reputacao(bairro: String, delta: float) -> void:
	reputacao[bairro] = clampf(reputacao.get(bairro, 0.0) + delta, -100.0, 100.0)
	Eventos.reputacao_mudou.emit(bairro, reputacao[bairro])


func exportar() -> Dictionary:
	return {"pontos": pontos, "funcao": funcao, "ocorrencias_atendidas": ocorrencias_atendidas, "exposicao": exposicao, "reputacao": reputacao, "relacoes": relacoes, "detido_ate": detido_ate}


func importar(d: Dictionary) -> void:
	for k in d:
		set(k, d[k])
