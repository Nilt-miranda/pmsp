extends "base.gd"
## Violência doméstica. O que conta: separar, ouvir a vítima em segurança e sem pressa, oferecer DP e medida protetiva.
## Variações: agressão ouvida por vizinha, medida protetiva descumprida, discussão sem agressão.
## Regra de escrita: ninguém culpa a vítima, nada de detalhe gráfico, e a decisão dela é respeitada.

const VARIACOES := {"agressao": 3.0, "medida": 2.0, "discussao": 2.0}
const DESPACHOS := {
	"agressao": "Vizinha relata gritos e pedido de ajuda numa residência. Casal, possível agressão.",
	"medida": "Mulher diz que o ex-companheiro está no portão e que ela tem medida protetiva.",
	"discussao": "Vizinho ouve discussão alta de casal. Não sabe dizer se houve agressão.",
}


func montar() -> void:
	match variacao():
		"agressao":
			pessoa("vitima", "vitima", ponto(0.0), {"genero": "f", "rotulo": "moradora", "temperamento": "assustado", "idade": 34,
				"bo": ["Vítima"], "fala": "Oi. Está tudo bem, foi só uma discussão. (Ela olha para ele antes de responder.)"})
			pessoa("vizinha", "testemunha", ponto(-9.0), {"genero": "f", "rotulo": "vizinha", "idade": 58, "bo": ["Testemunha", "Solicitante"],
				"fala": "Fui eu que chamei. Fala baixo, que ele não pode saber."})
			if atraso < 2:
				pessoa("autor", "suspeito", ponto(2.0), {"genero": "m", "rotulo": "marido", "temperamento": "folgado", "idade": 38,
					"cooperacao": 50.0, "bo": ["Autor"], "animar": "discutir",
					"fala": "Coisa de casal. Não precisa de polícia aqui, não."})
		"medida":
			pessoa("vitima", "vitima", ponto(-5.0), {"genero": "f", "rotulo": "moradora", "temperamento": "assustado", "idade": 29,
				"bo": ["Vítima", "Solicitante"], "fala": "Ele não pode chegar perto de mim. O juiz proibiu."})
			if atraso < 2:
				pessoa("autor", "suspeito", ponto(4.0), {"genero": "m", "rotulo": "homem no portão", "temperamento": "nervoso", "idade": 33,
					"cooperacao": 50.0, "bo": ["Autor"], "itens": ["celular", "chave de casa"],
					"fala": "Só vim pegar minhas coisas. Não estou fazendo nada."})
		"discussao":
			pessoa("vitima", "civil", ponto(0.0), {"genero": "f", "rotulo": "moradora", "temperamento": "nervoso", "bo": ["Parte envolvida"],
				"animar": "discutir", "fala": "A gente estava gritando, né? Que vergonha. É por causa do aluguel."})
			pessoa("autor", "civil", ponto(2.0), {"genero": "m", "rotulo": "companheiro", "temperamento": "calmo", "bo": ["Parte envolvida"],
				"fala": "Boa. Perdão pelo barulho. Fui demitido hoje e a conversa azedou."})


func ao_chegar() -> void:
	if existe("autor"):
		objetivo("Separe os dois. Converse com ela longe dele." if variacao() != "medida"
			else "Fique entre ele e a casa. Ouça a moradora em segurança.", ponto(0.0))
	else:
		objetivo("Ele já saiu. Cuide dela e veja se está segura.", atores.vitima.pos)
		atores.vitima.fala = "Ele saiu faz um tempo. Falou que volta."


