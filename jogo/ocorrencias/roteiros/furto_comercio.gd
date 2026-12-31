extends "base.gd"
## Furto em comércio: autor contido pelo segurança, autor que correu, ou cliente acusado por engano.

const VARIACOES := {"contido": 3.0, "fugiu": 3.0, "engano": 2.0}
const DESPACHOS := {
	"contido": "Segurança segurou uma pessoa que teria saído da loja sem pagar.",
	"fugiu": "Furto em comércio, autor saiu correndo com mercadoria. Fato há poucos minutos.",
	"engano": "Comerciante diz que pegou um cliente furtando e quer a polícia no local.",
}


func montar() -> void:
	pessoa("gerente", "comerciante", ponto(0.0), {"rotulo": "gerente da loja", "bo": ["Vítima", "Solicitante"],
		"temperamento": "nervoso", "fala": "Ainda bem que vieram. Estou cansado disso, toda semana é um."})
	match variacao():
		"contido":
			pessoa("seguranca", "testemunha", ponto(3.6), {"genero": "m", "rotulo": "segurança", "bo": ["Testemunha"],
				"fala": "Peguei na porta. Está com as carnes na mochila."})
			pessoa("autor", "suspeito", ponto(2.2), {"rotulo": "pessoa retida", "idade": rng.randi_range(19, 45),
				"temperamento": "assustado", "bo": ["Autor"], "itens": ["duas peças de carne furtadas"], "animar": "sentar_chao",
				"fala": "Eu ia pagar... não, não ia. Desculpa. Estou sem serviço desde março."})
			nota.humilhado = atraso > 0
		"fugiu":
			pessoa("cliente", "testemunha", ponto(4.0), {"rotulo": "cliente", "bo": ["Testemunha"],
				"fala": "Passou voando por mim! Quase me derrubou."})
			if atraso < 2:
				pessoa("autor", "suspeito", ponto(48.0), {"genero": "m", "rotulo": "homem de mochila", "idade": 24,
					"temperamento": "nervoso", "procurado_na_rua": true, "bo": ["Autor"], "itens": ["três garrafas de uísque furtadas", "documento"],
					"fala": "Que foi, senhor? Estou indo para casa."})
			pessoa("parecido", "civil", ponto(-46.0), {"genero": "m", "rotulo": "homem de mochila", "idade": 26, "procurado_na_rua": true,
				"itens": ["marmita", "uniforme de cozinha", "documento"], "fala": "Opa. Estou atrasado para o serviço, algum problema?"})
		"engano":
			pessoa("cliente", "civil", ponto(2.2), {"rotulo": "cliente", "temperamento": "nervoso",
				"bo": ["Vítima", "Parte envolvida"], "itens": ["sacola de compras", "recibo"],
				"fala": "Eu paguei! Paguei e estão me tratando feito ladrão na frente de todo mundo!"})


func ao_chegar() -> void:
	objetivo({"contido": "Ouça o gerente e a pessoa retida.", "fugiu": "Pegue as características e procure por perto.",
		"engano": "Ouça os dois lados antes de decidir."}[variacao()], ponto(0.0))
	if nota.get("humilhado", false):
		falar("seguranca", "Fala para eles o que você fez! Fala alto!")


