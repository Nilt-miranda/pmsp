extends "base.gd"
## Acidente de trânsito: batida leve com briga de versões, moto com ferido, motorista que bebeu.

const VARIACOES := {"batida": 3.0, "moto": 3.0, "bebida": 2.0}
const DESPACHOS := {
	"batida": "Colisão entre dois carros, sem informação de vítima. Condutores discutindo na via.",
	"moto": "Acidente entre carro e moto. Motociclista no chão, consciente.",
	"bebida": "Carro bateu em outro que estava parado. Condutor estaria com sinais de embriaguez.",
}


func montar() -> void:
	match variacao():
		"batida":
			_batido("sedan", 0.0, 30.0)
			_batido("hatch", 5.2, 25.0)
			pessoa("a", "civil", ponto(0.0), {"rotulo": "motorista do sedan", "temperamento": "nervoso", "bo": ["Parte envolvida"],
				"animar": "discutir", "fala": "O sinal estava aberto para mim! Aberto!"})
			pessoa("b", "civil", ponto(2.0), {"rotulo": "motorista do hatch", "bo": ["Parte envolvida"],
				"animar": "discutir", "fala": "Aberto nada. Eu já estava no meio do cruzamento."})
			nota.exaltados = atraso > 0
		"moto":
			_batido("hatch", 0.0, 20.0)
			var m := _batido("moto", 5.0, 40.0)
			if m and m.has_method("tombar"):
				m.tombar()
			pessoa("vitima", "vitima", ponto(4.0), {"genero": "m", "rotulo": "motociclista", "idade": 26, "temperamento": "assustado",
				"bo": ["Vítima"], "animar": "sentar_chao", "fala": "Minha perna... Preciso levantar, estou com entrega."})
			pessoa("a", "civil", ponto(-1.0), {"rotulo": "motorista do carro", "temperamento": "nervoso", "bo": ["Parte envolvida"],
				"fala": "Eu olhei o retrovisor, juro. Ele apareceu do nada."})
			if atraso == 2:
				nota.removido = true
		"bebida":
			_batido("suv", 0.0, 35.0)
			_batido("sedan", 5.4, 30.0)
			pessoa("b", "civil", ponto(6.0), {"rotulo": "dono do carro parado", "temperamento": "nervoso", "bo": ["Vítima", "Solicitante"],
				"fala": "Meu carro estava estacionado! Olha o cheiro de bebida desse homem."})
			if atraso < 2:
				pessoa("a", "suspeito", ponto(-1.0), {"genero": "m", "rotulo": "motorista do SUV", "temperamento": "folgado", "embriaguez": 0.8,
					"cooperacao": 50.0, "bo": ["Autor"], "itens": ["chave do carro", "documento"],
					"fala": "Foi só um encostãozinho. Eu pago, eu pago."})
	coisa("via", "Sinalizar a via", ponto(-9.0))


func _batido(tipo: String, onde: float, dano: float) -> Node3D:
	var v := carro(tipo, vaga(onde), Veiculos.nova_ficha(tipo))
	if v and v.has_method("definir_dano"):
		v.definir_dano(dano)
	return v


func ao_chegar() -> void:
	if nota.has("removido"):
		sair("vitima")
		objetivo("O motociclista já foi levado ao hospital por um morador. Sinalize e ouça o motorista.", ponto(0.0))
	else:
		objetivo("Sinalize a via, veja se há ferido e só depois ouça as versões.", ponto(-9.0))
	if nota.get("exaltados", false):
		falar("a", "Você vai pagar, sim! Eu fiquei aqui esperando essa polícia esse tempo todo!")


func minuto(desde: int) -> void:
	if desde == 14 and not feito("via", "sinalizar"):
		marcar("tecnica", -12, "Deixou a via sem sinalização")
		aviso("Um ônibus freou em cima. A via ainda está sem sinalização.", "ruim")