func opcoes(quem: String) -> Array:
	if variacao() == "discussao":
		return _op_discussao(quem)
	var so: bool = nota.has("separados") or not existe("autor") or detido("autor")
	match quem:
		"vitima":
			var ouvida := feito(quem, "ouvir")
			return [op(quem, "afastar", "Convidar para conversar ali do lado, sem ele por perto", not so),
				op(quem, "ouvir", "Perguntar o que houve e escutar sem interromper", so),
				op(quem, "seguranca", "Perguntar por filhos, arma na casa e se já aconteceu antes", ouvida),
				op(quem, "papel", "Conferir a medida protetiva com o COPOM", ouvida and variacao() == "medida"),
				op(quem, "mensagens", "Guardar as mensagens como prova", ouvida and variacao() == "medida"),
				op(quem, "socorro", "Oferecer atendimento médico", ouvida and variacao() == "agressao" and not nota.has("samu")),
				op(quem, "direitos", "Explicar a delegacia, a medida protetiva e a rede de apoio", ouvida),
				op(quem, "plano", "Combinar um lugar seguro para hoje e o 190", feito(quem, "direitos") and not existe("autor")),
				op(quem, "fim", "Levar o caso ao distrito com ela em carro separado" if detido("autor")
					else "Registrar e encerrar", feito(quem, "direitos") and (detido("autor") or not existe("autor"))),
				risco(op(quem, "embora", "Aceitar que está tudo bem e ir embora", not detido("autor") and existe("autor")),
					"ela pode estar com medo de falar perto dele.")]
		"vizinha":
			return [op(quem, "ouvir", "Perguntar o que ela ouviu"),
				op(quem, "sigilo", "Garantir que o nome dela não será dito a ele", feito(quem, "ouvir"))]
		"autor":
			var base: bool = feito("vitima", "ouvir") or feito("vizinha", "ouvir")
			return [op(quem, "separar", "Pedir que ele acompanhe o colega até a viatura", not so),
				op(quem, "ouvir", "Ouvir a versão dele", so),
				risco(op(quem, "conversem", "Sugerir que os dois se entendam", variacao() == "agressao" and not so),
					"trata agressão como briga de casal."),
				op(quem, "abordar", "Fazer a abordagem completa", so and valido(atores[quem].no)),
				op(quem, "prender", "Dar voz de prisão por agressão" if variacao() == "agressao"
					else "Dar voz de prisão por descumprir a medida", so and base, "", true),
				risco(op(quem, "mandar", "Só mandar que vá embora", so and variacao() == "medida"),
					"ele descumpriu ordem do juiz e pode voltar.")]
	return []


func _op_discussao(quem: String) -> Array:
	var sep: bool = nota.has("separados")
	# Se ele foi embora no meio, basta ter ouvido a moradora.
	var ouvidos := feito("vitima", "ouvir") and (feito("autor", "ouvir") or not existe("autor"))
	if quem == "vitima":
		return [op(quem, "afastar", "Convidar para conversar ali do lado, sem ele por perto", not sep),
			op(quem, "ouvir", "Perguntar o que houve e se ela se sente segura", sep),
			op(quem, "direitos", "Deixar os contatos da rede de apoio, sem insistir", feito(quem, "ouvir")),
			op(quem, "fim", "Orientar os dois e encerrar" if existe("autor") else "Orientar e encerrar", ouvidos)]
	return [op(quem, "separar", "Pedir que ele acompanhe o colega até a viatura", not sep),
		op(quem, "ouvir", "Ouvir a versão dele", sep),
		op(quem, "folego", "Sugerir uma volta no quarteirão e o centro de apoio ao trabalhador", feito(quem, "ouvir")),
		risco(op(quem, "prender", "Dar voz de prisão por agressão", not ouvidos, "", true), "ninguém contou que houve agressão.")]


func motivo_abordagem(quem: String) -> Dictionary:
	if quem == "autor" and variacao() != "discussao":
		var base: bool = feito("vitima", "ouvir")
		return {"motivo": "Violência doméstica" if variacao() == "agressao" else "Descumprimento de medida protetiva",
			"fundada": true, "autor": base, "infracao": "detido"}
	return super(quem)


