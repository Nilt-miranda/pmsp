extends RefCounted
## Regras das operações, sem estado nem cena: bafômetro, risco de perseguição e notas.

## Centésimos de mg/L de ar. Até 4: tolerância. 5 a 33: infração. 34 ou mais: crime de trânsito.
const TOLERANCIA := 4
const CRIME := 34


## O aparelho mostra duas casas e despreza o resto, sempre a favor do condutor.
static func centesimos(mg_l: float) -> int:
	return int(floor(maxf(mg_l, 0.0) * 100.0 + 0.0001))


## {"classe": "liberado"|"infracao"|"crime", "leitura": "0,00", "texto": String}
static func classificar_bafometro(mg_l: float) -> Dictionary:
	var c := centesimos(mg_l)
	var r := {"classe": "liberado", "leitura": ("%.2f" % (c / 100.0)).replace(".", ","), "texto": ""}
	if c >= CRIME:
		r.classe = "crime"
		r.texto = "Crime de trânsito. Condução ao DP."
	elif c > TOLERANCIA:
		r.classe = "infracao"
		r.texto = "Infração. Multa, CNH retida e o carro só sai com condutor apto."
	else:
		r.texto = "Dentro da tolerância. Pode seguir."
	return r


## Risco para terceiros, 0 a 100. d: {"vel_kmh", "pedestres", "contramao", "hora"}.
static func avaliar_risco(d: Dictionary) -> Dictionary:
	var motivos: Array[String] = []
	var vel: float = d.get("vel_kmh", 0.0)
	var valor := clampf((vel - 40.0) / 60.0, 0.0, 1.0) * 45.0
	if vel >= 75.0:
		motivos.append("velocidade")
	var gente: int = d.get("pedestres", 0)
	valor += minf(gente * 9.0, 36.0)
	if gente >= 2:
		motivos.append("gente na rua")
	if d.get("contramao", false):
		valor += 28.0
		motivos.append("contramão")
	var hora: int = d.get("hora", 12)
	if hora in [7, 8, 11, 12, 17, 18]:
		valor += 14.0
		motivos.append("horário de pico")
	elif hora >= 6 and hora < 22:
		valor += 6.0
	valor = clampf(valor, 0.0, 100.0)
	return {"valor": valor, "nivel": "alto" if valor >= 60.0 else ("medio" if valor >= 32.0 else "baixo"), "motivos": motivos}


## Abortar vale ponto quando o risco pedia; com a placa no rádio vale também no risco médio.
static func avaliar_aborto(nivel: String, informou_radio: bool) -> Dictionary:
	if nivel == "alto":
		return {"correto": true, "pontos": 12 if informou_radio else 8}
	if nivel == "medio" and informou_radio:
		return {"correto": true, "pontos": 5}
	return {"correto": false, "pontos": 0}


## Contadores da blitz -> nota de 0 a 100 e as parcelas que a explicam.
static func nota_blitz(c: Dictionary) -> Dictionary:
	var paradas: int = c.get("paradas", 0)
	var checados: int = c.get("checados", 0)
	var selecao := 0.0
	var decisao := 0.0
	if paradas > 0:
		selecao = 30.0 * c.get("paradas_justas", 0) / paradas
	if checados > 0:
		decisao = 40.0 * c.get("decisoes_certas", 0) / checados
	var fluxo := maxf(0.0, 20.0 - 4.0 * c.get("sinais_ignorados", 0))
	if paradas == 0:
		fluxo = 0.0
	var montagem := 10.0 if c.get("montou_no_prazo", false) else 4.0
	var desconto: float = 10.0 * c.get("excessos", 0) + 25.0 * c.get("vista_grossa", 0)
	return {"nota": clampi(roundi(selecao + decisao + fluxo + montagem - desconto), 0, 100),
		"selecao": roundi(selecao), "decisao": roundi(decisao), "fluxo": roundi(fluxo), "montagem": roundi(montagem), "desconto": roundi(desconto)}


## O motivo dado para parar é justo se corresponde a algo que dava para ver, ou é amostragem sem exagero.
static func motivo_justo(motivo: String, sinais: Array, amostras: int, passaram: int) -> bool:
	if motivo == "amostragem":
		return amostras * 3 <= passaram + 3
	return motivo in sinais


## Medida esperada para o que foi apurado. fatos: {"bafometro", "roubado", "procurado", "documento"}.
## Devolve "conduzir", "autuar" ou "liberar".
static func medida_esperada(fatos: Dictionary) -> String:
	if fatos.get("bafometro", "") == "crime" or fatos.get("roubado", false) or fatos.get("procurado", false):
		return "conduzir"
	if fatos.get("bafometro", "") in ["infracao", "recusou"] or fatos.get("documento", false):
		return "autuar"
	return "liberar"
