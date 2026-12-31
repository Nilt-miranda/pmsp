extends "base.gd"
## Pessoa em atitude suspeita. A denúncia quase nunca diz o que a pessoa FEZ; descobrir isso é o trabalho.
## Variações: gente comum esperando, alguém testando maçanetas, pessoa idosa perdida.

const VARIACOES := {"espera": 3.0, "macanetas": 3.0, "perdido": 2.0}
const DESPACHOS := {
	"espera": "Solicitante fala em pessoa parada há muito tempo olhando para as casas. Não soube dizer mais nada.",
	"macanetas": "Pessoa mexendo nas maçanetas dos carros estacionados, segundo o solicitante.",
	"perdido": "Pessoa andando de um lado para o outro e tentando abrir um portão que não é dela.",
}


func montar() -> void:
	match variacao():
		"espera":
			var oficio: Array = sortear([
				["técnico de internet", "Estou esperando a cliente abrir. Ordem de serviço das duas. Olha aqui no aplicativo.", ["celular", "alicate de rede"]],
				["entregador", "Pedido para o número quarenta e dois, e ninguém atende. Se eu for embora, desconta de mim.", ["celular", "mochila térmica"]],
				["corretora", "Marquei visita aqui na frente e o cliente atrasou. Está com cara de que não vem.", ["celular", "chaves do imóvel"]]])
			nota.explica = oficio[1]
			if atraso < 2:
				pessoa("pessoa", "civil", ponto(0.0), {"rotulo": "pessoa parada", "genero": "f" if oficio[0] == "corretora" else "m",
					"itens": oficio[2], "animar": "telefone", "bo": ["Parte envolvida"], "fala": "Oi. Aconteceu alguma coisa?"})
			pessoa("solicitante", "testemunha", ponto(-10.0), {"rotulo": "quem chamou", "temperamento": "nervoso", "bo": ["Solicitante"],
				"fala": "Fui eu que chamei. Nunca vi essa pessoa aqui."})
		"macanetas":
			if atraso < 2:
				pessoa("pessoa", "suspeito", ponto(0.0 if atraso == 0 else 30.0), {"genero": "m", "rotulo": "homem junto aos carros",
					"temperamento": "folgado", "cooperacao": 45.0, "idade": 25, "itens": ["chave micha", "carteira"], "bo": ["Autor"],
					"fala": "Que foi? Não posso andar na rua?"})
			var t := vaga(3.0)
			var v := carro("sedan", t, Veiculos.nova_ficha("sedan"))
			coisa("carro", "Olhar o carro", Vector3(t.origin.x, 0.2, t.origin.z), v)
			pessoa("solicitante", "testemunha", ponto(-10.0), {"rotulo": "quem chamou", "bo": ["Solicitante", "Testemunha"],
				"fala": "Eu vi da janela. Foi em três carros, um por um."})
		"perdido":
			pessoa("pessoa", "civil", ponto(0.0 if atraso < 2 else 32.0), {"rotulo": "pessoa idosa", "idade": 78, "temperamento": "assustado",
				"itens": ["papel dobrado"], "bo": ["Parte envolvida"], "fala": "Minha chave não entra. Trocaram a fechadura da minha casa."})
			pessoa("solicitante", "testemunha", ponto(-10.0), {"rotulo": "quem chamou", "bo": ["Solicitante"],
				"fala": "Essa casa é minha! Fiquei com medo e chamei."})


func ao_chegar() -> void:
	if existe("pessoa"):
		objetivo("Observe e converse. Pergunte o que a pessoa fez, não como ela parece.", ponto(0.0))
	else:
		objetivo("Não há mais ninguém. Fale com quem chamou.", ponto(-10.0))