func opcoes(quem: String) -> Array:
	match variacao() + ":" + quem:
		"contido:gerente":
			var ok := feito(quem, "ouvir")
			return [op(quem, "ouvir", "Perguntar o que foi levado"),
				op(quem, "nota_fiscal", "Conferir a mercadoria e o valor", ok),
				op(quem, "acordo", "Perguntar se aceita a devolução e não quer levar adiante", ok and feito("autor", "ouvir")),
				op(quem, "liberar", "Devolver a carne e liberar com registro", nota.has("sem_queixa") and existe("autor")),
				op(quem, "fugiu", "Registrar a fuga e encerrar", ok and not existe("autor"))]
		"contido:seguranca":
			return [op(quem, "parar", "Mandar parar a humilhação", nota.humilhado),
				op(quem, "como", "Perguntar como foi a contenção")]
		"contido:autor":
			return [op(quem, "ouvir", "Ouvir com calma"),
				op(quem, "saude", "Perguntar se tem algum ferimento"),
				op(quem, "rede", "Indicar o CRAS e a assistência do bairro", feito(quem, "ouvir")),
				op(quem, "abordar", "Fazer a abordagem completa", valido(atores[quem].no)),
				op(quem, "prender", "Dar voz de prisão por furto", feito("gerente", "ouvir"),
					"Leva ao distrito. Se o gerente aceitar a devolução, há outra saída.", true)]
		"fugiu:gerente":
			return [op(quem, "ouvir", "Pedir características e direção"),
				op(quem, "camera", "Ver a câmera", feito(quem, "ouvir")),
				op(quem, "fim", "Encerrar a busca e registrar", feito(quem, "ouvir"), "Só depois de procurar nas calçadas por perto.")]
		"fugiu:cliente":
			return [op(quem, "ouvir", "Perguntar o que viu")]
		"fugiu:autor":
			return [op(quem, "conversar", "Cumprimentar e perguntar de onde vem"),
				op(quem, "abordar", "Fazer a abordagem completa", valido(atores[quem].no)),
				risco(op(quem, "mochila", "Pedir para ver a mochila", true, "", true), "a pessoa pode se assustar. Converse antes.", not feito(quem, "conversar"))]
		"fugiu:parecido":
			return [op(quem, "conversar", "Cumprimentar e perguntar de onde vem"),
				risco(op(quem, "mochila", "Pedir para ver a mochila"), "a pessoa pode se assustar. Converse antes.", not feito(quem, "conversar")),
				risco(op(quem, "prender", "Dar voz de prisão por furto", true, "", true), "mochila parecida não prova nada. Pode ser a pessoa errada.")]
		"engano:gerente":
			return [op(quem, "ouvir", "Perguntar o que viu de fato"),
				op(quem, "camera", "Pedir para conferir o caixa e a câmera", feito(quem, "ouvir")),
				op(quem, "desculpa", "Mostrar que a compra foi paga e orientar", nota.has("recibo")),
				op(quem, "fim", "Encerrar com as partes orientadas", nota.has("recibo"))]
		"engano:cliente":
			return [op(quem, "ouvir", "Ouvir a versão, longe da porta"),
				op(quem, "recibo", "Perguntar se tem o recibo", feito(quem, "ouvir") and not nota.has("recibo")),
				op(quem, "direito", "Explicar que pode registrar o constrangimento", nota.has("recibo")),
				risco(op(quem, "prender", "Dar voz de prisão por furto", not nota.has("recibo"), "", true),
					"ninguém conferiu o caixa nem o recibo.")]
	return []


func motivo_abordagem(quem: String) -> Dictionary:
	if quem == "autor":
		return {"motivo": "Suspeita de furto na loja", "fundada": feito("gerente", "ouvir"),
			"autor": variacao() == "contido", "infracao": "detido"}
	if quem == "parecido":
		return {"motivo": "Mochila parecida com a descrita", "fundada": false, "autor": false, "infracao": ""}
	return super(quem)


func escolheu(quem: String, o: String) -> void:
	match variacao():
		"contido":
			await _contido(quem, o)
		"fugiu":
			await _fugiu(quem, o)
		"engano":
			await _engano(quem, o)


