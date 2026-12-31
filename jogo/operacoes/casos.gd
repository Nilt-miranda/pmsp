extends RefCounted
## Sorteia quem chega à blitz. A aparência vem do gerador de pessoas e nunca influi no caso.

const MODELOS := ["hatch", "hatch", "sedan", "sedan", "suv", "pickup", "van"]


static func dados() -> Dictionary:
	return Dados.ler("res://operacoes/dados/blitz.json")


## Baralho de casos especiais: cada um aparece no máximo uma vez por noite (dois nos repetidos).
static func baralho() -> Array:
	var b: Array = dados().especiais.duplicate()
	b.shuffle()
	return b


static func criar(tipo: String) -> Dictionary:
	var base: Dictionary = dados().casos[tipo]
	var c := {"tipo": tipo, "nome_caso": base.nome_caso, "falas": base.falas.duplicate(), "observado": base.observado,
		"mg": snappedf(randf_range(base.mg[0], base.mg[1]), 0.01), "residual": base.get("residual", 0.0),
		"situacao": base.get("situacao", "regular"), "conduta": base.get("conduta", "para"), "genero": base.get("genero", ""),
		"urgente": base.get("urgente", false), "conhece": base.get("conhece", false), "pedido": base.get("pedido", false),
		"modelo": "sedan" if tipo == "app" else MODELOS.pick_random(), "apto": randf() < 0.55, "sinais": []}
	if tipo == "comum" or tipo == "tolerancia":
		c.falas = [base.falas.pick_random()]
	if base.sinais is Array:
		c.sinais = base.sinais.duplicate()
	elif base.sinais == "raro":
		c.sinais = _sortear({"farol": 0.12, "zigue": 0.05, "freou": 0.05})
	else:
		c.sinais = _sortear({"farol": 0.3, "zigue": 0.75 if tipo == "crime" else 0.4, "freou": 0.4})
	return c


static func _sortear(chances: Dictionary) -> Array:
	var r := []
	for s in chances:
		if randf() < chances[s]:
			r.append(s)
	return r


## Minutos de jogo até o próximo carro: enche depois das 22h, esvazia após a meia-noite.
static func intervalo(hora: int) -> int:
	match hora:
		21: return randi_range(4, 9)
		22: return randi_range(3, 7)
		23: return randi_range(3, 8)
	return randi_range(6, 14)


## "SUV cinza", "moto preta", "picape branca".
static func descrever(ficha: Dictionary) -> String:
	var cor: String = ficha.cor
	if ficha.modelo in ["moto", "pickup", "van"] and cor.ends_with("o"):
		cor = cor.trim_suffix("o") + "a"
	return "%s %s" % [{"suv": "SUV", "pickup": "picape"}.get(ficha.modelo, ficha.modelo), cor]
