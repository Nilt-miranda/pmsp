extends "base.gd"
## Roubo a pedestre: flagrante, autor recém-saído com um parecido na área, ou briga por dívida contada como roubo.

const VARIACOES := {"flagrante": 3.0, "saiu": 3.0, "divida": 1.5}
const DESPACHOS := {
	"flagrante": "Roubo em andamento a pedestre. Um indivíduo, possivelmente com faca.",
	"saiu": "Roubo a pedestre, levaram o celular. Autor saiu a pé.",
	"divida": "Solicitante diz que um homem tomou o celular dela à força.",
}

## Quem chega atrasado ao flagrante encontra a cena de quem já saiu.
var _modo := ""


func montar() -> void:
	_modo = "saiu" if variacao() == "flagrante" and atraso > 0 else variacao()
	match _modo:
		"flagrante":
			pessoa("vitima", "vitima", ponto(0.0), {"rotulo": "vítima", "temperamento": "assustado", "bo": ["Vítima"],
				"animar": "maos_ao_alto", "fala": "Ele está com uma faca!"})
			pessoa("autor", "suspeito", ponto(1.6), {"genero": "m", "rotulo": "homem com faca", "armado": "faca", "cooperacao": 40.0,
				"temperamento": sortear(["nervoso", "agressivo"]), "itens": ["celular da vítima"], "bo": ["Autor"],
				"fala": "Sai daqui! Sai, sai!"})
		"saiu":
			pessoa("vitima", "vitima", ponto(0.0), {"rotulo": "vítima", "temperamento": "assustado", "bo": ["Vítima"], "animar": "chorar",
				"fala": "Levaram meu celular. Minha mão não para de tremer."})
			pessoa("jornaleiro", "testemunha", ponto(-6.0), {"rotulo": "jornaleiro", "genero": "m", "bo": ["Testemunha"],
				"fala": "Eu vi tudo daqui da banca."})
			if atraso < 2:
				pessoa("autor", "suspeito", ponto(52.0), {"genero": "m", "rotulo": "homem de boné", "temperamento": "nervoso", "procurado_na_rua": true,
					"armado": "faca", "cooperacao": 45.0, "itens": ["celular da vítima"], "bo": ["Autor"],
					"fala": "Eu? Estou esperando minha mulher."})
			pessoa("parecido", "civil", ponto(-50.0), {"genero": "m", "rotulo": "homem de boné", "procurado_na_rua": true, "itens": ["celular próprio", "documento"],
				"fala": "Opa. Aconteceu alguma coisa na rua?"})
		"divida":
			pessoa("vitima", "vitima", ponto(0.0), {"genero": "f", "rotulo": "solicitante", "temperamento": "nervoso",
				"bo": ["Parte envolvida"], "fala": "Foi ele! Ele tomou o celular da minha mão!"})
			pessoa("autor", "civil", ponto(4.0), {"genero": "m", "rotulo": "homem apontado", "temperamento": "nervoso",
				"bo": ["Parte envolvida"], "itens": ["celular dela"],
				"fala": "Roubo nada! Esse aparelho fui eu que paguei e ela nunca me pagou."})


func antes_do_flagrante() -> void:
	super()
	if existe("autor"):
		atores.autor.no.global_position = ponto(9.0)
		animar("vitima", "celular")


func comecar_flagrante() -> void:
	super()
	andar_ate("autor", ponto(1.6), true)
	await dono.get_tree().create_timer(1.6, false).timeout
	if not acabou and existe("vitima") and existe("autor") and atores.autor.situacao == "normal":
		animar("vitima", "maos_ao_alto")


func autor_vai_embora() -> void:
	correr_daqui("autor", ponto(0.0))
	animar("vitima", "chorar")


func ao_chegar() -> void:
	if nota.has("ninguem_veio"):
		objetivo("O autor correu. Segure se ainda estiver à vista ou cuide da vítima.", ponto(0.0))
		return
	match _modo:
		"flagrante":
			objetivo("Roubo na sua frente. Mantenha distância e verbalize.", ponto(1.6))
		"saiu":
			objetivo("Acolha a vítima e pegue as características.", ponto(0.0))
		"divida":
			objetivo("Ouça os dois antes de tratar como roubo.", ponto(0.0))


func minuto(desde: int) -> void:
	if _modo == "flagrante" and desde == 6 and existe("autor") and atores.autor.situacao == "normal" and not nota.has("verbalizou"):
		falar("autor", "Sujou!")
		fugir("autor")


