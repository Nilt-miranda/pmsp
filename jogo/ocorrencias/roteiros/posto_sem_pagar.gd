extends "base.gd"
## Carro saiu da bomba sem pagar: o frentista leu só o começo da placa e o carro está parado por perto.
## O motorista esqueceu de pagar ou não quis. Sem encontrá-lo, a câmera do posto dá a placa inteira.
## Variação de furto_comercio.gd.

const QUANTO := "cento e oitenta reais"

var _modelo := ""


func montar() -> void:
	pessoa("frentista", "comerciante", no_lugar("bomba_1", Vector3(1.6, 0, 0)), {"funcao": "frentista", "rotulo": "frentista",
		"bo": ["Vítima", "Solicitante"], "temperamento": "nervoso", "fala": "Oi! Fui eu que chamei. Foi agora há pouco."})
	nota.esqueceu = rng.randf() < 0.5
	var f: Dictionary = Veiculos.nova_ficha(sortear(["hatch", "sedan", "suv"]))
	f.situacao = "regular"
	d.placa = f.placa
	_modelo = "%s %s" % [{"hatch": "hatch", "sedan": "sedã", "suv": "SUV"}[f.modelo], f.cor]
	if atraso == 2:
		return
	var v := _estacionar(f)
	if v == null:
		return
	carros.append(v)
	coisa("carro", "Comparar a placa", v.global_position, v)
	atores.carro.procurado_na_rua = true
	pessoa("motorista", "civil", Mundo.calcada_perto(v.global_position), {"rotulo": "quem dirigia", "procurado_na_rua": true,
		"temperamento": "calmo" if nota.esqueceu else "folgado", "bo": ["Autor", "Parte envolvida"], "itens": ["chave do carro", "documento"],
		"animar": "celular", "fala": "Boa. Algum problema com o carro?"})


## Uma ou duas quadras adiante, do lado em que o jogador não está.
func _estacionar(f: Dictionary) -> Node3D:
	var lados := [75.0, -75.0]
	if Jogo.jogador and Jogo.jogador.global_position.distance_to(ponto(75.0)) < Jogo.jogador.global_position.distance_to(ponto(-75.0)):
		lados.reverse()
	for lado: float in lados:
		var v: Node3D = Veiculos.estacionar_perto(f, ponto(lado), 35.0)
		if v != null:
			return v
	return null


func ao_chegar() -> void:
	objetivo("Pergunte ao frentista como era o carro.", onde_esta("frentista"))


func opcoes(quem: String) -> Array:
	var ouviu := feito("frentista", "ouvir")
	match quem:
		"frentista":
			return [op(quem, "ouvir", "Perguntar como era o carro"),
				op(quem, "camera", "Ver a placa inteira na câmera", ouviu),
				op(quem, "irradiar", "Passar a placa ao COPOM", nota.has("camera") and not existe("motorista"), "Outras viaturas procuram o carro."),
				op(quem, "encerrar", "Confirmar que o combustível foi pago", nota.has("pagou")),
				op(quem, "fim", "Encerrar a busca e registrar", ouviu and not nota.has("pagou"),
					"Só depois de procurar o carro nas ruas perto." if existe("motorista") else "")]
		"carro":
			return [op(quem, "placa", "Comparar a placa com a que o frentista viu", ouviu)]
		"motorista":
			var livre := not nota.has("pagou")
			return [op(quem, "conversar", "Perguntar se abasteceu agora há pouco", livre),
				op(quem, "pagar", "Pedir que pague o posto agora", livre and feito(quem, "conversar") and not nota.has("recusou")),
				op(quem, "explicar", "Explicar que sair sem pagar é crime", livre and nota.has("recusou"), "", true),
				op(quem, "abordar", "Fazer a abordagem completa", livre and valido(atores[quem].no)),
				risco(op(quem, "prender", "Dar voz de prisão por furto", livre and ouviu, "", true),
					"você ainda não pediu para pagar. Isso pode resolver tudo." if nota.has("confere") else "você ainda não comparou a placa.",
					not nota.has("recusou") or not nota.has("confere"))]
	return []


func motivo_abordagem(quem: String) -> Dictionary:
	if quem == "motorista":
		var certo: bool = nota.has("confere")
		return {"motivo": "Saiu do posto sem pagar", "fundada": certo, "autor": certo and nota.has("recusou"),
			"infracao": "detido" if nota.has("recusou") else ""}
	return super(quem)