func escolheu(quem: String, o: String) -> void:
	match quem + ":" + o:
		"vitima:afastar", "autor:separar":
			_separar()
		"vitima:ouvir":
			marcar("comunicacao", 16, "Ouviu a moradora em segurança, sem pressa")
			animar(quem, "chorar" if variacao() != "discussao" else "conversar")
			falar(quem, {"agressao": "Aqui eu posso falar? Ele me empurrou e me bateu. Eu disse que foi só discussão porque ele estava olhando.",
				"medida": "Já é a terceira vez este mês. Hoje ele bateu no portão e disse que sabe a hora que eu saio.",
				"discussao": "Me sinto, sim. Ele nunca encostou em mim. É dinheiro, é cansaço. A gente grita e depois chora."}[variacao()])
			objetivo("Explique os caminhos que ela tem. A decisão é dela." if variacao() != "discussao" else "Ouça também o companheiro.",
				ponto(0.0))
		"vitima:seguranca":
			marcar("tecnica", 14, "Avaliou o risco: filhos, arma e histórico")
			falar(quem, "As crianças estão na minha mãe. Arma, não. Já aconteceu antes e eu nunca contei para ninguém."
				if variacao() == "agressao" else "Moro sozinha. Arma eu nunca vi. Ele já quebrou a janela uma vez.")
		"vitima:papel":
			marcar("tecnica", 12, "Confirmou a medida protetiva")
			Copom.transmitir("COPOM", "Confere. Medida protetiva em vigor, distância mínima de duzentos metros.")
			falar(quem, "Está aqui no celular também. Duzentos metros.")
		"vitima:mensagens":
			marcar("tecnica", 8, "Preservou as mensagens como prova")
			falar(quem, "São vinte e duas só hoje. Pode fotografar.")
			arrecadar("registro das mensagens")
		"vitima:socorro":
			socorrer(quem)
		"vitima:direitos":
			marcar("comunicacao", 14, "Explicou direitos e rede de apoio, respeitando a escolha dela")
			falar(quem, {"agressao": "Eu quero ir. Tenho medo, mas quero. Vocês ficam comigo até lá?",
				"medida": "Vou registrar de novo. Se cada vez ficar no papel, uma hora ele para.",
				"discussao": "Obrigada. Vou guardar o número. Tenho uma amiga que precisa mais do que eu."}[variacao()])
		"vitima:plano":
			marcar("tecnica", 12, "Combinou um plano de segurança")
			falar(quem, "Vou dormir na minha irmã. Se ele aparecer, ligo na hora.")
		"vitima:embora":
			concluir(12, "A equipe foi embora sem ouvir a moradora longe do marido." if variacao() == "agressao"
				else "A equipe foi embora com o ex-companheiro ainda no portão.", "orientado", _extra())
		"vitima:fim":
			_encerrar()
		"vizinha:ouvir":
			marcar("tecnica", 8, "Ouviu a testemunha")
			falar(quem, "Ouvi ela pedir socorro. Foram dois gritos. Ou três. Semana passada também, mas eu fiquei com medo de ligar.")
		"vizinha:sigilo":
			marcar("comunicacao", 6, "Protegeu a identidade da testemunha")
			falar(quem, "Então pode pôr que eu ouvi. Eu confirmo na delegacia.")
		"autor:ouvir":
			marcar("comunicacao", 5, "Ouviu a versão dele em separado")
			falar(quem, {"agressao": "Eu perdi a cabeça. Foi um empurrão. Ela já me desculpou.",
				"medida": "Medida? Que medida? Tá, eu sei da medida. Mas a casa também é minha.",
				"discussao": "Trabalhei onze anos lá. Não sei como falar isso para ela sem gritar."}[variacao()])
		"autor:conversem":
			marcar("tecnica", -20, "Tratou agressão como briga de casal")
			falar(quem, "Isso, chefe. A gente se entende. Né? (Ela não responde.)")
		"autor:folego":
			marcar("comunicacao", 10, "Ofereceu uma saída prática")
			falar(quem, "Uma volta cai bem. Amanhã passo no centro de trabalho.")
		"autor:abordar":
			await abordar(quem)
		"autor:prender":
			if await voz_de_prisao(quem):
				depois_de_deter(quem)
		"autor:mandar":
			marcar("tecnica", -18, "Deixou ir embora quem descumpriu a medida")
			falar(quem, "Tá, tá. Estou indo.")
			sair(quem)
			nota.solto = true
			objetivo("Ele foi embora. Fale com a moradora.", atores.vitima.pos)


