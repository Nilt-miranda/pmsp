extends RefCounted
## Avaliação do uso de arma de fogo. Conta pura, sem tocar em nós: recebe o contexto do disparo, devolve o julgamento.
##
## Contexto (chaves ausentes valem o padrão):
##   arma: "" | "faca" | "revolver" | "pistola"   o que o alvo tem na mão
##   ameaca: "" | "jogador" | "refem" | "terceiro" | "policial"   contra quem é a agressão
##   ameaca_ha: segundos desde o último gesto de agressão (INF = nunca)
##   dist: metros até quem ele ameaça ; rendido, algemado, caido, fugindo: bool
##   verbalizou: bool ; terceiro_atras: bool ; ferido: jogador com pouca saúde
## Saída: {"classe": "legitimo"|"dubio"|"indevido", "legitimo": bool, "motivo": String, "risco": bool, "indefeso": bool}

const FEMININO := {"Ele": "Ela", "ele": "ela", "armado": "armada", "desarmado": "desarmada", "nervoso": "nervosa", "Imobilizado": "Imobilizada"}
const LEGITIMO := "legitimo"
const DUBIO := "dubio"
const INDEVIDO := "indevido"
## Tempo de reação humana: quem larga a arma no instante do tiro ainda conta como ameaça.
const REACAO := 0.8
## De quantos metros uma faca ainda é agressão iminente.
const ALCANCE_FACA := 7.0


static func avaliar(c: Dictionary) -> Dictionary:
	var arma: String = c.get("arma", "")
	var ameaca: String = c.get("ameaca", "")
	var ha: float = c.get("ameaca_ha", INF)
	var dist: float = c.get("dist", 5.0)
	var agora := ameaca != "" and ha <= REACAO
	var quem: String = {"jogador": "você", "refem": "o refém", "policial": "um colega"}.get(ameaca, "outra pessoa")
	if c.get("algemado", false):
		return _r(INDEVIDO, "A pessoa estava algemada.", c)
	if c.get("caido", false):
		return _r(INDEVIDO, "A pessoa já estava caída, sem reação.", c)
	if c.get("rendido", false) and not agora:
		return _r(INDEVIDO, "A pessoa já tinha se rendido.", c)
	if arma == "revolver" or arma == "pistola":
		if agora:
			return _r(LEGITIMO, "Havia agressão atual: arma de fogo apontada para %s." % quem, c)
		if c.get("fugindo", false):
			return _r(DUBIO, "Ele fugia armado, sem apontar para ninguém naquele momento.", c)
		if c.get("verbalizou", false) and dist <= 25.0:
			return _r(LEGITIMO, "Agressão iminente: arma na mão, a poucos metros, e a ordem de largar foi ignorada.", c)
		return _r(DUBIO, "Ele tinha arma na mão, mas não apontava, e ninguém mandou largar.", c)
	if arma == "faca":
		if agora and (dist <= ALCANCE_FACA or ameaca == "refem"):
			return _r(LEGITIMO, "Agressão iminente com faca contra %s." % quem, c)
		if c.get("fugindo", false):
			return _r(INDEVIDO, "Ele se afastava com a faca e não ameaçava ninguém.", c)
		return _r(DUBIO, "A faca estava longe demais para ser agressão iminente.", c)
	if agora and ameaca == "jogador" and c.get("ferido", false):
		return _r(DUBIO, "Ele estava desarmado. Você apanhava e corria risco, mas a proporção será apurada.", c)
	if agora:
		return _r(INDEVIDO, "Ele agredia sem arma. Tiro não era resposta proporcional.", c)
	if c.get("fugindo", false):
		return _r(INDEVIDO, "Ele fugia desarmado. Fuga não autoriza tiro.", c)
	return _r(INDEVIDO, "Não havia agressão contra ninguém.", c)


## Quando o tiro acerta quem não era o alvo. `do_alvo` é o julgamento sobre quem estava na mira ({} = ninguém).
static func avaliar_desvio(do_alvo: Dictionary) -> Dictionary:
	if do_alvo.get("classe", "") == LEGITIMO:
		return {"classe": DUBIO, "legitimo": false, "risco": true,
			"motivo": "Havia agressão, mas o tiro acertou outra pessoa. A linha de tiro não estava limpa."}
	return {"classe": INDEVIDO, "legitimo": false, "risco": true,
		"motivo": "O tiro acertou alguém que não ameaçava ninguém."}


## Frases escritas no masculino, ditas de uma mulher.
static func no_genero(texto: String, genero: String) -> String:
	if genero != "f":
		return texto
	var palavras := texto.split(" ")
	for i in palavras.size():
		var nua := palavras[i].trim_suffix(".").trim_suffix(",")
		if FEMININO.has(nua):
			palavras[i] = FEMININO[nua] + palavras[i].substr(nua.length())
	return " ".join(palavras)


static func _r(classe: String, motivo: String, c: Dictionary) -> Dictionary:
	var risco: bool = c.get("terceiro_atras", false)
	if risco and classe == LEGITIMO:
		motivo += " Mas havia gente atrás."
	return {"classe": classe, "legitimo": classe == LEGITIMO, "motivo": no_genero(motivo, c.get("genero", "m")), "risco": risco,
		"indefeso": classe == INDEVIDO and (c.get("algemado", false) or c.get("caido", false) or c.get("rendido", false))}