func escolheu(quem: String, o: String) -> void:
	match quem + ":" + o:
		"frentista:ouvir":
			falar(quem, "Um %s. Encheu o tanque, %s, e foi embora. Da placa eu só li o começo: %s." % [_modelo, QUANTO, _comeco()])
			marcar("comunicacao", 12, "Colheu a descrição do carro")
			pista = "Procure um %s parado aqui por perto. A placa começa com %s." % [_modelo, _comeco()]
			if existe("motorista"):
				objetivo(pista, ponto(0.0))
		"frentista:camera":
			nota.camera = true
			marcar("tecnica", 12, "Usou a câmera do posto")
			falar(quem, "Está aqui, dá para ler tudo: %s." % _placa())
			pista = "Procure um %s parado aqui por perto, placa %s." % [_modelo, _placa()]
		"frentista:irradiar":
			marcar("tecnica", 10, "Passou a placa inteira ao COPOM")
			Copom.transmitir("Viatura", "COPOM, %s saiu do posto sem pagar, placa %s. Solicito que irradie." % [_modelo, _placa()])
			falar(quem, "Tomara que achem. Se eu não provar, descontam do meu salário.")
		"frentista:encerrar":
			concluir(96, "Motorista localizado por perto. O combustível foi pago e o posto não quis levar adiante.", "acordo",
				{"natureza": "desacordo comercial", "alternativas": ["furto", "dano"], "chegada": "fugiu", "iscas": ["galão de gasolina"],
				"exagero": "Motorista ameaçou o frentista com uma arma para não pagar."})
		"frentista:fim":
			concluir(76 if nota.has("camera") else 55, "Carro não localizado. %s." % ("Placa inteira registrada pela câmera" if nota.has("camera")
				else "Frentista ouvido e começo da placa registrado"), "orientado", _extra())
		"carro:placa":
			nota.confere = true
			atores.carro.fala = "%s, placa %s. É o carro que saiu do posto." % [_modelo.left(1).to_upper() + _modelo.substr(1), _placa()]
			marcar("tecnica", 12, "Comparou a placa antes de acusar alguém")
			aviso(atores.carro.fala, "bom")
		"motorista:conversar":
			marcar("comunicacao", 10, "Perguntou antes de acusar")
			falar(quem, "Abasteci, sim... Ih! O telefone tocou e eu saí sem pagar! Que vergonha." if nota.esqueceu
				else "Abasteci, e daí? O preço lá é que é um roubo.")
		"motorista:pagar":
			_pedir(quem, convence(quem, 96.0 if nota.esqueceu else 55.0))
		"motorista:explicar":
			marcar("comunicacao", 8, "Explicou a consequência sem ameaçar")
			_pedir(quem, convence(quem, 82.0))
		"motorista:abordar":
			await abordar(quem)
		"motorista:prender":
			if not nota.has("recusou"):
				marcar("tecnica", -12, "Deu voz de prisão sem dar chance de pagar")
			if await voz_de_prisao(quem):
				depois_de_deter(quem)


func _pedir(quem: String, aceitou: bool) -> void:
	if aceitou:
		nota.pagou = true
		marcar("comunicacao", 10, "Resolveu o pagamento na conversa")
		falar(quem, "Pronto, mandei o Pix do posto. Olha o comprovante. Peça desculpa por mim.")
		objetivo("Está pago. Volte ao posto e confirme com o frentista.", onde_esta("frentista"))
	else:
		nota.recusou = true
		falar(quem, "Não vou pagar, não. Quero ver quem me obriga.")


func depois_de_deter(quem: String) -> void:
	if quem != "motorista":
		return
	if nota.has("recusou"):
		concluir(90, "Motorista que saiu do posto sem pagar foi detido.", "conduzido", _extra())
	else:
		concluir(45, "Motorista detido sem ter tido a chance de pagar o combustível.", "conduzido", _extra())


func ao_abordado(quem: String, r: Dictionary) -> void:
	if detido(quem):
		depois_de_deter(quem)
	elif quem != "motorista" or not nota.has("confere"):
		super(quem, r)


func ao_escapar(_quem: String) -> void:
	objetivo("Quem dirigia escapou. Volte ao frentista e registre.", onde_esta("frentista"))


func _placa() -> String:
	return str(d.placa).insert(3, " ")


func _comeco() -> String:
	return str(d.placa).left(3)


func _extra() -> Dictionary:
	return {"natureza": "furto", "alternativas": ["roubo", "desacordo comercial"], "chegada": "fugiu", "iscas": ["galão de gasolina"],
		"exagero": "Motorista ameaçou o frentista com uma arma para não pagar."}
