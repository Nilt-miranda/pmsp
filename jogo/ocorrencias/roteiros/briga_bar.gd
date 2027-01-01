extends "base.gd"
## Briga de bar: dois amigos exaltados, uma garrafada, ou só as cadeiras derrubadas. Na quadra, dois jogadores depois de uma falta:
## o mesmo caminho dos amigos, com outra conversa.

const VARIACOES := {"amigos": 3.0, "garrafada": 3.0, "acabou": 1.5, "quadra": 2.0}
const LUGARES := {"quadra": ["quadra"]}
const NATUREZAS := {"quadra": "briga na quadra"}
const DESPACHOS := {
	"amigos": "Dois homens discutindo em frente ao bar, um empurrou o outro. Sem informação de arma.",
	"garrafada": "Briga em bar com uma pessoa ferida. Solicitante fala em garrafa quebrada.",
	"quadra": "Quadra da Vila. Dois jogadores se empurrando depois de uma falta. Sem informação de arma.",
	"acabou": "Briga generalizada no bar, pelo menos cinco pessoas, segundo o solicitante.",
}
const FALAS := {
	"amigos": {"viu": "O de xadrez empurrou primeiro. Ou foi o outro? São amigos. Toda sexta é isso, sábado estão abraçados.",
		"a": "Emprestei cinquenta para o gás. Vim cobrar e ele riu. Aí perdi a cabeça.",
		"b": "Eu paguei vinte já! E ele que me empurrou primeiro. Quer dizer... eu puxei a camisa dele.",
		"sim": "Vou embora. Amanhã a gente conversa sem cerveja.", "nao": "Saio daqui só depois que ele pedir desculpa.",
		"fim": "Os dois foram separados, ouvidos e foram embora cada um para um lado."},
	"quadra": {"viu": "Foi uma falta feia, aí veio o empurrão. Um empurrou, o outro devolveu. Ninguém bateu em ninguém.",
		"a": "Levei uma entrada no tornozelo e perdi a cabeça. Empurrei, sim. Não devia.",
		"b": "Cheguei atrasado na bola, foi sem querer. Aí veio o empurrão e eu devolvi.",
		"sim": "Tá certo. Peço desculpa. É só um jogo.", "nao": "Só se pedir desculpa primeiro.",
		"fim": "Os dois jogadores foram separados, ouvidos e pediram desculpa. O jogo continuou."}}


func montar() -> void:
	if variacao() == "quadra":
		_montar_quadra()
		return
	pessoa("atendente", "comerciante", ponto(-7.0), {"rotulo": "comerciante da rua" if d.get("origem", "") == "flagrante" else "atendente do bar", "bo": ["Testemunha"],
		"fala": "Ainda bem. Eu já estava com o telefone na mão."})
	match variacao():
		"amigos":
			pessoa("a", "civil", ponto(0.0), {"genero": "m", "rotulo": "camisa do time", "temperamento": "nervoso", "embriaguez": 0.6,
				"bo": ["Parte envolvida", "Autor"], "animar": "discutir", "fala": "Ele me deve cinquenta reais faz um mês!"})
			pessoa("b", "civil", ponto(1.6), {"genero": "m", "rotulo": "camisa xadrez", "embriaguez": 0.5,
				"temperamento": "folgado" if rng.randf() < 0.5 else "calmo",
				"bo": ["Parte envolvida", "Vítima"], "animar": "discutir", "fala": "Devo nada! Ele que rouba no jogo!"})
			nota.recusas = 0
			if atraso == 2:
				nota.lesao = true
		"garrafada":
			pessoa("vitima", "vitima", ponto(-3.0), {"genero": "m", "rotulo": "ferido no braço", "embriaguez": 0.3, "bo": ["Vítima"],
				"animar": "sentar_chao", "fala": "Ele me acertou com a garrafa. Cortou aqui, ó. Está ardendo."})
			if atraso < 2:
				pessoa("agressor", "suspeito", ponto(6.0 if atraso == 0 else 34.0), {"genero": "m", "temperamento": "agressivo",
					"embriaguez": 0.6, "cooperacao": 45.0, "bo": ["Autor"], "itens": ["chave de casa", "carteira"],
					"rotulo": "homem exaltado", "fala": "Ele que começou! Mexeu com a minha irmã!"})


