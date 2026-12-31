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
	# O nome que o COPOM deu ("furto em comércio") não entra: ao lado de "furto" só confundiria.
	for n in f.alternativas:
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


## O que o policial anotou, em linguagem de gente: [{"campo": id do campo do BO, "rotulo", "t": texto}], na ordem da folha.
## Tudo o que o BO pede está aqui, com as mesmas palavras das opções; o jogador lê e marca.
static func caderneta(oc: Dictionary, disparos: int = 0) -> Array:
	var f: Dictionary = oc.dados.fatos
	var l: Array = []
	_nota(l, "natureza", "Natureza", f.natureza + (", e não %s como %s" % [oc.natureza, "o COPOM passou" if oc.dados.get("origem", "radio") == "radio" else "parecia"]
		if oc.natureza != f.natureza and Array(f.alternativas).has(oc.natureza) else ""))
	_nota(l, "chegada", "Ao chegar", _minuscula(CHEGADAS[f.chegada]))
	for i in f.envolvidos.size():
		_nota(l, "envolvido_%d" % i, f.envolvidos[i].nome, _minuscula(f.envolvidos[i].papeis[0]))
	if not f.objetos.is_empty():
		_nota(l, "objetos", "Objetos", "recolhi %s. Mais nada" % ", ".join(PackedStringArray(f.objetos)))
	elif not f.iscas.is_empty():
		_nota(l, "objetos", "Objetos", "não recolhi nada. Deixar em branco")
	_nota(l, "forca", "Uso da força", _minuscula(FORCAS["disparo" if disparos > 0 else f.forca]))
	_nota(l, "providencia", "Providência", _minuscula(PROVIDENCIAS[f.providencia]))
	_nota(l, "historico", "Histórico", f.historico)
	return l


static func _nota(l: Array, campo: String, rotulo: String, t: String) -> void:
	l.append({"campo": campo, "rotulo": rotulo, "t": t.trim_suffix(".") + "."})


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
