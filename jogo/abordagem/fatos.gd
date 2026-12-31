extends RefCounted
## O que o policial viu de verdade no alvo e o que uma busca encontra. Aparência, roupa, raça e bairro
## não existem aqui: só comportamento, denúncia, placa e o que surgiu na própria abordagem.

const ARQUIVO := "res://abordagem/dados/fatos.json"


static func fato(id: String, complemento: String = "") -> Dictionary:
	var f: Dictionary = Dados.ler(ARQUIVO).fatos.get(id, {})
	if f.is_empty():
		return {}
	var texto: String = f.texto if complemento == "" else "%s: %s" % [f.texto, complemento]
	return {"id": id, "texto": texto, "fala": f.fala, "peso": int(f.peso)}


## Sorteio estável: a mesma pessoa dá sempre a mesma resposta, senão bastaria reabordar até "aparecer" um motivo.
static func sorte(ficha: Dictionary, chave: String) -> float:
	return float(absi(hash("%s|%s" % [ficha.get("id", 0), chave])) % 1000) / 1000.0


static func observar_pessoa(ficha: Dictionary, contexto: Dictionary, percepcao: float) -> Array[Dictionary]:
	var fatos: Array[Dictionary] = []
	_do_contexto(fatos, contexto)
	for s in ficha.get("sinais", []):
		if sorte(ficha, str(s)) < 0.45 + 0.45 * percepcao:
			_por(fatos, fato(str(s)))
	var armado: String = ficha.get("armado", "")
	if armado != "" and sorte(ficha, "volume") < (0.6 if armado != "faca" else 0.3) * percepcao:
		_por(fatos, fato("volume_cintura"))
	elif armado == "" and tem_volume_inocente(ficha):
		_por(fatos, fato("volume_cintura"))
	if float(ficha.get("embriaguez", 0.0)) > 0.5:
		_por(fatos, fato("cambaleando"))
	return fatos


static func observar_veiculo(ficha: Dictionary, contexto: Dictionary, percepcao: float, consulta: Dictionary) -> Array[Dictionary]:
	var fatos: Array[Dictionary] = []
	_do_contexto(fatos, contexto)
	for s in ficha.get("sinais", []):
		if sorte({"id": ficha.get("placa", "")}, str(s)) < 0.45 + 0.45 * percepcao:
			_por(fatos, fato(str(s)))
	_por(fatos, fato_da_consulta(consulta))
	return fatos


static func fato_da_consulta(consulta: Dictionary) -> Dictionary:
	match str(consulta.get("situacao", "")):
		"roubado", "furtado":
			return fato("placa_irregular")
		"licenciamento_vencido":
			return fato("licenciamento")
	return {}


static func tem_volume_inocente(ficha: Dictionary) -> bool:
	return sorte(ficha, "inocente") < 0.05


static func _do_contexto(fatos: Array[Dictionary], contexto: Dictionary) -> void:
	# Na blitz o motivo é a própria fiscalização: vale para parar e pedir documento, não é suspeita.
	if contexto.get("blitz", false):
		return
	var motivo: String = contexto.get("motivo", "")
	var oc: Dictionary = contexto.get("ocorrencia", {})
	if motivo == "" and not oc.is_empty():
		motivo = str(oc.get("natureza", ""))
	if motivo != "":
		_por(fatos, fato("denuncia", motivo))


static func _por(fatos: Array[Dictionary], f: Dictionary) -> void:
	if not f.is_empty() and not fatos.any(func(x: Dictionary) -> bool: return x.id == f.id):
		fatos.append(f)


# --- Achados ---

## Tudo o que há com a pessoa: [{"id", "nome", "ilicito", "gravidade": "nenhuma"|"infracao"|"crime"}]
static func achados_pessoa(ficha: Dictionary) -> Array[Dictionary]:
	var d: Dictionary = Dados.ler(ARQUIVO)
	var lista: Array[Dictionary] = []
	var armado: String = ficha.get("armado", "")
	if armado != "":
		lista.append({"id": armado, "nome": d.armas.get(armado, armado), "ilicito": true, "gravidade": "crime"})
	# Arma que a pessoa largou ao se render ou cair continua sendo dela.
	var largada: String = ficha.get("arma_largada", "")
	if largada != "" and largada != armado:
		lista.append({"id": largada, "nome": d.armas.get(largada, largada), "ilicito": true, "gravidade": "crime"})
	for i in ficha.get("itens", []):
		var a := _achado(i, d)
		if not lista.any(func(x: Dictionary) -> bool: return x.nome == a.nome):
			lista.append(a)
	if armado == "" and tem_volume_inocente(ficha):
		var v: Array = d.volume_inocente
		lista.append(_licito(v[int(sorte(ficha, "qual") * v.size())]))
	if not lista.any(func(x: Dictionary) -> bool: return not x.ilicito):
		var l: Array = d.licitos
		for k in 2:
			lista.append(_licito(l[(int(sorte(ficha, "bolso") * l.size()) + k * 4) % l.size()]))
	return lista


static func achados_veiculo(ficha: Dictionary) -> Array[Dictionary]:
	var d: Dictionary = Dados.ler(ARQUIVO)
	var lista: Array[Dictionary] = []
	for i in ficha.get("itens", []):
		lista.append(_achado(i, d))
	return lista


static func nome_arma(id: String) -> String:
	var n: String = Dados.ler(ARQUIVO).armas.get(id, "arma")
	return n.left(1).to_upper() + n.substr(1)


static func pior(achados: Array[Dictionary]) -> String:
	var p := "nenhuma"
	for a in achados:
		if a.gravidade == "crime":
			return "crime"
		if a.gravidade == "infracao":
			p = "infracao"
	return p


static func _licito(nome: String) -> Dictionary:
	return {"id": "", "nome": nome, "ilicito": false, "gravidade": "nenhuma"}


static func _achado(item: Variant, d: Dictionary) -> Dictionary:
	var texto := str(item.get("nome", "")) if item is Dictionary else str(item)
	if d.ilicitos.has(texto):
		var c: Dictionary = d.ilicitos[texto]
		return {"id": texto, "nome": c.nome, "ilicito": true, "gravidade": c.gravidade}
	if d.armas.has(texto):
		return {"id": texto, "nome": d.armas[texto], "ilicito": true, "gravidade": "crime"}
	var minusculo := texto.to_lower()
	for t in d.termos_crime:
		if minusculo.contains(t):
			return {"id": texto, "nome": texto, "ilicito": true, "gravidade": "crime"}
	for t in d.termos_infracao:
		if minusculo.contains(t):
			return {"id": texto, "nome": texto, "ilicito": true, "gravidade": "infracao"}
	return _licito(texto)
