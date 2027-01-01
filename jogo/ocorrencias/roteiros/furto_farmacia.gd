extends "base.gd"
## Três produtos na sacola e um só na nota: o alarme da porta da farmácia apitou. Variação de furto_comercio.gd.


func montar() -> void:
	pessoa("balconista", "comerciante", no_lugar("porta"), {"funcao": "balconista", "rotulo": "balconista", "bo": ["Vítima", "Solicitante"],
		"fala": "Boa. O alarme da porta apitou e eu chamei vocês."})
	if atraso == 2:
		coisa("sacola", "Ver a sacola deixada no chão", ponto(2.6))
		return
	pessoa("autor", "suspeito", ponto(2.4), {"rotulo": "cliente com a sacola", "idade": rng.randi_range(20, 50), "temperamento": "assustado",
		"bo": ["Autor"], "itens": ["dois protetores solares furtados", "documento"], "fala": "Eu estou aqui, não corri. Posso explicar."})


func ao_chegar() -> void:
	if existe("autor"):
		objetivo("Ouça o balcão da farmácia e depois a pessoa com a sacola.", ponto(0.0))
	else:
		objetivo("Quem levou já correu. Ouça o balcão da farmácia.", ponto(0.0))


func opcoes(quem: String) -> Array:
	var ouviu := feito("balconista", "ouvir")
	match quem:
		"balconista":
			return [op(quem, "ouvir", "Perguntar o que aconteceu"),
				op(quem, "caixa", "Pedir para conferir a venda no caixa", ouviu),
				op(quem, "acordo", "Perguntar se aceita os produtos de volta", ouviu and feito("autor", "sacola") and existe("autor")),
				op(quem, "liberar", "Devolver os produtos e liberar com registro", nota.has("sem_queixa") and existe("autor")),
				op(quem, "fim", "Registrar e encerrar", ouviu and not existe("autor"))]
		"autor":
			return [op(quem, "ouvir", "Ouvir com calma"),
				op(quem, "sacola", "Pedir que mostre a sacola e a nota", feito(quem, "ouvir")),
				op(quem, "abordar", "Fazer a abordagem completa", valido(atores[quem].no)),
				risco(op(quem, "prender", "Dar voz de prisão por furto", ouviu, "Leva ao distrito. Se a farmácia aceitar os produtos de volta, há outra saída.", true),
					"você ainda não comparou a sacola com a nota.", not feito(quem, "sacola") and not feito("balconista", "caixa"))]
		"sacola":
			return [op(quem, "ver", "Ver o que ficou na sacola")]
	return []


func motivo_abordagem(quem: String) -> Dictionary:
	if quem == "autor":
		return {"motivo": "Alarme da farmácia tocou", "fundada": true, "autor": feito(quem, "sacola") or feito("balconista", "caixa"),
			"infracao": "detido"}
	return super(quem)


func escolheu(quem: String, o: String) -> void:
	match quem + ":" + o:
		"balconista:ouvir":
			falar(quem, "São três protetores solares na sacola, e só um passou no caixa. Faltam dois, noventa e oito reais." if existe("autor")
				else "Pegou três protetores solares e pagou um. Quando o alarme tocou, largou a sacola e correu.")
			marcar("comunicacao", 10, "Ouviu quem chamou")
		"balconista:caixa":
			falar(quem, "Está aqui na tela: um protetor, quarenta e nove reais. Só um.")
			marcar("tecnica", 12, "Conferiu a venda antes de decidir")
		"balconista:acordo":
			if convence(quem, 84.0):
				nota.sem_queixa = true
				falar(quem, "Aceito. A embalagem está fechada. Só quero que fique registrado.")
				marcar("comunicacao", 10, "Construiu uma saída com a farmácia")
			else:
				falar(quem, "Não dá. O dono mandou levar adiante sempre que acontecer.")
		"balconista:liberar":
			concluir(92, "Dois produtos não pagos foram devolvidos. A farmácia não quis levar adiante e a pessoa foi orientada.", "restituido", _extra())
		"balconista:fim":
			concluir(74 if atraso == 2 else 35, "A pessoa correu antes da chegada e deixou os produtos. Farmácia orientada." if atraso == 2
				else "A pessoa fugiu durante a ocorrência. Fato registrado.", "orientado", _extra())
		"autor:ouvir":
			falar(quem, "Eu paguei um. Os outros dois eu pus na sacola sem passar. Achei que ninguém ia ver.")
			marcar("comunicacao", 10, "Ouviu também quem foi acusado")
		"autor:sacola":
			falar(quem, "São três, e a nota é de um. Está aqui, pode ver.")
			marcar("tecnica", 12, "Comparou a sacola com a nota")
		"autor:abordar":
			await abordar(quem)
		"autor:prender":
			if await voz_de_prisao(quem):
				depois_de_deter(quem)
		"sacola:ver":
			atores.sacola.fala = "Três protetores solares e uma nota de um só."
			marcar("tecnica", 10, "Conferiu o que ficou na sacola")
			aviso(atores.sacola.fala)


func depois_de_deter(quem: String) -> void:
	if quem != "autor":
		return
	arrecadar(atores.autor.ficha.itens[0])
	concluir(84, "Autor do furto na farmácia detido e produtos recuperados.", "conduzido", _extra())


func ao_abordado(quem: String, r: Dictionary) -> void:
	if detido(quem):
		depois_de_deter(quem)
	else:
		super(quem, r)


func ao_escapar(_quem: String) -> void:
	objetivo("A pessoa fugiu. Volte ao balcão e registre.", ponto(0.0))


func _extra() -> Dictionary:
	return {"natureza": "furto", "alternativas": ["roubo", "receptação"], "chegada": "fugiu" if atraso == 2 else "controlada",
		"iscas": ["remédio controlado"], "exagero": "Autor arrombou o armário de remédios controlados e ameaçou o balcão."}
