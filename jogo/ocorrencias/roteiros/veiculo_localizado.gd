extends "base.gd"
## Veículo roubado localizado: abandonado, ocupado por quem comprou barato, ou dono que recuperou e não deu baixa.

const VARIACOES := {"abandonado": 3.0, "ocupado": 3.0, "sem_baixa": 2.0}
const DESPACHOS := {
	"abandonado": "Morador estranhou um carro parado há dois dias, vidro aberto. Pede verificação.",
	"ocupado": "Leitor de placas apontou veículo com queixa de roubo parado na via. Pode haver ocupante.",
	"sem_baixa": "Leitor de placas apontou veículo com queixa de furto. Condutor no local.",
}

var _placa := ""


func montar() -> void:
	if d.get("achado", false):
		_montar_achado()
		return
	var modelo: String = sortear(["hatch", "sedan", "suv"])
	var f: Dictionary = Veiculos.nova_ficha(modelo)
	f.situacao = "furtado" if variacao() == "sem_baixa" else "roubado"
	_placa = f.placa
	Veiculos.registro[f.placa] = f
	d.placa = _placa
	var t := vaga(0.0)
	var v := carro(modelo, t, f)
	coisa("carro", "Verificar o carro", Vector3(t.origin.x, 0.2, t.origin.z), v)
	match variacao():
		"abandonado":
			pessoa("morador", "testemunha", ponto(7.0), {"rotulo": "morador", "bo": ["Solicitante", "Testemunha"],
				"fala": "Fui eu que chamei. Esse carro não é daqui da rua."})
			if atraso == 2:
				nota.depenado = true
		"ocupado":
			if atraso < 2:
				pessoa("condutor", "suspeito", ponto(1.5), {"genero": "m", "rotulo": "homem junto ao carro", "temperamento": "nervoso",
					"cooperacao": 50.0, "idade": 27, "bo": ["Autor"], "itens": ["chave do carro", "recibo escrito à mão"],
					"fala": "Opa. O carro é meu, sim. Comprei semana passada."})
			else:
				pessoa("morador", "testemunha", ponto(7.0), {"rotulo": "morador", "bo": ["Testemunha"],
					"fala": "O rapaz do carro saiu faz uns vinte minutos, a pé. Viu a movimentação e foi."})
		"sem_baixa":
			pessoa("condutor", "civil", ponto(1.5), {"rotulo": "quem dirigia", "temperamento": "nervoso", "idade": 47,
				"bo": ["Parte envolvida", "Vítima"], "itens": ["documento do carro", "chave"],
				"fala": "Furtado? Esse carro é meu! Foi furtado mesmo, mas eu achei!"})


## O jogador leu a placa de um carro que já estava na rua: a cena é aquele carro.
func _montar_achado() -> void:
	_placa = d.placa
	nota.placa = true
	marcar("tecnica", 10, "Consultou a placa antes de agir")
	var v: Node3D = Veiculos.por_placa(_placa)
	if v == null:
		var f: Dictionary = Veiculos.consultar_placa(_placa)
		v = carro(f.get("modelo", "hatch"), vaga(0.0), f)
	else:
		carros.append(v)
	coisa("carro", "Verificar o carro", v.global_position, v)
	atores.carro.fala = "Placa %s: queixa de roubo." % _placa
	# Um morador que passa por ali; nasce onde ninguém vê ou não aparece.
	for lado: float in [14.0, -14.0, 24.0, -24.0, 34.0, -34.0]:
		if dono.rua.escondido(ponto(lado)):
			pessoa("morador", "testemunha", ponto(lado), {"rotulo": "morador", "bo": ["Testemunha"],
				"fala": "Esse carro não é daqui da rua. Aconteceu alguma coisa?"})
			andar_ate("morador", ponto(6.0 * signf(lado)))
			break


func ao_chegar() -> void:
	if nota.has("placa"):
		objetivo("O carro tem queixa. Confira o chassi e fale com quem mora por perto.", ponto(0.0))
		return
	objetivo("Verifique a placa e o carro antes de concluir qualquer coisa.", ponto(0.0))
	if nota.has("depenado"):
		aviso("O carro está sem rádio e sem estepe.", "ruim")