func _contido(quem: String, o: String) -> void:
	match quem + ":" + o:
		"gerente:ouvir":
			falar(quem, "Duas peças de carne, uns cento e quarenta reais. Queria mesmo era dar um susto, sabe?")
			marcar("comunicacao", 6, "Ouviu o gerente")
		"gerente:nota_fiscal":
			falar(quem, "Olha o preço aqui. Cento e trinta e oito e noventa. Embalagem fechada, dá até para vender.")
			marcar("tecnica", 10, "Conferiu a mercadoria e o valor")
		"gerente:acordo":
			if convence(quem, 72.0 + (10.0 if feito("autor", "rede") else 0.0)):
				nota.sem_queixa = true
				falar(quem, "Devolveu, está bom. Não quero ver ninguém preso por carne. Mas registra.")
				marcar("comunicacao", 10, "Construiu uma saída com o gerente")
			else:
				falar(quem, "Não. Se eu deixar passar, amanhã tem fila. Quero levar adiante.")
		"gerente:liberar":
			concluir(88, "Mercadoria devolvida. O gerente não quis levar adiante e a pessoa foi orientada.", "restituido",
				_extra_furto("controlada"))
		"gerente:fugiu":
			concluir(35, "A pessoa retida fugiu durante a ocorrência. Fato registrado.", "orientado", _extra_furto("controlada"))
		"seguranca:parar":
			nota.humilhado = false
			falar(quem, "Tá, desculpa. A gente fica nervoso.")
			marcar("tecnica", 12, "Interrompeu a humilhação")
		"seguranca:como":
			falar(quem, "Segurei pelo braço até sentar. Ninguém bateu em ninguém.")
			marcar("tecnica", 6, "Checou como foi a contenção")
		"autor:ouvir":
			falar(quem, "Peguei para levar para casa. São dois filhos. Não estou justificando, só estou contando.")
			marcar("comunicacao", 8, "Ouviu também o autor")
		"autor:saude":
			falar(quem, "Só o braço, onde me seguraram. Não foi nada.")
			marcar("tecnica", 6, "Perguntou sobre ferimento")
		"autor:rede":
			falar(quem, "Nem sabia que tinha isso aqui perto. Vou lá, sim. Valeu.")
			marcar("comunicacao", 6, "Indicou a rede de assistência")
		"autor:abordar":
			await abordar(quem)
		"autor:prender":
			if await voz_de_prisao(quem):
				depois_de_deter(quem)


func _fugiu(quem: String, o: String) -> void:
	match quem + ":" + o:
		"gerente:ouvir":
			falar(quem, "Três garrafas de uísque. Homem novo, mochila preta, camiseta cinza. Foi andando pela calçada, não sei para que lado.")
			marcar("comunicacao", 6, "Colheu as características com o gerente")
			pista = "Procure um homem novo de mochila nas calçadas próximas e converse antes de decidir."
			objetivo(pista, ponto(0.0))
		"gerente:camera":
			nota.camera = true
			falar(quem, "Olha: tênis vermelho e uma fita branca na mochila. Dá para ver bem.")
			marcar("tecnica", 12, "Usou a câmera antes de procurar")
		"gerente:fim":
			concluir(74 if feito("cliente", "ouvir") or nota.has("camera") else 55,
				"Autor não localizado. Características e imagens registradas.", "orientado", _extra_furto("fugiu"))
		"cliente:ouvir":
			falar(quem, "Mochila azul, tenho certeza. Ou era preta? O tênis era vermelho, isso eu vi. Foi na contramão dos carros."
				if atraso < 2 else "Mochila azul, tenho certeza. Ou era preta? Mas já faz tempo, ele deve estar longe.")
			marcar("tecnica", 6, "Cruzou o relato da testemunha")
		"autor:conversar", "parecido:conversar":
			marcar("comunicacao", 5, "Abriu a conversa com educação")
			falar(quem, "Da casa da minha tia. Da... da academia. Posso ir?" if quem == "autor"
				else "Sou cozinheiro, entro daqui a pouco. Pode ligar para o restaurante se quiser.")
		"autor:abordar":
			await abordar(quem)
		"autor:mochila":
			if convence(quem, 60.0 if nota.has("camera") else 40.0):
				falar(quem, "Tá... é o uísque. Eu ia vender.")
				if await voz_de_prisao(quem):
					depois_de_deter(quem)
			else:
				fugir(quem)
		"parecido:mochila":
			falar(quem, "Marmita, uniforme, documento. Pode olhar. Só não me atrasa mais, por favor.")
			if feito(quem, "conversar"):
				marcar("tecnica", 3, "Conferiu a pessoa parecida sem constranger")
			else:
				marcar("tecnica", -4, "Pediu a mochila sem explicar o motivo")
			sair(quem)
		"parecido:prender":
			falar(quem, "Preso? Eu estou indo trabalhar! Isso está errado!")
			_pessoa_errada(quem)