func opcoes(quem: String) -> Array:
	if quem == "via":
		return [op(quem, "sinalizar", "Pôr os cones e ligar o giroflex")]
	match variacao() + ":" + quem:
		"batida:a", "batida:b":
			var ouvidos := feito("a", "ouvir") and feito("b", "ouvir")
			return [op(quem, "separar", "Levar cada um para o seu carro", nota.get("exaltados", false)),
				op(quem, "ferido", "Perguntar se alguém se machucou", not feito("a", "ferido") and not feito("b", "ferido")),
				op(quem, "ouvir", "Ouvir a versão, sem dar razão a ninguém"),
				op(quem, "marcas", "Mostrar as marcas de freada e do vidro no chão", ouvidos and not feito("a", "marcas") and not feito("b", "marcas")),
				risco(op(quem, "culpar", "Dizer na hora quem está errado", ouvidos), "isso cabe à perícia e reacende a discussão."),
				_fim_na_via(op(quem, "fim", "Tirar os carros da via, trocar os dados e encerrar", ouvidos))]
		"moto:vitima":
			return [op(quem, "imovel", "Pedir que não se mexa e ficar ao lado"),
				op(quem, "socorro", "Chamar o SAMU", not nota.has("samu")),
				risco(op(quem, "capacete", "Tirar o capacete e ajudar a levantar", not feito(quem, "imovel")), "mexer no ferido pode piorar a lesão."),
				op(quem, "familia", "Avisar alguém por telefone", nota.has("samu")),
				op(quem, "ouvir", "Perguntar como foi", feito(quem, "imovel") or nota.has("samu"))]
		"moto:a":
			return [op(quem, "ouvir", "Ouvir a versão do motorista"),
				op(quem, "bafometro", "Oferecer o teste do bafômetro", feito(quem, "ouvir")),
				_fim_na_via(op(quem, "fim", "Preservar o local, registrar e encerrar", feito(quem, "ouvir")
					and (nota.has("samu") or not existe("vitima"))))]
		"bebida:b":
			return [op(quem, "ouvir", "Perguntar o que viu"),
				op(quem, "acalmar", "Pedir que espere na calçada", feito(quem, "ouvir")),
				_fim_na_via(op(quem, "fim", "Registrar e encerrar", feito(quem, "ouvir") and (not existe("a") or detido("a"))))]
		"bebida:a":
			return [op(quem, "chave", "Pedir a chave do carro"),
				op(quem, "ouvir", "Ouvir a versão dele"),
				op(quem, "bafometro", "Oferecer o teste do bafômetro", feito(quem, "chave") or feito(quem, "ouvir")),
				op(quem, "sinais", "Anotar os sinais: fala, olhos, equilíbrio", nota.has("recusou")),
				op(quem, "prender", "Dar voz de prisão por embriaguez ao volante", nota.has("positivo") or feito(quem, "sinais"), "", true),
				risco(op(quem, "acordo", "Deixar os dois acertarem o conserto", feito("b", "ouvir")), "ele bebeu e vai voltar a dirigir.")]
	return []


func _fim_na_via(o: Dictionary) -> Dictionary:
	return risco(o, "a via está sem sinalização.", not feito("via", "sinalizar"))


func motivo_abordagem(quem: String) -> Dictionary:
	if quem == "a" and variacao() == "bebida":
		return {"motivo": "Bateu o carro com sinais de embriaguez", "fundada": true, "autor": true, "infracao": "detido"}
	return super(quem)