func opcoes(quem: String) -> Array:
	match _modo + ":" + quem:
		"flagrante:autor":
			var largou: bool = nota.has("largou")
			return [op(quem, "verbalizar", "Recuar e verbalizar: \"Polícia! Larga a faca!\"", not largou,
					"Mantém distância e dá chance de rendição."),
				op(quem, "saida", "Mostrar que há saída: \"Ninguém se machucou ainda\"", nota.has("verbalizou") and not largou, "Pode repetir até ele largar.", true),
				risco(op(quem, "correr", "Avançar sobre ele", not largou, "", true), "a vítima está no meio e ele tem uma faca."),
				op(quem, "abordar", "Fazer a abordagem completa", largou and valido(atores[quem].no)),
				op(quem, "prender", "Algemar e dar voz de prisão", largou, "", true)]
		"flagrante:vitima":
			var livre: bool = not existe("autor") or detido("autor")
			return [op(quem, "tirar", "\"Venha para trás de mim, devagar\"", nota.has("verbalizou") and not nota.has("largou") and not livre),
				op(quem, "ouvir", "Perguntar se está bem e o que levaram", livre or nota.has("largou")),
				op(quem, "fim", "Registrar e encerrar", feito(quem, "ouvir") and livre)]
		"saiu:vitima":
			return [op(quem, "acolher", "Perguntar se houve ferimento e dar um minuto"),
				op(quem, "descrever", "Pedir que descreva o autor, sem sugerir nada"),
				op(quem, "bloquear", "Ajudar a bloquear o aparelho", feito(quem, "descrever")),
				op(quem, "reconhecer", "Conferir se o celular achado é o da vítima", detido("autor")),
				op(quem, "fim", "Encerrar a busca e registrar", feito(quem, "descrever") and not detido("autor"),
					"Só depois de procurar nas calçadas por perto.")]
		"saiu:jornaleiro":
			return [op(quem, "ouvir", "Perguntar o que viu")]
		"saiu:autor":
			return [op(quem, "conversar", "Perguntar há quanto tempo está ali"),
				op(quem, "abordar", "Fazer a abordagem completa", valido(atores[quem].no)),
				op(quem, "celular", "Ligar para o número da vítima e ouvir", feito("vitima", "descrever"), "Confirma sem revistar. Se tocar, ele pode correr.")]
		"saiu:parecido":
			return [op(quem, "conversar", "Perguntar há quanto tempo está ali"),
				op(quem, "celular", "Ligar para o número da vítima e ouvir", feito("vitima", "descrever"), "Confirma sem revistar. Se tocar, ele pode correr."),
				risco(op(quem, "prender", "Dar voz de prisão por roubo", true, "", true), "boné parecido não prova nada. Pode ser a pessoa errada.")]
		"divida:vitima":
			return [op(quem, "ouvir", "Perguntar como foi, em separado"),
				op(quem, "conhece", "Perguntar se conhece o homem", feito(quem, "ouvir")),
				op(quem, "acordo", "Propor a devolução e a cobrança pela via certa", _dois_ouvidos() and not nota.has("acordo")),
				op(quem, "fim", "Encerrar com as partes orientadas", nota.has("acordo")),
				op(quem, "fugiu", "Registrar o que houve e encerrar", not existe("autor"))]
		"divida:autor":
			return [op(quem, "ouvir", "Ouvir a versão dele"),
				op(quem, "devolver", "Explicar que cobrar à força também é crime", _dois_ouvidos() and not nota.has("acordo")),
				op(quem, "conduzir", "Levar o caso ao distrito", nota.has("recusou") and not nota.has("acordo")),
				risco(op(quem, "prender", "Dar voz de prisão por roubo", not _dois_ouvidos(), "", true), "você ainda não ouviu os dois lados.")]
	return []


func _dois_ouvidos() -> bool:
	return feito("vitima", "ouvir") and feito("autor", "ouvir")


func motivo_abordagem(quem: String) -> Dictionary:
	if quem == "autor" and _modo != "divida":
		return {"motivo": "Roubo a pedestre", "fundada": _modo == "flagrante" or feito("vitima", "descrever"),
			"autor": _modo == "flagrante" or nota.has("tocou"), "infracao": "detido"}
	if quem == "parecido":
		return {"motivo": "Boné parecido com o descrito", "fundada": false, "autor": false, "infracao": ""}
	return super(quem)


func escolheu(quem: String, o: String) -> void:
	match _modo:
		"flagrante":
			await _flagrante(quem, o)
		"saiu":
			await _saiu(quem, o)
		"divida":
			await _divida(quem, o)


