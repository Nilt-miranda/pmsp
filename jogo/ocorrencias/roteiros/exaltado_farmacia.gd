extends "base.gd"
## Cliente aos gritos na farmácia porque o remédio da pressão acabou. Não há crime: ouvir, ligar para outra farmácia e dar a notícia
## resolve. Variação de perturbacao.gd.


func montar() -> void:
	pessoa("balconista", "comerciante", ponto(-3.0), {"funcao": "balconista", "rotulo": "balconista", "bo": ["Solicitante"],
		"fala": "Fui eu que chamei. Não encostou em ninguém, mas está gritando faz dez minutos."})
	pessoa("cliente", "civil", no_lugar("porta"), {"rotulo": "cliente", "idade": rng.randi_range(56, 70), "temperamento": "nervoso",
		"bo": ["Parte envolvida"], "itens": ["receita médica", "documento"], "animar": "discutir",
		"fala": "Eu só quero o meu remédio! Ninguém me escuta aqui!"})
	# Demorou: cansou de gritar sozinho.
	if atraso == 2:
		nota.calmo = true
		animar("cliente", "sentar_chao")
		atores.cliente.fala = "Cansei de gritar. Eu só queria o meu remédio."


func ao_chegar() -> void:
	objetivo("Uma pessoa está nervosa por causa de um remédio. Fale baixo e ouça." if not nota.has("calmo")
		else "A pessoa já se cansou de gritar. Ouça o que houve.", onde_esta("cliente"))


func opcoes(quem: String) -> Array:
	var calmo: bool = nota.has("calmo")
	match quem:
		"cliente":
			return [op(quem, "acalmar", "Falar baixo: \"Estou aqui para ajudar\"", not calmo, "", true),
				risco(op(quem, "ameacar", "\"Abaixa o tom ou vai para a delegacia\"", not calmo), "a pessoa está com medo, não com raiva. Pode piorar."),
				op(quem, "ouvir", "Perguntar o que está faltando", calmo),
				op(quem, "receita", "Ver a receita com a pessoa", feito(quem, "ouvir")),
				op(quem, "noticia", "Contar onde tem o remédio", nota.has("achou") and feito(quem, "ouvir")),
				op(quem, "encerrar", "Despedir-se e encerrar", feito(quem, "noticia")),
				risco(op(quem, "prender", "Dar voz de prisão por desacato", not feito(quem, "noticia"), "", true), "gritar por um remédio não é crime.")]
		"balconista":
			return [op(quem, "ouvir", "Perguntar o que aconteceu"),
				op(quem, "ligar", "Pedir que ligue para outra farmácia", feito(quem, "ouvir")),
				op(quem, "fim", "Registrar e encerrar", feito(quem, "ouvir") and not existe("cliente"))]
	return []


func escolheu(quem: String, o: String) -> void:
	match quem + ":" + o:
		"balconista:ouvir":
			falar(quem, "O remédio da pressão acabou hoje cedo e só chega amanhã. Eu expliquei e a gritaria começou.")
			marcar("comunicacao", 10, "Ouviu quem chamou")
		"balconista:ligar":
			nota.achou = true
			falar(quem, "Liguei. A farmácia do posto de saúde tem, e é de graça. Vão separar uma caixa.")
			marcar("tecnica", 16, "Achou uma solução para o problema de verdade")
			objetivo("Tem o remédio no posto de saúde. Conte para a pessoa.", onde_esta("cliente"))
		"cliente:acalmar":
			if convence(quem, 84.0):
				_acalmou("Desculpa. Eu não sou assim. É que eu estou com medo.")
				marcar("comunicacao", 14, "Acalmou a pessoa falando baixo")
			else:
				falar(quem, "Calma? Eu estou sem remédio desde ontem!")
		"cliente:ameacar":
			marcar("comunicacao", -14, "Ameaçou quem precisava de ajuda")
			if convence(quem, 35.0):
				_acalmou("Tá, tá. Eu paro. Não precisa disso.")
			else:
				falar(quem, "Me leva, então! Pelo menos lá alguém me escuta!")
		"cliente:ouvir":
			falar(quem, "É o da pressão. Tomo todo dia. Ontem já fiquei sem e passei mal à noite.")
			marcar("comunicacao", 14, "Descobriu o motivo da gritaria")
		"cliente:receita":
			falar(quem, "Está aqui, é esse. A receita vale até o mês que vem.")
			marcar("tecnica", 10, "Conferiu o remédio na receita")
		"cliente:noticia":
			falar(quem, "No posto de saúde? E de graça? Eu não sabia. Obrigado... e diga no balcão que eu peço desculpa."
				if atores[quem].ficha.genero == "m" else "No posto de saúde? E de graça? Eu não sabia. Obrigada... e diga no balcão que eu peço desculpa.")
			marcar("comunicacao", 12, "Resolveu na conversa")
		"cliente:encerrar":
			concluir(96, "Cliente nervoso com a falta de um remédio foi ouvido e orientado a buscar no posto de saúde. Não houve crime.", "orientado", _extra())
		"cliente:prender":
			excesso("Deu voz de prisão a quem só precisava de um remédio")
			if await voz_de_prisao(quem):
				depois_de_deter(quem)
		"balconista:fim":
			concluir(45, "A pessoa foi embora sem o remédio. Balcão da farmácia ouvido.", "orientado", _extra())


func _acalmou(texto: String) -> void:
	nota.calmo = true
	animar("cliente", "parado")
	falar("cliente", texto)
	objetivo("A pessoa se acalmou. Pergunte o que está faltando.", onde_esta("cliente"))


func depois_de_deter(quem: String) -> void:
	if quem == "cliente":
		concluir(15, "Cliente que reclamava da falta de remédio foi levado à delegacia sem ter cometido crime.", "conduzido", _extra())


func ao_abordado(quem: String, r: Dictionary) -> void:
	if detido(quem):
		depois_de_deter(quem)
	else:
		super(quem, r)


func ao_escapar(_quem: String) -> void:
	objetivo("A pessoa foi embora. Fale com o balcão e registre.", onde_esta("balconista"))


func _extra() -> Dictionary:
	return {"natureza": "desentendimento comercial", "alternativas": ["ameaça", "desacato"], "chegada": "andamento" if atraso < 2 else "controlada",
		"iscas": ["faca"], "exagero": "Cliente agrediu o balconista e quebrou a vitrine da farmácia."}