func opcoes(quem: String) -> Array:
	var sabe: bool = nota.has("placa")
	match quem:
		"carro":
			return [op(quem, "placa", "Passar a placa ao COPOM", not sabe),
				op(quem, "chassi", "Conferir o número do chassi no vidro", sabe),
				op(quem, "preservar", "Não mexer por dentro e pedir perícia", sabe and variacao() != "sem_baixa"),
				risco(op(quem, "revirar", "Abrir e revirar o carro", sabe and variacao() != "sem_baixa" and not feito(quem, "preservar")),
					"apaga as digitais de quem roubou."),
				op(quem, "fim", "Avisar o dono, chamar o guincho e encerrar", sabe and feito(quem, "chassi") and variacao() != "sem_baixa"
					and not existe("condutor"))]
		"morador":
			return [op(quem, "ouvir", "Perguntar desde quando e quem deixou"),
				op(quem, "detalhe", "Perguntar se mais alguém mexeu no carro", feito(quem, "ouvir"))]
		"condutor":
			if variacao() == "sem_baixa":
				return [op(quem, "ouvir", "Ouvir a explicação"),
					op(quem, "documento", "Pedir documento e comparar com o cadastro", sabe),
					op(quem, "fim", "Orientar a dar baixa na queixa e liberar", feito(quem, "documento")),
					risco(op(quem, "prender", "Dar voz de prisão por receptação", not feito(quem, "documento"), "", true),
						"você ainda não conferiu de quem é o carro.")]
			return [op(quem, "afastar", "Pedir que se afaste do carro, mãos à vista", not nota.has("afastado")),
				op(quem, "ouvir", "Perguntar de quem comprou e quanto pagou"),
				op(quem, "recibo", "Pedir o recibo e os dados do vendedor", feito(quem, "ouvir")),
				op(quem, "abordar", "Fazer a abordagem completa", valido(atores[quem].no)),
				op(quem, "prender", "Dar voz de prisão por receptação", sabe, "", true),
				risco(op(quem, "liberar", "Acreditar nele e liberar", feito(quem, "ouvir")), "o carro tem queixa de roubo.")]
	return []


func motivo_abordagem(quem: String) -> Dictionary:
	if quem == "condutor":
		var culpado := variacao() == "ocupado"
		return {"motivo": "Junto a veículo com queixa de roubo", "fundada": true, "autor": culpado and nota.has("placa"),
			"infracao": "detido" if culpado else ""}
	return super(quem)


func escolheu(quem: String, o: String) -> void:
	match quem + ":" + o:
		"carro:placa":
			await _consultar()
		"carro:chassi":
			marcar("tecnica", 14, "Conferiu o chassi, não só a placa")
			aviso("O chassi confere com o cadastro. É o mesmo carro da queixa.")
			atores.carro.fala = "O chassi bate com o cadastro."
		"carro:preservar":
			marcar("tecnica", 14, "Preservou o carro para a perícia")
			atores.carro.fala = "Carro preservado. Papiloscopista acionado."
			aviso(atores.carro.fala)
		"carro:revirar":
			marcar("tecnica", -14, "Mexeu no carro antes da perícia")
			atores.carro.fala = "Tem uma cadeirinha de criança e uma conta de luz do dono. Suas digitais também, agora."
			aviso(atores.carro.fala)
		"carro:fim":
			_recuperado()
		"morador:ouvir":
			marcar("comunicacao", 12, "Ouviu quem mora na rua")
			falar(quem, "Desde terça. Dois rapazes deixaram e foram a pé. Ou era quarta? Quarta passou o lixeiro... foi terça."
				if variacao() == "abandonado" else "Uns vinte e poucos anos, camisa clara. Já tinha visto ele com esse carro anteontem.")
		"morador:detalhe":
			marcar("tecnica", 8, "Levantou quem mexeu no carro")
			falar(quem, "Um catador olhou por dentro, mas não pegou nada, não. Deixa o homem em paz.")
		"condutor:afastar":
			nota.afastado = true
			marcar("tecnica", 10, "Afastou o condutor do carro com calma")
			falar(quem, "Tá. Tô longe, ó. Mão aqui.")
		"condutor:ouvir":
			marcar("comunicacao", 10, "Deixou a pessoa se explicar")
			falar(quem, "Paguei cinco mil na feira do rolo. Falaram que o documento vinha depois. Tava barato, né? Eu sei."
				if variacao() == "ocupado" else "Achei ele três ruas para baixo, no mesmo dia. Liguei para o seguro. Tinha que avisar vocês também?")
		"condutor:recibo":
			marcar("tecnica", 10, "Levantou quem vendeu o carro")
			arrecadar("recibo escrito à mão")
			falar(quem, "Aqui. \"Vendi um carro, assinado, Beto do Pneu\". O telefone não atende mais.")
		"condutor:documento":
			marcar("tecnica", 16, "Conferiu documento e propriedade antes de decidir")
			falar(quem, "Olha: meu nome, meu CPF, meu carro. E o boletim do furto está no porta-luvas.")
		"condutor:abordar":
			await abordar(quem)
		"condutor:prender":
			if await voz_de_prisao(quem):
				depois_de_deter(quem)
		"condutor:liberar":
			marcar("tecnica", -14, "Liberou quem estava com o carro roubado")
			falar(quem, "Valeu, chefe. Vou resolver isso, prometo.")
			sair(quem)
			objetivo("Cuide do carro.", ponto(0.0))
		"condutor:fim":
			Veiculos.registro[_placa].situacao = "regular"
			concluir(95 if feito("carro", "chassi") else 86, "O carro é do próprio condutor, que não tinha dado baixa na queixa. Orientado e liberado.",
				"restituido", _extra())