func _montar_quadra() -> void:
	pessoa("atendente", "testemunha", no_lugar("portao", Vector3(1.5, 0, 0)), {"funcao": "plateia", "rotulo": "quem estava assistindo", "bo": ["Testemunha"],
		"fala": "Ainda bem que vieram. Estava ficando feio."})
	pessoa("a", "civil", no_lugar("centro", Vector3(-0.8, 0, 3.0)), {"funcao": "jogador", "genero": "m", "rotulo": "quem levou a falta",
		"temperamento": "nervoso", "bo": ["Parte envolvida", "Autor"], "animar": "discutir", "fala": "Isso não é falta, é agressão!"})
	pessoa("b", "civil", no_lugar("centro", Vector3(0.8, 0, 3.0)), {"funcao": "jogador", "genero": "m", "rotulo": "quem fez a falta",
		"temperamento": "calmo", "bo": ["Parte envolvida", "Vítima"], "animar": "discutir", "fala": "Foi na bola! Na bola!"})
	# Quem já estava jogando vem de onde estiver.
	if onde_esta("a").distance_to(onde_esta("b")) > 2.5:
		andar_ate("b", onde_esta("a") + Vector3(1.4, 0, 0))
	nota.recusas = 0
	if atraso == 2:
		nota.lesao = true


func comecar_flagrante() -> void:
	super()
	animar("a", "discutir")
	animar("b", "discutir")


func autor_vai_embora() -> void:
	nota.separados = true
	animar("a", "parado")
	andar_ate("b", ponto(12.0))


func ao_chegar() -> void:
	if nota.has("ninguem_veio"):
		objetivo("Os dois já se separaram. Ouça cada um.", ponto(0.0))
		return
	match variacao():
		"amigos", "quadra":
			objetivo("Separe os dois e ouça cada um.", onde_esta("a"))
		"garrafada":
			objetivo("Há um ferido. Cuide dele e descubra quem fez.", ponto(-3.0))
		"acabou":
			objetivo("Não há briga nenhuma. Fale com o atendente.", ponto(-7.0))


func minuto(desde: int) -> void:
	if variacao() in ["amigos", "quadra"] and desde > 12 and not nota.has("separados") and not nota.has("lesao"):
		nota.lesao = true
		marcar("tecnica", -15, "Demorou a separar os dois e um soco saiu")
		falar("b", "Ai! Você me deu um soco! Vocês viram isso?")
		objetivo("Saiu um soco. Separe os dois agora e veja o machucado.", onde_esta("a"))
	elif variacao() == "garrafada" and desde == 15 and existe("agressor") and atores.agressor.situacao == "normal" \
			and not nota.has("contido"):
		fugir("agressor")


func opcoes(quem: String) -> Array:
	match variacao():
		"amigos", "quadra":
			return _op_amigos(quem)
		"garrafada":
			return _op_garrafada(quem)
	return [op(quem, "que_houve", "Perguntar o que aconteceu"),
		op(quem, "quem", "Pedir características de quem brigou", feito(quem, "que_houve")),
		op(quem, "prejuizo", "Perguntar se quer registrar o prejuízo", feito(quem, "que_houve")),
		op(quem, "fim", "Orientar e encerrar", feito(quem, "que_houve"),
			"" if feito(quem, "quem") else "Faltam as características de quem brigou.")]


func _op_amigos(quem: String) -> Array:
	var sep: bool = nota.has("separados")
	if quem == "atendente":
		return [op(quem, "viu", "Perguntar quem começou")]
	var quadra := variacao() == "quadra"
	var ouvidos := feito("a", "ouvir") and feito("b", "ouvir")
	return [op(quem, "separar", "Ficar entre os dois e levar um para cada lado", not sep),
		risco(op(quem, "gritar", "Gritar para pararem", not sep), "pode esquentar ainda mais a briga."),
		op(quem, "ouvir", "Ouvir a versão %s" % ("dela" if atores[quem].ficha.genero == "f" else "dele"), sep),
		op(quem, "acordo", "Propor um pedido de desculpa e o fim da briga" if quadra else "Propor que vá para casa", sep and ouvidos and not nota.has("acordo_" + quem), "", true),
		op(quem, "socorro", "Olhar o machucado e chamar o SAMU", nota.has("lesao") and quem == "b" and not nota.has("samu")),
		op(quem, "termo", "Levar os dois ao distrito", sep and (nota.has("lesao") or nota.recusas > 1),
			"Para quando não há acordo ou alguém saiu machucado."),
		risco(op(quem, "fim", "Ver os dois se acertarem e encerrar" if quadra else "Ver os dois irem embora e encerrar", nota.has("acordo_a") and nota.has("acordo_b")),
			"há um machucado sem socorro.", nota.has("lesao") and not nota.has("samu"))]


