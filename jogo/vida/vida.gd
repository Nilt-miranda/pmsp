extends Node
## CONTRATO do agente `rotina`: necessidades, atributos, dinheiro, sono, treino, artes marciais.

## 0–100. Necessidades: energia, fome (100 = alimentado), estresse (100 = no limite), saude.
var energia := 80.0
var fome := 70.0
var estresse := 15.0
var saude := 100.0
var dinheiro := 350.0
## Atributos 0–100.
var atributos := {"comunicacao": 30.0, "controle_emocional": 35.0, "forca": 30.0, "resistencia": 35.0,
	"defesa_pessoal": 20.0, "disciplina": 50.0, "percepcao": 30.0}
## Faixa por arte: 0 nenhuma, 1 branca, 2 azul, 3 roxa, 4 marrom, 5 preta. O número é o bônus na luta.
var faixas := {"judo": 0, "jiu_jitsu": 0}


func atributo(nome: String) -> float:
	return atributos.get(nome, 0.0)


func mudar_atributo(nome: String, delta: float) -> void:
	atributos[nome] = clampf(atributos.get(nome, 0.0) + delta, 0.0, 100.0)
	Eventos.atributo_mudou.emit(nome, atributos[nome])


func mudar_energia(d: float) -> void:
	energia = clampf(energia + d, 0.0, 100.0)


func mudar_fome(d: float) -> void:
	fome = clampf(fome + d, 0.0, 100.0)


func mudar_estresse(d: float) -> void:
	estresse = clampf(estresse + d, 0.0, 100.0)


func mudar_saude(d: float) -> void:
	saude = clampf(saude + d, 0.0, 100.0)


## Débito devolve false (sem cobrar) se não houver saldo.
func pagar(valor: float, motivo: String) -> bool:
	if dinheiro < valor:
		return false
	receber(-valor, motivo)
	return true


func receber(valor: float, motivo: String) -> void:
	dinheiro += valor
	Eventos.dinheiro_mudou.emit(dinheiro)


func bonus_luta() -> int:
	return faixas.values().max()


## Dorme N horas de jogo (tela de transição, recupera energia, avança o relógio).
func dormir(horas: float) -> void:
	Relogio.avancar(int(horas * 60))
	mudar_energia(horas * 12.0)
	Eventos.dormiu.emit(horas)
	Eventos.acordou.emit()


func exportar() -> Dictionary:
	return {"energia": energia, "fome": fome, "estresse": estresse, "saude": saude, "dinheiro": dinheiro, "atributos": atributos, "faixas": faixas}


func importar(d: Dictionary) -> void:
	for k in d:
		set(k, d[k])
