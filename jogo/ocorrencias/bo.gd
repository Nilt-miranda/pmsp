extends RefCounted
## Boletim de ocorrência: monta os campos a partir do que aconteceu de fato e confere o que o policial escreveu.
## Só dados, para sobreviver a um save e ser testado sem tela.
##
## campo = {"id", "rotulo", "tipo": "um"|"varios", "opcoes": [String], "certas": [int], "graves": [int], "aviso": String}
## "um": qualquer índice de `certas` serve. "varios": o conjunto marcado tem de ser igual a `certas`.
## `graves`: escolher isso é mentir no documento, não errar.

const CHEGADAS := {"andamento": "Fato em andamento", "controlada": "Envolvidos no local, fato encerrado",
	"fugiu": "Autor já havia saído", "nada": "Nada constatado no local"}
const FORCAS := {"nenhuma": "Não houve", "algemas": "Algemas", "fisica": "Força física", "disparo": "Disparo de arma de fogo"}
const PROVIDENCIAS := {"orientado": "Partes orientadas e liberadas no local", "acordo": "Acordo entre as partes",
	"termo": "Termo assinado no local", "conduzido": "Condução ao 98º DP", "socorro": "Vítima socorrida ao pronto-socorro",
	"nada": "Nenhuma, nada constatado", "restituido": "Bem devolvido ao dono", "preservado": "Local preservado para perícia",
	"protegida": "Vítima orientada e protegida", "familia": "Pessoa entregue à família"}
const PAPEIS := ["Vítima", "Autor", "Testemunha", "Parte envolvida", "Solicitante"]
const ORDEM_FORCA := ["nenhuma", "algemas", "fisica", "disparo"]


static func montar(oc: Dictionary, disparos: int = 0) -> Array:
	var f: Dictionary = oc.dados.fatos
	var rng := RandomNumberGenerator.new()
	rng.seed = int(oc.dados.semente) + 7
	var campos: Array = []

	var naturezas: Array = [f.natureza]
	for n in [oc.natureza] + Array(f.alternativas):
		if not naturezas.has(n) and naturezas.size() < 4:
			naturezas.append(n)
	campos.append(_um("natureza", "Natureza", _embaralhar(naturezas, rng), [f.natureza], [], "A natureza não corresponde ao fato."))

	var chegadas: Array = CHEGADAS.values()
	campos.append(_um("chegada", "Ao chegar", chegadas, [CHEGADAS[f.chegada]], [], "A situação na chegada não foi essa."))

	for i in f.envolvidos.size():
		var e: Dictionary = f.envolvidos[i]
		campos.append(_um("envolvido_%d" % i, e.nome, PAPEIS, Array(e.papeis), [], "%s não aparece nesse papel no relato." % e.nome))

	var objetos: Array = _embaralhar(Array(f.objetos) + Array(f.iscas).filter(func(x: Variant) -> bool: return not f.objetos.has(x)), rng)
	if not objetos.is_empty():
		campos.append({"id": "objetos", "rotulo": "Objetos arrecadados", "tipo": "varios", "opcoes": objetos,
			"certas": _indices(objetos, Array(f.objetos)), "graves": _indices(objetos, Array(f.iscas).filter(
				func(x: Variant) -> bool: return not f.objetos.has(x))), "aviso": "A relação de objetos não bate com o que foi entregue."})

	var forca: String = "disparo" if disparos > 0 else f.forca
	var menores: Array = []
	for nivel in ORDEM_FORCA.slice(0, ORDEM_FORCA.find(forca)):
		menores.append(FORCAS[nivel])
	campos.append(_um("forca", "Uso da força", FORCAS.values(), [FORCAS[forca]], menores, "O uso da força foi diferente do registrado."))

	var provs: Array = [PROVIDENCIAS[f.providencia]]
	for p in ["orientado", "conduzido", "nada", "socorro"]:
		if not provs.has(PROVIDENCIAS[p]) and provs.size() < 4:
			provs.append(PROVIDENCIAS[p])
	campos.append(_um("providencia", "Providência", _embaralhar(provs, rng), [PROVIDENCIAS[f.providencia]], [],
		"A providência registrada não foi a tomada."))

	var textos: Array = [f.historico, "Nada digno de nota. Partes ouvidas conforme de praxe."]
	if f.exagero != "":
		textos.append(f.exagero)
	campos.append(_um("historico", "Histórico", _embaralhar(textos, rng), [f.historico], [f.exagero],
		"O histórico não conta o que aconteceu."))
	return campos