func _separar() -> void:
	nota.separados = true
	marcar("tecnica", 16, "Separou os dois antes de qualquer pergunta")
	animar("autor", "parado")
	animar("vitima", "parado")
	andar_ate("autor", ponto(14.0))
	falar("autor", "Precisa disso? Tá bom, espero lá.")
	falar("vitima", "Obrigada. Com ele perto eu não consigo falar." if variacao() != "discussao" else "Tudo bem. Podemos falar aqui.")
	objetivo("Ouça a moradora com calma, longe dele.", ponto(0.0))


func depois_de_deter(quem: String) -> void:
	if quem != "autor":
		return
	if variacao() == "discussao":
		excesso("Prendeu sem ouvir ninguém")
		concluir(15, "Homem conduzido sem que houvesse agressão ou relato.", "conduzido", _extra())
	else:
		objetivo("Ele está contido. Fique com a moradora e explique os próximos passos.", atores.vitima.pos)


func ao_abordado(quem: String, r: Dictionary) -> void:
	if detido(quem):
		depois_de_deter(quem)
	elif quem == "autor" and variacao() != "discussao":
		marcar("tecnica", -6, "Abordou o autor e não o deteve")
	else:
		super(quem, r)


func ao_escapar(_quem: String) -> void:
	if variacao() == "discussao":
		objetivo("Ele foi embora assustado. Ouça a moradora.", atores.vitima.pos)
		return
	marcar("comunicacao", 4, "Irradiou as características do fugitivo")
	Copom.transmitir("Viatura", "COPOM, autor de violência doméstica em fuga, região de %s." % oc.endereco)
	objetivo("Ele fugiu. Ela precisa de proteção agora.", atores.vitima.pos)


func _encerrar() -> void:
	if variacao() == "discussao" and not existe("autor"):
		concluir(45, "Discussão sem agressão. O companheiro foi embora antes de a equipe terminar. Moradora ouvida e orientada.",
			"orientado", _extra())
	elif variacao() == "discussao":
		concluir(94 if feito("vitima", "direitos") else 84, "Discussão sem agressão. Os dois foram ouvidos em separado e orientados.",
			"orientado", _extra())
	elif detido("autor"):
		concluir(97 if feito("vitima", "seguranca") else 88, "Autor detido. A vítima foi acolhida e vai pedir a medida protetiva."
			if variacao() == "agressao" else "Autor detido por descumprir a medida protetiva. Vítima acolhida.", "conduzido", _extra())
	elif nota.has("solto"):
		concluir(42, "Vítima orientada, mas quem descumpriu a medida foi mandado embora.", "protegida", _extra())
	else:
		concluir(82 if feito("vitima", "plano") else 62, "O autor já não estava. Vítima acolhida, com registro e pedido de proteção.",
			"protegida", _extra())


func _extra() -> Dictionary:
	if variacao() == "discussao":
		return {"natureza": "desentendimento familiar", "alternativas": ["violência doméstica", "ameaça"], "chegada": "controlada",
			"exagero": "Homem agrediu a companheira e precisou ser contido pela equipe."}
	var ficou: bool = atraso < 2
	return {"natureza": "violência doméstica" if variacao() == "agressao" else "descumprimento de medida protetiva",
		"alternativas": ["desentendimento familiar", "perturbação de sossego"], "chegada": "controlada" if ficou else "fugiu",
		"iscas": ["faca"], "exagero": "Autor atacou a equipe com uma faca ao receber voz de prisão."}