func _op_garrafada(quem: String) -> Array:
	match quem:
		"vitima":
			return [op(quem, "socorro", "Estancar o corte e chamar o SAMU", not nota.has("samu")),
				op(quem, "ouvir", "Perguntar quem fez isso"),
				op(quem, "representar", "Explicar o direito de representar", feito(quem, "ouvir")),
				risco(op(quem, "fim", "Registrar o caso e encerrar", feito(quem, "ouvir") and (not existe("agressor") or detido("agressor"))),
					"o ferido ficou sem socorro.", not nota.has("samu"))]
		"atendente":
			return [op(quem, "viu", "Perguntar o que viu"),
				op(quem, "camera", "Perguntar pela câmera", feito(quem, "viu"))]
		"agressor":
			return [op(quem, "acalmar", "Falar baixo e pedir que largue a garrafa", atraso == 0),
				op(quem, "ouvir", "Ouvir a versão dele", feito(quem, "acalmar") or atraso > 0),
				op(quem, "abordar", "Fazer a abordagem completa", valido(atores[quem].no)),
				risco(op(quem, "prender", "Dar voz de prisão por lesão corporal", true, "", true),
					"ele está exaltado e pode reagir. Falar baixo antes ajuda.", atraso == 0 and not nota.has("contido") and not feito(quem, "acalmar"))]
	return []


func motivo_abordagem(quem: String) -> Dictionary:
	if quem == "agressor":
		return {"motivo": "Apontado como autor da garrafada", "fundada": true, "autor": feito("vitima", "ouvir"), "infracao": "detido"}
	return super(quem)


func escolheu(quem: String, o: String) -> void:
	match variacao():
		"amigos", "quadra":
			_amigos(quem, o)
		"garrafada":
			await _garrafada(quem, o)
		_:
			_acabou(o)


func _amigos(quem: String, o: String) -> void:
	var f: Dictionary = FALAS[variacao()]
	match o:
		"viu":
			falar(quem, f.viu)
			marcar("tecnica", 6, "Procurou testemunha isenta")
		"separar", "gritar":
			if o == "gritar" and not convence(quem, 55.0):
				marcar("comunicacao", -8, "Gritou e esquentou os ânimos")
				falar(quem, "Vai gritar com outro!")
				return
			nota.separados = true
			marcar("tecnica", 14 if o == "separar" else 6, "Separou as partes antes de ouvir")
			animar("a", "parado")
			animar("b", "parado")
			andar_ate("b", no_lugar("gol_b", Vector3(-4, 0, 0)) if variacao() == "quadra" else ponto(8.0))
			falar(quem, "Tá, tá bom. Parei.")
			objetivo("Ouça um de cada vez e proponha uma saída.", onde_esta("a"))
		"ouvir":
			falar(quem, f[quem])
			if feito("a", "ouvir") and feito("b", "ouvir"):
				marcar("comunicacao", 14, "Ouviu os dois lados")
		"acordo":
			if convence(quem, 78.0 - (12.0 if nota.has("lesao") else 0.0)):
				nota["acordo_" + quem] = true
				falar(quem, f.sim)
			else:
				nota.recusas += 1
				falar(quem, f.nao)
		"socorro":
			socorrer(quem)
		"termo":
			var justo: bool = nota.has("lesao") or nota.recusas > 1
			deter("a")
			deter("b")
			concluir(82 if justo else 60, "Sem acordo, os dois foram apresentados no distrito.", "conduzido", _extra_amigos())
		"fim":
			if nota.has("lesao") and not nota.has("samu"):
				marcar("tecnica", -12, "Deixou um ferido sem oferecer socorro")
			concluir(80 if nota.has("lesao") else 95, f.fim, "acordo",
				_extra_amigos())


func _extra_amigos() -> Dictionary:
	return {"natureza": "lesão corporal" if nota.has("lesao") else "vias de fato",
		"alternativas": ["vias de fato" if nota.has("lesao") else "lesão corporal", "ameaça"], "iscas": ["faca"],
		"exagero": "Briga generalizada com uso de garrafas, contida pela equipe com força física."}