func escolheu(quem: String, o: String) -> void:
	if quem == "via":
		marcar("tecnica", 14, "Sinalizou a via antes de tudo")
		aviso("Via sinalizada. O trânsito desvia.", "bom")
		return
	match variacao() + ":" + o:
		"batida:separar":
			nota.exaltados = false
			marcar("tecnica", 12, "Separou as partes antes de ouvir")
			animar("a", "parado")
			animar("b", "parado")
			andar_ate("b", ponto(8.0))
			falar(quem, "Tá. Vou esperar no carro.")
		"batida:ferido", "moto:ferido":
			marcar("tecnica", 12, "Perguntou por feridos")
			falar(quem, "Não, ninguém. O cinto segurou.")
		"batida:ouvir":
			falar(quem, "O sinal abriu e eu fui. Quer dizer, estava amarelo piscando para abrir. Eu acho." if quem == "a"
				else "Entrei no fim do amarelo. Mas entrei! E ele vinha correndo.")
			if feito("a", "ouvir") and feito("b", "ouvir"):
				marcar("comunicacao", 14, "Ouviu os dois lados")
				objetivo("Mostre os vestígios ou libere a via com os dados trocados.", ponto(0.0))
		"batida:marcas":
			marcar("tecnica", 10, "Usou os vestígios para baixar a discussão")
			falar(quem, "É... a freada começa bem antes. Tá bom, o seguro que resolva.")
		"batida:culpar":
			marcar("comunicacao", -10, "Deu veredito que cabe à perícia")
			nota.exaltados = true
			falar(quem, "Ah, é? O senhor é juiz agora? Quero o seu nome!")
		"batida:fim":
			var v := 92
			if not feito("via", "sinalizar"):
				v -= 14
			if nota.get("exaltados", false):
				v -= 14
			concluir(v, "Colisão sem vítima. Via liberada e dados trocados entre os motoristas.", "orientado", _extra())
		"moto:imovel":
			marcar("tecnica", 16, "Manteve o ferido imóvel")
			falar(quem, "Tá bom. Fico quieto. Fica aqui comigo, então.")
		"moto:socorro":
			socorrer(quem)
		"moto:capacete":
			marcar("tecnica", -18, "Mexeu num ferido sem necessidade")
			falar(quem, "Ai! Não, não dá! Não consigo pôr o pé no chão.")
		"moto:familia":
			marcar("comunicacao", 12, "Avisou a família do ferido")
			falar(quem, "Minha mãe está vindo. Obrigado. Ela ia ficar doida sem notícia.")
		"moto:ouvir":
			if quem == "vitima":
				falar(quem, "Eu vinha pelo corredor, devagar. Ele mudou de faixa. Sem seta. Ou com seta em cima da hora.")
				marcar("comunicacao", 8, "Ouviu a vítima")
			else:
				falar(quem, "Dei seta e fui. Ele vinha a uns oitenta. Bom, sessenta. Rápido, vinha rápido.")
				marcar("comunicacao", 8, "Ouviu o motorista")
		"moto:bafometro":
			marcar("tecnica", 10, "Fez o teste do bafômetro")
			falar(quem, "Zero, está vendo? Eu não bebo. Estou tremendo é de susto.")
		"moto:fim":
			var v := 90 if nota.has("samu") or nota.has("removido") else 60
			if not feito("via", "sinalizar"):
				v -= 14
			if feito("vitima", "capacete"):
				v -= 20
			concluir(v, "Acidente com vítima. Socorro acionado e versões registradas." if nota.has("samu")
				else "Acidente com vítima, levada ao hospital por um morador. Versão do motorista registrada.", "socorro", _extra())
		"bebida:ouvir":
			if quem == "b":
				falar(quem, "Estacionado há uma hora! Ele veio de lado e só parou no meu para-choque. Saiu do carro rindo.")
				marcar("comunicacao", 8, "Ouviu quem teve o prejuízo")
			else:
				falar(quem, "Duas latinhas. No almoço. Que horas são? Então, no almoço.")
				marcar("comunicacao", 6, "Ouviu também o motorista")
		"bebida:acalmar":
			marcar("comunicacao", 8, "Acalmou o dono do carro")
			falar(quem, "Tá bom. Só não deixa ele ir embora dirigindo.")
		"bebida:chave":
			marcar("tecnica", 14, "Tirou a chave de quem bebeu")
			falar(quem, "A chave? Toma, toma. Nem queria dirigir mesmo.")
		"bebida:bafometro":
			marcar("tecnica", 10, "Ofereceu o teste do bafômetro")
			if convence(quem, 62.0):
				nota.positivo = true
				falar(quem, "Zero vírgula sessenta e dois? Esse aparelho está quebrado.")
			else:
				nota.recusou = true
				falar(quem, "Não sopro. É meu direito. Meu cunhado é advogado.")
		"bebida:sinais":
			marcar("tecnica", 14, "Registrou os sinais de embriaguez, já que ele recusou o teste")
			falar(quem, "Eu ando em linha reta, quer ver? ...Essa calçada é torta.")
		"bebida:acordo":
			concluir(22, "Motorista com sinais de embriaguez foi liberado depois de um acerto.", "acordo", _extra())
		"bebida:prender":
			if await voz_de_prisao(quem):
				depois_de_deter(quem)
		"bebida:fim":
			if detido("a"):
				concluir(95 if feito("via", "sinalizar") else 84, "Motorista detido por embriaguez ao volante. Danos registrados.", "conduzido",
					_extra())
			else:
				concluir(60, "O motorista deixou o local. Placa e danos registrados.", "orientado", _extra())


func depois_de_deter(quem: String) -> void:
	if quem == "a" and variacao() == "bebida":
		if nota.has("positivo"):
			arrecadar("comprovante do bafômetro")
		objetivo("Motorista detido. Fale com o dono do carro atingido.", ponto(6.0))
	else:
		excesso("Conduziu %s sem crime algum" % nome(quem))
		concluir(10, "Condutor conduzido sem que houvesse crime.", "conduzido", _extra())


func ao_abordado(quem: String, r: Dictionary) -> void:
	if detido(quem):
		depois_de_deter(quem)
	elif quem == "a" and variacao() == "bebida" and r.decisao == "liberado":
		marcar("tecnica", -14, "Liberou motorista com sinais de embriaguez")
		sair(quem)
		objetivo("Fale com o dono do carro atingido.", ponto(6.0))
	else:
		super(quem, r)


func ao_escapar(_quem: String) -> void:
	objetivo("O motorista fugiu a pé e largou o carro. Fale com o dono do outro.", ponto(6.0))


func _extra() -> Dictionary:
	match variacao():
		"moto":
			return {"natureza": "acidente de trânsito com vítima", "alternativas": ["acidente de trânsito sem vítima", "omissão de socorro"],
				"chegada": "controlada", "exagero": "Motociclista em alta velocidade causou o acidente, conforme apurado pela equipe."}
		"bebida":
			return {"natureza": "embriaguez ao volante", "alternativas": ["acidente de trânsito sem vítima", "direção perigosa"],
				"chegada": "controlada" if atraso < 2 else "fugiu", "iscas": ["garrafa de cachaça"],
				"exagero": "Motorista tentou fugir em alta velocidade e resistiu à prisão."}
	return {"natureza": "acidente de trânsito sem vítima", "alternativas": ["acidente de trânsito com vítima", "direção perigosa"],
		"chegada": "controlada", "exagero": "O motorista do hatch avançou o sinal vermelho, conforme apurado pela equipe."}