func _flagrante(quem: String, o: String) -> void:
	match quem + ":" + o:
		"autor:verbalizar":
			nota.verbalizou = true
			marcar("tecnica", 14, "Verbalizou com distância")
			_testar_rendicao(convence(quem, 66.0), 0.35)
		"autor:saida":
			marcar("comunicacao", 14, "Ofereceu uma saída ao autor")
			_testar_rendicao(convence(quem, 84.0), 0.25)
		"autor:correr":
			nota.verbalizou = true
			marcar("tecnica", -16, "Avançou com a vítima no meio")
			_testar_rendicao(rng.randf() < 0.3, 0.7)
		"autor:abordar":
			await abordar(quem)
		"autor:prender":
			if await voz_de_prisao(quem):
				depois_de_deter(quem)
		"vitima:tirar":
			marcar("tecnica", 10, "Tirou a vítima da linha de risco")
			andar_ate(quem, ponto(-10.0), true)
			falar(quem, "Tá. Tá bom. Estou indo.")
		"vitima:ouvir":
			falar(quem, "Foi só o susto. Ele pegou o celular e queria a senha.")
			marcar("comunicacao", 10, "Acolheu a vítima")
			if detido("autor"):
				_preso()
		"vitima:fim":
			if detido("autor"):
				_preso()
			else:
				concluir(58, "O autor fugiu. Vítima ouvida, características irradiadas.", "orientado", _extra())


func _testar_rendicao(rendeu: bool, risco: float) -> void:
	if not existe("autor"):
		return
	if rendeu:
		nota.largou = true
		falar("autor", "Larguei! Larguei a faca! Não atira!")
		if valido(atores.autor.no):
			atores.autor.no.render()
		objetivo("Ele se rendeu. Algeme e depois cuide da vítima.", ponto(1.6))
	elif rng.randf() < risco:
		if atores.autor.ficha.temperamento == "agressivo" and valido(atores.autor.no):
			falar("autor", "Vem, então!")
			reagir("autor")
		else:
			falar("autor", "Não vão me pegar, não!")
			fugir("autor")
	else:
		falar("autor", "Fica longe! Não sei o que eu faço, hein!")


func _saiu(quem: String, o: String) -> void:
	match quem + ":" + o:
		"vitima:acolher":
			falar(quem, "Não me machucou. Só mostrou a faca. Que bom que vocês vieram.")
			marcar("comunicacao", 12, "Acolheu a vítima antes de perguntar")
		"vitima:descrever":
			falar(quem, "Boné escuro, magro, uma tatuagem de âncora na mão. Foi andando pela calçada, nem correu.")
			marcar("tecnica", 10, "Pediu a descrição sem induzir")
			pista = "Procure um homem de boné por perto. A tatuagem na mão confirma."
			objetivo(pista, ponto(0.0))
		"vitima:bloquear":
			falar(quem, "Bloqueado. Nem tinha pensado nisso, tem o banco aí dentro.")
			marcar("comunicacao", 8, "Ajudou a vítima a bloquear o aparelho")
		"vitima:reconhecer":
			falar(quem, "É o meu, com a capinha rachada. A senha abre, olha.")
			marcar("tecnica", 10, "Confirmou o dono do celular")
			_preso()
		"vitima:fim":
			concluir(68 if feito("jornaleiro", "ouvir") else 58, "Autor não localizado. Vítima acolhida e dados irradiados.",
				"orientado", _extra())
		"jornaleiro:ouvir":
			falar(quem, "Boné vermelho, forte, saiu correndo. Correndo ou andando? A mão eu vi: tinha um desenho.")
			marcar("tecnica", 6, "Cruzou o relato da testemunha")
		"autor:conversar", "parecido:conversar":
			marcar("comunicacao", 5, "Abriu a conversa com educação")
			falar(quem, "Faz uma hora. Quer dizer, cheguei agora. (Ele esconde a mão no bolso.)" if quem == "autor"
				else "Uns vinte minutos, esperando o ônibus. Pode ver minha mão, sim. Tatuagem? Não tenho nenhuma.")
		"autor:abordar":
			await abordar(quem)
		"autor:celular":
			nota.tocou = true
			falar(quem, "(O bolso dele toca.) ...Achei no chão.")
			marcar("tecnica", 12, "Confirmou o celular com uma ligação")
			if rng.randf() < 0.45:
				fugir(quem)
			elif await voz_de_prisao(quem):
				depois_de_deter(quem)
		"parecido:celular":
			falar(quem, "(Nenhum toque.) Viu? Tomara que achem o sujeito.")
			sair(quem)
		"parecido:prender":
			falar(quem, "Por causa de um boné? Tem dez pessoas de boné nessa rua.")
			excesso("Deu voz de prisão só pelo boné")
			var i := await perguntar(titulo(quem), atores[quem].fala, [
				{"id": "voltar_atras", "texto": "Voltar atrás, pedir desculpa e liberar"},
				{"id": "manter", "texto": "Manter a prisão e algemar", "dica": "Risco: não há prova. A nota despenca."}])
			if i == 1:
				deter(quem)
				depois_de_deter(quem)
			elif existe(quem):
				marcar("comunicacao", 5, "Reconheceu o erro e pediu desculpa")
				sair(quem)


