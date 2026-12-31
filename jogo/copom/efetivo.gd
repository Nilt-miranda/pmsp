extends RefCounted
## Quantas viaturas há na rua, onde estão, quais estão livres e quem ganha reforço.

const ARQUIVO := "res://copom/dados/efetivo.json"

## bairro -> {"viaturas": int, "ate": dia em que acaba}
var reforcos := {}
## dia -> {bairro: roubos e furtos registrados}
var roubos := {}
## prefixo -> minuto em que volta a ficar livre (apoios prestados ao jogador)
var empenhadas := {}
## Crimes já contados hoje, para a mesma ocorrência não entrar duas vezes ao mudar de equipe.
var _contados := {}


func zerar() -> void:
	reforcos.clear()
	roubos.clear()
	empenhadas.clear()
	_contados.clear()


func total(hora: int) -> int:
	return int(Dados.ler(ARQUIVO).por_hora[posmod(hora, 24)])


## Viaturas por bairro na hora atual, proporcional ao crime, mais os reforços em vigor.
func distribuicao() -> Dictionary:
	var pesos := {}
	var soma := 0.0
	for b in Dados.mapa().bairros:
		pesos[b] = maxf(0.3, Ocorrencias.indice_crime(b))
		soma += pesos[b]
	var n := total(Relogio.hora())
	var saida := {}
	var restos := []
	var usadas := 0
	for b in pesos:
		var cota: float = n * pesos[b] / soma
		saida[b] = int(cota)
		usadas += int(cota)
		restos.append([cota - int(cota), b])
	restos.sort_custom(func(x: Array, y: Array) -> bool: return x[0] > y[0])
	for i in n - usadas:
		saida[restos[i % restos.size()][1]] += 1
	for b in reforcos:
		if saida.has(b):
			saida[b] += int(reforcos[b].viaturas)
	return saida


## Todas as viaturas na rua: [{"prefixo", "bairro", "pos", "livre"}].
func viaturas() -> Array:
	for p in empenhadas.keys():
		if Relogio.minutos >= int(empenhadas[p]):
			empenhadas.erase(p)
	var nomes: Array = Dados.ler(ARQUIVO).viaturas
	var dist := distribuicao()
	var saida := []
	for b in dist:
		var ocupadas := fundo(b).size()
		for i in int(dist[b]):
			if saida.size() >= nomes.size():
				return saida
			var p: String = nomes[saida.size()]
			var livre: bool = not empenhadas.has(p)
			if livre and ocupadas > 0:
				ocupadas -= 1
				livre = false
			saida.append({"prefixo": p, "bairro": b, "pos": _posicao(p, b), "livre": livre})
	return saida


## Ocorrências que outras equipes atendem agora ("" = distrito todo).
func fundo(bairro: String = "") -> Array:
	return Ocorrencias.fundo_ativas(bairro)


## A patrulha muda de esquina a cada hora, sempre igual para o mesmo prefixo e hora.
func _posicao(prefixo: String, bairro: String) -> Vector3:
	var b: Dictionary = Dados.mapa().bairros[bairro]
	var sorte := RandomNumberGenerator.new()
	sorte.seed = hash([prefixo, bairro, Relogio.dia(), Relogio.hora()])
	return Vector3(sorte.randf_range(b.x[0] + 22, b.x[1] - 22), 0, sorte.randf_range(b.z[0] + 22, b.z[1] - 22))


## Escolhe quem apoia: {"viaturas": [...], "espera": bool, "deslocada": bool}.
## Prioridade 3 leva até duas e tira viatura de outro atendimento se for preciso.
## Prioridade 2 espera liberar. Prioridade 1 não leva a última viatura livre do distrito.
func escolher(pos: Vector3, prioridade: int) -> Dictionary:
	var livres := []
	var ocupadas := []
	for v in viaturas():
		v.distancia = percurso(v.pos, pos)
		if v.livre:
			livres.append(v)
		elif not empenhadas.has(v.prefixo):
			ocupadas.append(v)
	var perto := func(x: Dictionary, y: Dictionary) -> bool: return x.distancia < y.distancia
	livres.sort_custom(perto)
	ocupadas.sort_custom(perto)
	var r := {"viaturas": [], "espera": false, "deslocada": false}
	if prioridade >= 3:
		r.viaturas = livres.slice(0, 2)
		if livres.is_empty():
			r.viaturas = ocupadas.slice(0, 1)
			r.deslocada = not ocupadas.is_empty()
			r.espera = ocupadas.is_empty()
	elif prioridade == 2:
		r.viaturas = livres.slice(0, 1)
		r.espera = livres.is_empty()
	elif livres.size() >= 2:
		r.viaturas = livres.slice(0, 1)
	return r


## Metros pelas ruas. A malha é ortogonal: a soma dos eixos já é o caminho.
func percurso(de: Vector3, para: Vector3) -> float:
	return absf(de.x - para.x) + absf(de.z - para.z)


## Minutos de jogo até chegar.
func tempo(distancia: float, prioridade: int) -> int:
	var metros_por_segundo := 13.0 if prioridade >= 3 else 9.0
	var aviso: int = [6, 4, 2][clampi(prioridade, 1, 3) - 1]
	return aviso + ceili(distancia / metros_por_segundo * Relogio.escala / 60.0)


func registrar_crime(oc: Dictionary) -> void:
	var tipo := (str(oc.get("tipo", "")) + " " + str(oc.get("natureza", ""))).to_lower()
	var b := str(oc.get("bairro", ""))
	if not Dados.mapa().bairros.has(b) or not (tipo.contains("roub") or tipo.contains("furt")):
		return
	var chave := "%s|%s|%s" % [oc.get("tipo", ""), b, oc.get("endereco", oc.get("id", randi()))]
	if _contados.has(chave):
		return
	_contados[chave] = true
	var dia: int = Relogio.dia()
	if not roubos.has(dia):
		roubos[dia] = {}
	roubos[dia][b] = int(roubos[dia].get(b, 0)) + 1


## O que as outras equipes atendem também conta. Cada uma dura 35 minutos ou mais: olhar a cada meia hora basta.
func contar_fundo() -> void:
	for oc in fundo():
		registrar_crime(oc)


## Vira o dia: bairro com mais roubo que a média dos três anteriores ganha viatura por alguns dias.
func virar_dia(dia: int) -> void:
	_contados.clear()
	var regra: Dictionary = Dados.ler(ARQUIVO)
	for b in reforcos.keys():
		if dia >= int(reforcos[b].ate):
			reforcos.erase(b)
	var ontem: Dictionary = roubos.get(dia - 1, {})
	for b in ontem:
		var media := 0.0
		for d in range(dia - 4, dia - 1):
			media += int(roubos.get(d, {}).get(b, 0)) / 3.0
		var n := int(ontem[b])
		if n >= int(regra.roubos_para_reforco) and n > media:
			reforcos[b] = {"viaturas": 2 if n >= media * 2.0 + 2.0 else 1, "ate": dia + int(regra.dias_de_reforco)}
	for d in roubos.keys():
		if d < dia - 6:
			roubos.erase(d)


func exportar() -> Dictionary:
	return {"reforcos": reforcos.duplicate(true), "roubos": roubos.duplicate(true), "empenhadas": empenhadas.duplicate()}


func importar(d: Dictionary) -> void:
	reforcos = d.get("reforcos", {}).duplicate(true)
	empenhadas = d.get("empenhadas", {}).duplicate()
	roubos = {}
	var salvos: Dictionary = d.get("roubos", {})
	for dia in salvos:
		roubos[int(dia)] = salvos[dia].duplicate()