func _consultar() -> void:
	var r: Dictionary = await Copom.consultar_placa(_placa)
	if acabou:
		return
	if r.is_empty():
		# Rádio ocupado ou conversa cancelada: dá para tentar de novo.
		atores.carro.feitos.erase("placa")
		aviso("Sem resposta da consulta. Tente de novo.")
		return
	_placa_confirmada()


func placa_consultada(placa: String, r: Dictionary) -> void:
	if not acabou and placa == _placa and not r.is_empty():
		_placa_confirmada()


func _placa_confirmada() -> void:
	if nota.has("placa"):
		return
	nota.placa = true
	marcar("tecnica", 10, "Consultou a placa antes de agir")
	atores.carro.fala = "Placa %s: queixa de %s." % [_placa, "furto" if variacao() == "sem_baixa" else "roubo"]
	objetivo("Há queixa sobre o carro. Confira o chassi e fale com quem está por perto.", ponto(0.0))


func depois_de_deter(quem: String) -> void:
	if quem != "condutor":
		return
	if variacao() == "sem_baixa":
		excesso("Prendeu o dono do próprio carro")
		concluir(12, "O dono do carro foi conduzido sem que se conferisse o documento.", "conduzido", _extra())
		return
	arrecadar("chave do carro")
	objetivo("Condutor detido. Confira o chassi e acione o guincho.", ponto(0.0))


func ao_abordado(quem: String, r: Dictionary) -> void:
	if detido(quem):
		depois_de_deter(quem)
	elif quem == "condutor" and variacao() == "ocupado" and r.decisao == "liberado":
		marcar("tecnica", -14, "Liberou quem estava com o carro roubado")
		sair(quem)
	else:
		super(quem, r)


func ao_escapar(_quem: String) -> void:
	if variacao() == "sem_baixa":
		excesso("Tratou como ladrão o dono do carro")
		concluir(25, "O dono do carro se assustou e foi embora. O carro ficou para ele retirar no distrito, com a queixa ainda aberta.",
			"restituido", _extra())
		return
	objetivo("O condutor fugiu a pé. Cuide do carro.", ponto(0.0))


func opcoes_de(quem: String) -> Array:
	# Com o condutor já algemado, o carro continua podendo ser encerrado.
	if quem == "carro" and detido("condutor") and nota.has("placa") and feito("carro", "chassi"):
		return super(quem) + [op(quem, "fim", "Avisar o dono, chamar o guincho e encerrar", true, "", true)]
	return super(quem)


func _recuperado() -> void:
	Veiculos.marcar_recuperado(_placa)
	var valor := 78
	if feito("carro", "preservar"):
		valor += 10
	if detido("condutor"):
		valor += 8
		concluir(valor, "Veículo recuperado e condutor detido por receptação.", "conduzido", _extra())
	else:
		concluir(valor - (25 if feito("condutor", "liberar") else 0), "Veículo recuperado e dono avisado.", "restituido", _extra())


func _extra() -> Dictionary:
	if variacao() == "sem_baixa":
		return {"natureza": "averiguação de veículo", "alternativas": ["receptação", "furto"], "chegada": "controlada",
			"exagero": "Condutor flagrado em veículo furtado, liberado por falta de viatura."}
	return {"natureza": "receptação" if detido("condutor") else "localização de veículo", "alternativas": ["roubo", "abandono de veículo"],
		"chegada": "controlada" if atores.has("condutor") else "fugiu",
		"iscas": ["revólver", "rádio do carro"], "exagero": "Autor do roubo tentou atropelar a equipe antes de ser detido."}