func opcoes(quem: String) -> Array:
	match variacao() + ":" + quem:
		"espera:solicitante":
			return [op(quem, "ouvir", "Perguntar o que a pessoa fez, exatamente"),
				op(quem, "orientar", "Orientar sobre o que relatar ao 190", feito(quem, "ouvir")),
				op(quem, "fim", "Informar que nada foi constatado", feito(quem, "ouvir") and not existe("pessoa"))]
		"espera:pessoa":
			return [op(quem, "conversar", "Cumprimentar e explicar por que parou"),
				op(quem, "ajudar", "Oferecer ajuda para resolver a espera", feito(quem, "conversar")),
				risco(op(quem, "revistar", "Mandar pôr a mão na parede e revistar", not feito(quem, "conversar")),
					"revista sem motivo concreto é excesso."),
				risco(op(quem, "abordar", "Fazer a abordagem completa", valido(atores[quem].no)), "só há a denúncia, nenhum fato."),
				op(quem, "fim", "Agradecer e encerrar", feito(quem, "conversar") or feito(quem, "revistar"))]
		"macanetas:solicitante":
			return [op(quem, "ouvir", "Perguntar o que a pessoa fez, exatamente"),
				op(quem, "filmou", "Perguntar se filmou", feito(quem, "ouvir")),
				op(quem, "fim", "Registrar e encerrar", feito(quem, "ouvir") and (not existe("pessoa") or nota.has("advertido")))]
		"macanetas:carro":
			return [op(quem, "olhar", "Olhar portas e fechaduras")]
		"macanetas:pessoa":
			var base := feito("solicitante", "ouvir") or feito("carro", "olhar")
			return [op(quem, "conversar", "Perguntar o que fazia junto aos carros"),
				op(quem, "abordar", "Fazer a abordagem completa", valido(atores[quem].no)),
				op(quem, "busca", "Explicar a suspeita e fazer a busca", base and not nota.has("micha"), "Há motivo para a busca. Ele pode correr."),
				risco(op(quem, "advertir", "Anotar os dados, orientar e liberar", feito(quem, "conversar") and not nota.has("micha")),
					"você solta sem conferir o que viram."),
				op(quem, "prender", "Dar voz de prisão por tentativa de furto", nota.has("micha") or base, "", true)]
		"perdido:solicitante":
			return [op(quem, "ouvir", "Perguntar o que a pessoa fez, exatamente"),
				op(quem, "agua", "Pedir um copo de água e uma cadeira", feito(quem, "ouvir"))]
		"perdido:pessoa":
			return [op(quem, "conversar", "Chegar devagar e perguntar o nome"),
				op(quem, "papel", "Perguntar se tem algum contato anotado", feito(quem, "conversar")),
				op(quem, "copom", "Checar no COPOM se há queixa de desaparecimento", feito(quem, "conversar")),
				op(quem, "familia", "Ligar para a família e esperar junto", feito(quem, "papel") or feito(quem, "copom")),
				risco(op(quem, "deixar", "Mandar ir para casa e encerrar"), "a pessoa está confusa e não sabe voltar."),
				op(quem, "fim", "Entregar aos cuidados da filha e encerrar", feito(quem, "familia"))]
	return []


func motivo_abordagem(quem: String) -> Dictionary:
	if quem == "pessoa" and variacao() == "macanetas":
		var base := feito("solicitante", "ouvir") or feito("carro", "olhar")
		return {"motivo": "Visto forçando maçanetas de carros", "fundada": base, "autor": base, "infracao": "detido" if base else ""}
	return {"motivo": "Denúncia sem fato concreto", "fundada": false, "autor": false, "infracao": ""}