## O que o policial anotou, em linguagem de gente: [{"campo": id do campo do BO ou "", "t": texto}]. Tudo o que o BO
## pede está aqui; o jogador lê e marca.
static func caderneta(oc: Dictionary, disparos: int = 0) -> Array:
	var f: Dictionary = oc.dados.fatos
	var l: Array = []
	if f.natureza == oc.natureza:
		l.append({"campo": "natureza", "t": "Era mesmo o que o COPOM passou: %s." % f.natureza})
	else:
		l.append({"campo": "natureza", "t": "O COPOM passou %s, mas no local era %s." % [oc.natureza, f.natureza]})
	l.append({"campo": "chegada", "t": {"andamento": "Quando cheguei ainda estava acontecendo.", "controlada": "Quando cheguei já tinha acabado e as pessoas estavam lá.",
		"fugiu": "Quando cheguei, quem fez já tinha ido embora.", "nada": "Cheguei e não havia nada acontecendo."}[f.chegada]})
	for i in f.envolvidos.size():
		l.append({"campo": "envolvido_%d" % i, "t": "%s: %s." % [f.envolvidos[i].nome, str(f.envolvidos[i].papeis[0]).to_lower()]})
	if f.objetos.is_empty():
		if not f.iscas.is_empty():
			l.append({"campo": "objetos", "t": "Não recolhi nada."})
	else:
		l.append({"campo": "objetos", "t": "Recolhi: %s. Mais nada." % ", ".join(PackedStringArray(f.objetos))})
	l.append({"campo": "forca", "t": {"nenhuma": "Não precisei usar a força.", "algemas": "Só algemei.", "fisica": "Tive de usar força física.",
		"disparo": "Houve disparo."}["disparo" if disparos > 0 else f.forca]})
	l.append({"campo": "providencia", "t": "No fim: %s." % _minuscula(PROVIDENCIAS[f.providencia])})
	l.append({"campo": "historico", "t": f.historico})
	return l


static func _minuscula(t: String) -> String:
	return t.left(1).to_lower() + t.substr(1)


## O que já vem marcado na folha: quem é quem e o uso da força.
static func rascunho(campos: Array) -> Dictionary:
	var r := {}
	for c in campos:
		if c.id == "forca" or str(c.id).begins_with("envolvido_"):
			r[c.id] = c.certas[0]
	return r


static func _um(id: String, rotulo: String, opcoes: Array, certas: Array, graves: Array, aviso: String) -> Dictionary:
	return {"id": id, "rotulo": rotulo, "tipo": "um", "opcoes": opcoes, "certas": _indices(opcoes, certas),
		"graves": _indices(opcoes, graves), "aviso": aviso}


static func _indices(opcoes: Array, valores: Array) -> Array:
	var r: Array = []
	for i in opcoes.size():
		if valores.has(opcoes[i]):
			r.append(i)
	return r


static func _embaralhar(lista: Array, rng: RandomNumberGenerator) -> Array:
	var l := lista.duplicate()
	for i in range(l.size() - 1, 0, -1):
		var j := rng.randi() % (i + 1)
		var t: Variant = l[i]
		l[i] = l[j]
		l[j] = t
	return l


## Preenchimento fiel aos fatos. "um" -> índice; "varios" -> lista de índices.
static func respostas_certas(campos: Array) -> Dictionary:
	var r := {}
	for c in campos:
		r[c.id] = Array(c.certas).duplicate() if c.tipo == "varios" else c.certas[0]
	return r


## {"situacao": "ok"|"incoerente"|"falso", "erros": [ids], "avisos": [String]}
static func avaliar(campos: Array, respostas: Dictionary) -> Dictionary:
	var erros: Array = []
	var avisos: Array = []
	var falso := false
	for c in campos:
		var marcadas: Array = []
		var v: Variant = respostas.get(c.id, -1)
		if v is Array:
			marcadas = v.duplicate()
		elif int(v) >= 0:
			marcadas = [int(v)]
		var certo := false
		if c.tipo == "varios":
			var a := marcadas.map(func(x: Variant) -> int: return int(x))
			var b := Array(c.certas).map(func(x: Variant) -> int: return int(x))
			a.sort()
			b.sort()
			certo = a == b
		else:
			certo = marcadas.size() == 1 and _tem(c.certas, marcadas[0])
		if not certo:
			erros.append(c.id)
			avisos.append(c.aviso)
			falso = falso or marcadas.any(func(m: Variant) -> bool: return _tem(c.graves, m))
	return {"situacao": "falso" if falso else "ok" if erros.is_empty() else "incoerente", "erros": erros, "avisos": avisos}


## Números que passaram por um save voltam como float.
static func _tem(lista: Array, valor: Variant) -> bool:
	return lista.any(func(x: Variant) -> bool: return int(x) == int(valor))