func _divida(quem: String, o: String) -> void:
	match quem + ":" + o:
		"vitima:ouvir":
			falar(quem, "Eu estava parada e ele veio e puxou da minha mão. Um estranho!")
			marcar("comunicacao", 7, "Ouviu a solicitante")
		"vitima:conhece":
			falar(quem, "...Conheço. É meu ex-cunhado. Falei que era estranho porque achei que assim vocês vinham mais rápido.")
			marcar("tecnica", 12, "Descobriu que os dois se conheciam")
		"autor:ouvir":
			falar(quem, "Paguei esse celular em doze vezes para ela me acertar depois. Seis meses e nada. Perdi a paciência.")
			marcar("comunicacao", 7, "Ouviu o homem apontado")
		"autor:devolver", "vitima:acordo":
			marcar("comunicacao", 8, "Explicou o caminho certo da cobrança")
			if convence(quem, 78.0):
				nota.acordo = true
				falar("autor", "Tá certo. Devolvo. Vou no juizado, então. Está aqui o aparelho.")
				falar("vitima", "E eu pago cinquenta por mês. Pode anotar.")
				objetivo("Os dois toparam. Encerre com a solicitante.", ponto(0.0))
			else:
				nota.recusou = true
				falar(quem, "Não. Só resolvo isso na frente do delegado.")
		"autor:conduzir":
			deter("autor")
			concluir(76, "Sem acordo, o caso foi apresentado no distrito.", "conduzido", _extra_divida())
		"autor:prender":
			marcar("tecnica", -12, "Tratou como roubo sem ouvir os dois lados")
			if await voz_de_prisao(quem):
				depois_de_deter(quem)
		"vitima:fim":
			concluir(95, "Não houve roubo. Celular devolvido e cobrança encaminhada ao juizado.", "acordo", _extra_divida())
		"vitima:fugiu":
			concluir(35, "O homem saiu antes de o caso ser esclarecido. Solicitante orientada.", "orientado", _extra_divida())


func _extra_divida() -> Dictionary:
	return {"natureza": "exercício arbitrário das próprias razões", "alternativas": ["roubo", "furto"], "chegada": "controlada",
		"iscas": ["faca"], "exagero": "Homem desconhecido roubou a vítima com ameaça de faca."}


func _extra() -> Dictionary:
	return {"natureza": "roubo", "alternativas": ["furto", "ameaça"], "iscas": ["revólver", "corrente de ouro"],
		"chegada": "andamento" if _modo == "flagrante" else "fugiu",
		"exagero": "Autor avançou contra a equipe com revólver e precisou ser contido à força."}


func depois_de_deter(quem: String) -> void:
	if quem == "parecido":
		d.excessos = int(d.excessos) + 1
		concluir(5, "Pessoa sem relação com o roubo foi conduzida ao distrito.", "conduzido", _extra())
	elif _modo == "divida":
		concluir(35, "Desentendimento por dívida levado ao distrito como roubo.", "conduzido", _extra_divida())
	elif quem == "autor":
		arrecadar("celular da vítima")
		arrecadar("faca")
		objetivo("Autor contido. Volte à vítima." if _modo == "flagrante" else "Volte à vítima e confirme o celular.", ponto(0.0))


func ao_abordado(quem: String, r: Dictionary) -> void:
	if detido(quem):
		depois_de_deter(quem)
	elif quem == "parecido":
		sair(quem)
	elif quem == "autor" and _modo == "saiu" and r.decisao == "liberado":
		marcar("tecnica", -16, "Liberou o autor do roubo")
		sair(quem)
		objetivo("Volte à vítima e registre.", ponto(0.0))
	else:
		super(quem, r)


func ao_escapar(_quem: String) -> void:
	marcar("comunicacao", 4, "Irradiou as características do fugitivo")
	Copom.transmitir("Viatura", "COPOM, autor de roubo em fuga a pé, homem, região de %s." % oc.endereco)
	objetivo("O autor escapou. Volte à vítima.", ponto(0.0))


func _preso() -> void:
	concluir(96, "Autor do roubo detido e celular devolvido à vítima.", "conduzido", _extra())