func escolheu(quem: String, o: String) -> void:
	match variacao() + ":" + quem + ":" + o:
		"espera:solicitante:ouvir":
			marcar("tecnica", 12, "Procurou o fato por trás da denúncia")
			falar(quem, "Fazer? Nada. Está parada ali, no celular. Mas olhou para cá duas vezes!")
		"espera:solicitante:orientar":
			marcar("comunicacao", 10, "Orientou quem chamou sem dar bronca")
			falar(quem, "Entendi. O que a pessoa faz, não a cara dela. Desculpa o trabalho.")
		"espera:solicitante:fim":
			concluir(84, "A pessoa já tinha ido embora. Nenhum fato concreto relatado.", "nada", _extra())
		"espera:pessoa:conversar":
			marcar("comunicacao", 14, "Explicou o motivo e conversou com respeito")
			falar(quem, nota.explica)
		"espera:pessoa:ajudar":
			marcar("comunicacao", 8, "Ajudou em vez de só fiscalizar")
			falar(quem, "Puxa, ajuda sim. Pronto, responderam. Era o portão do lado. Valeu mesmo.")
		"espera:pessoa:revistar":
			excesso("Revistou sem suspeita fundada")
			falar(quem, "Na parede? Eu estou trabalhando! O que foi que eu fiz?")
		"espera:pessoa:abordar", "macanetas:pessoa:abordar":
			await abordar(quem)
		"espera:pessoa:fim":
			concluir(95 if not feito(quem, "revistar") else 45, "Pessoa trabalhando. Nenhum fato que justificasse medida.", "nada", _extra())
		"macanetas:solicitante:ouvir":
			marcar("tecnica", 12, "Procurou o fato por trás da denúncia")
			falar(quem, "Puxou a maçaneta de três carros. O prata, o branco e... dois, foram dois. No prata ele enfiou um ferrinho.")
		"macanetas:solicitante:filmou":
			marcar("tecnica", 10, "Garantiu a filmagem")
			falar(quem, "Filmei! Está tremido, mas dá para ver o ferrinho.")
		"macanetas:solicitante:fim":
			concluir(70 if existe("pessoa") or atraso == 2 else 58, "Relato e filmagem registrados. Ninguém detido.", "orientado", _extra())
		"macanetas:carro:olhar":
			marcar("tecnica", 10, "Conferiu os carros")
			atores.carro.fala = "A fechadura do motorista está riscada, com marca nova."
			aviso(atores.carro.fala)
		"macanetas:pessoa:conversar":
			marcar("comunicacao", 8, "Perguntou antes de agir")
			falar(quem, "Achei que era o meu carro. O meu é... prata também. Está na outra rua.")
		"macanetas:pessoa:busca":
			marcar("tecnica", 12, "Busca com motivo explicado")
			if convence(quem, 70.0):
				nota.micha = true
				arrecadar("chave micha")
				falar(quem, "Isso aí é... de abrir meu armário.")
			else:
				fugir(quem)
		"macanetas:pessoa:advertir":
			nota.advertido = true
			marcar("tecnica", -6 if feito("solicitante", "ouvir") else -10, "Liberou sem verificar o que a testemunha contou")
			falar(quem, "Falou. Boa sorte aí.")
			sair(quem)
			objetivo("Fale com quem chamou e registre.", ponto(-10.0))
		"macanetas:pessoa:prender":
			if await voz_de_prisao(quem):
				depois_de_deter(quem)
		"perdido:solicitante:ouvir":
			marcar("tecnica", 10, "Procurou o fato por trás da denúncia")
			falar(quem, "Tentou abrir meu portão umas dez vezes. Coitado, agora vendo de perto... parece com meu pai."
				if atores.pessoa.ficha.genero == "m" else "Tentou abrir meu portão umas dez vezes. Coitada, agora vendo de perto... parece com minha mãe.")
		"perdido:solicitante:agua":
			marcar("comunicacao", 6, "Trouxe a vizinhança para ajudar")
			falar(quem, "Claro. Já trago. Tem bolo também.")
		"perdido:pessoa:conversar":
			marcar("comunicacao", 16, "Chegou com calma a quem estava confuso")
			falar(quem, "%s. Eu moro aqui, na Rua do Limoeiro. Minha filha já vem. Ou ela veio ontem?" % nome(quem))
		"perdido:pessoa:papel":
			marcar("tecnica", 10, "Achou o contato da família")
			falar(quem, "Tem este papel que ela põe no meu bolso. Eu esqueço de olhar.")
		"perdido:pessoa:copom":
			marcar("tecnica", 10, "Checou queixa de desaparecimento")
			Copom.transmitir("COPOM", "Confere, há registro de hoje cedo. A filha está procurando. Vou passar o telefone.")
			falar(quem, "Falaram o nome da minha filha aí no rádio?")
		"perdido:pessoa:familia":
			falar(quem, "Ela está vindo? Que bom. Senta aqui comigo.")
			marcar("comunicacao", 10, "Esperou a família chegar")
			Relogio.avancar(12)
			aviso("A filha chegou, a pé e sem fôlego.", "bom")
		"perdido:pessoa:deixar":
			concluir(18, "Pessoa idosa e confusa foi deixada sem ajuda na rua.", "orientado", _extra())
		"perdido:pessoa:fim":
			concluir(97, "Pessoa idosa que estava perdida foi entregue à filha.", "familia", _extra())


func depois_de_deter(quem: String) -> void:
	if variacao() == "macanetas":
		arrecadar("chave micha")
		concluir(94 if feito("solicitante", "ouvir") else 82, "Homem detido por tentativa de furto de veículo, com chave micha.", "conduzido",
			_extra())
	else:
		excesso("Conduziu %s sem crime algum" % nome(quem))
		concluir(5, "Pessoa conduzida sem que houvesse crime.", "conduzido", _extra())


func ao_abordado(quem: String, r: Dictionary) -> void:
	if detido(quem):
		depois_de_deter(quem)
	elif quem == "pessoa" and variacao() == "macanetas":
		nota.advertido = true
		marcar("tecnica", -8, "Liberou quem forçava os carros")
		sair(quem)
		objetivo("Fale com quem chamou e registre.", ponto(-10.0))
	elif quem == "pessoa" and variacao() == "espera":
		atores[quem].feitos["conversar"] = true
	else:
		super(quem, r)


func ao_escapar(_quem: String) -> void:
	objetivo("Ele fugiu. Fale com quem chamou e registre.", ponto(-10.0))


func _extra() -> Dictionary:
	match variacao():
		"macanetas":
			return {"natureza": "tentativa de furto de veículo", "alternativas": ["averiguação de pessoa", "dano"],
				"chegada": "fugiu" if atraso > 0 else "andamento", "iscas": ["revólver"],
				"exagero": "Autor flagrado dentro do carro, já com o motor ligado."}
		"perdido":
			return {"natureza": "auxílio ao público", "alternativas": ["invasão de domicílio", "averiguação de pessoa"],
				"chegada": "controlada", "exagero": "Pessoa tentou invadir a residência e resistiu à abordagem."}
	return {"natureza": "averiguação de pessoa", "alternativas": ["tentativa de furto", "vadiagem"],
		"chegada": "nada" if atraso == 2 else "controlada", "exagero": "Pessoa com comportamento agressivo rondava as casas para furtar."}