func _garrafada(quem: String, o: String) -> void:
	match quem + ":" + o:
		"vitima:socorro":
			socorrer(quem)
		"vitima:ouvir":
			falar(quem, "Foi o cunhado do Beto, de camiseta azul. Saiu andando para lá." if atraso > 0
				else "Foi aquele ali, de camiseta azul! Eu só pedi licença!")
			marcar("comunicacao", 8, "Ouviu a vítima")
		"vitima:representar":
			falar(quem, "Quero, sim. Isso não se faz com ninguém.")
			marcar("tecnica", 8, "Explicou à vítima o direito de representar")
		"vitima:fim":
			if detido("agressor"):
				_preso()
			else:
				concluir(72 if nota.has("samu") else 45, "Vítima ouvida. O autor saiu antes e fica qualificado para investigação.",
					"socorro" if nota.has("samu") else "orientado", _extra_garrafada())
		"atendente:viu":
			falar(quem, "Era camiseta verde, acho. Ou azul. Foi rápido. Sei que ele pegou a garrafa depois que levou um empurrão.")
			marcar("tecnica", 6, "Procurou testemunha isenta")
		"atendente:camera":
			falar(quem, "Tem uma no caixa. Camiseta azul, olha aqui. Eu guardo a gravação para o delegado.")
			marcar("tecnica", 8, "Garantiu a gravação da câmera")
		"agressor:acalmar":
			if convence(quem, 78.0):
				nota.contido = true
				marcar("comunicacao", 14, "Fez o homem largar a garrafa na conversa")
				falar(quem, "Larguei. Larguei! Só não me trata que nem bandido.")
			else:
				marcar("comunicacao", 3, "Tentou acalmar antes de agir")
				falar(quem, "Não chega perto, não!")
		"agressor:ouvir":
			falar(quem, "Ele passou a mão na minha irmã. Peguei o que estava na mesa. Não era para cortar.")
			marcar("comunicacao", 6, "Ouviu também o autor")
		"agressor:abordar":
			await abordar(quem)
		"agressor:prender":
			if await voz_de_prisao(quem):
				depois_de_deter(quem)


func depois_de_deter(quem: String) -> void:
	if quem != "agressor":
		return
	arrecadar("gargalo de garrafa")
	if nota.has("samu"):
		_preso()
	else:
		objetivo("O autor está contido. Agora cuide do ferido.", ponto(-3.0))


func ao_abordado(quem: String, r: Dictionary) -> void:
	if detido(quem):
		depois_de_deter(quem)
	else:
		super(quem, r)


func ao_escapar(_quem: String) -> void:
	objetivo("O autor fugiu. Cuide da vítima e registre.", ponto(-3.0))


func _preso() -> void:
	if nota.has("samu"):
		concluir(95, "Autor da garrafada detido e vítima socorrida.", "conduzido", _extra_garrafada())
	else:
		concluir(65, "Autor da garrafada detido, mas a vítima ficou sem socorro.", "conduzido", _extra_garrafada())


func _extra_garrafada() -> Dictionary:
	return {"natureza": "lesão corporal", "alternativas": ["vias de fato", "tentativa de homicídio"],
		"chegada": "controlada" if atraso == 0 else "fugiu", "iscas": ["faca"],
		"exagero": "Autor tentou matar a vítima e ameaçou a equipe com uma faca."}


func _acabou(o: String) -> void:
	match o:
		"que_houve":
			falar("atendente", "Cinco pessoas? Eram dois, e já foram. Derrubaram a mesa, xingaram e saíram pedindo desculpa.")
			marcar("comunicacao", 10, "Ouviu quem ficou no local")
		"quem":
			falar("atendente", "Um baixinho de boné e um alto. Fregueses. Não quero arrumar encrenca com eles, não.")
			marcar("tecnica", 10, "Colheu características")
		"prejuizo":
			falar("atendente", "Uma cadeira de plástico. Deixa para lá. Mas obrigado por perguntar.")
			marcar("tecnica", 6, "Ofereceu o registro do dano")
		"fim":
			concluir(90 if feito("atendente", "quem") else 78, "A briga tinha acabado. Atendente ouvido e orientado.", "nada",
				{"natureza": "vias de fato", "alternativas": ["lesão corporal", "dano"], "chegada": "nada",
				"exagero": "Briga com cinco pessoas dispersada pela equipe."})