func _engano(quem: String, o: String) -> void:
	match quem + ":" + o:
		"gerente:ouvir":
			falar(quem, "Vi colocando na sacola e saindo rápido. Bom... passar no caixa, eu não vi. Mas a gente conhece, né?")
			marcar("tecnica", 8, "Separou o que foi visto do que foi suposto")
		"gerente:camera":
			nota.recibo = true
			falar(quem, "Deixa eu ver... caixa dois. É. Pagou. Ai, meu Deus.")
			marcar("tecnica", 14, "Conferiu a câmera antes de decidir")
		"gerente:desculpa":
			falar(quem, "Pode dizer que eu peço desculpa. Desculpa mesmo. Vou falar com a equipe da loja.")
			marcar("comunicacao", 12, "Conseguiu um pedido de desculpas")
		"gerente:fim":
			concluir(96 if feito(quem, "desculpa") else 80, "Acusação sem base: a compra estava paga. Partes orientadas.", "orientado",
				_extra_engano())
		"cliente:ouvir":
			falar(quem, "Comprei fralda e leite. Paguei em dinheiro. Nem me deixaram abrir a sacola.")
			marcar("comunicacao", 10, "Tirou a pessoa da exposição para ouvir")
		"cliente:recibo":
			nota.recibo = true
			falar(quem, "Está no bolso, junto do troco. Olha aqui. Viu?")
			marcar("tecnica", 10, "Pediu a prova simples antes de revistar")
		"cliente:direito":
			falar(quem, "Vou pensar. Só de ouvir isso já me sinto gente de novo.")
			marcar("comunicacao", 6, "Informou os direitos de quem foi acusado")
		"cliente:prender":
			falar(quem, "Preso por comprar fralda? O recibo está no meu bolso!")
			_pessoa_errada(quem)


func _pessoa_errada(quem: String) -> void:
	excesso("Deu voz de prisão sem conferir se era a pessoa certa")
	var i := await perguntar(titulo(quem), atores[quem].fala, [
		{"id": "voltar_atras", "texto": "Voltar atrás, pedir desculpa e liberar"},
		{"id": "manter", "texto": "Manter a prisão e algemar", "dica": "Risco: não há prova. A nota despenca."}])
	if i == 1:
		deter(quem)
		depois_de_deter(quem)
	elif existe(quem):
		marcar("comunicacao", 5, "Reconheceu o erro e pediu desculpa")
		if variacao() == "fugiu":
			sair(quem)


func depois_de_deter(quem: String) -> void:
	if quem != "autor":
		d.excessos = int(d.excessos) + 1
		concluir(5, "Pessoa sem relação com furto foi conduzida ao distrito.", "conduzido",
			_extra_engano() if variacao() == "engano" else _extra_furto("fugiu"))
		return
	arrecadar(atores.autor.ficha.itens[0])
	concluir(84 if variacao() == "contido" else 95, "Autor do furto detido e mercadoria recuperada.", "conduzido",
		_extra_furto("controlada" if variacao() == "contido" else "fugiu"))


func ao_abordado(quem: String, r: Dictionary) -> void:
	if detido(quem):
		depois_de_deter(quem)
	elif quem == "autor" and variacao() == "fugiu" and r.decisao == "liberado":
		marcar("tecnica", -14, "Liberou o autor do furto")
		sair(quem)
		objetivo("Volte ao gerente e registre.", ponto(0.0))
	elif quem == "parecido":
		sair(quem)
	else:
		super(quem, r)


func ao_escapar(_quem: String) -> void:
	objetivo("O autor escapou. Volte ao gerente e registre.", ponto(0.0))


func _extra_furto(chegada: String) -> Dictionary:
	return {"natureza": "furto", "alternativas": ["roubo", "receptação"], "chegada": chegada, "iscas": ["faca", "dinheiro do caixa"],
		"exagero": "Autor ameaçou os funcionários com uma faca e levou o dinheiro do caixa."}


func _extra_engano() -> Dictionary:
	return {"natureza": "desentendimento comercial", "alternativas": ["furto", "calúnia"], "chegada": "controlada",
		"iscas": ["mercadoria furtada"], "exagero": "Cliente flagrado com mercadoria e liberado por falta de prova."}
