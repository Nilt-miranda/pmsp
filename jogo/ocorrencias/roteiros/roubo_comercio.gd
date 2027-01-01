extends "base.gd"
## Roubo ao caixa do posto ou da farmácia, sem refém: o autor já saiu a pé, ou ainda está sozinho no caixa quando a viatura chega.

const VARIACOES := {"saiu": 3.0, "no_caixa": 2.5}
const LUGARES := {"saiu": ["posto", "farmacia"], "no_caixa": ["posto", "farmacia"]}
const DESPACHOS := {
	"saiu": "Roubo a comércio. Homem com faca levou o dinheiro do caixa e saiu a pé.",
	"no_caixa": "Roubo a comércio em andamento. Um homem com faca, sozinho no caixa. Funcionário conseguiu sair.",
}

## Quem chega atrasado encontra a cena de quem já saiu.
var _modo := ""


func montar() -> void:
	_modo = "saiu" if atraso > 0 else variacao()
	var posto: bool = d.lugar == "posto"
	var dentro := _modo == "no_caixa"
	pessoa("vitima", "vitima", no_lugar("bomba_1", Vector3(1.6, 0, 0)) if posto else ponto(-9.0 if dentro else 0.0), {
		"funcao": "frentista" if posto else "balconista", "rotulo": "frentista" if posto else "balconista", "bo": ["Vítima"],
		"temperamento": "assustado", "animar": "parado" if dentro else "chorar",
		"fala": "Consegui sair! Ele ainda está lá no caixa!" if dentro else "Ele levou o dinheiro do caixa. Estou tremendo até agora."})
	var autor := {"genero": "m", "armado": "faca", "itens": ["dinheiro roubado do caixa"], "bo": ["Autor"]}
	if dentro:
		autor.merge({"rotulo": "homem com faca", "cooperacao": 50.0, "temperamento": sortear(["nervoso", "agressivo"]), "fala": "Sai daqui! Não chega perto!"})
		pessoa("autor", "suspeito", no_lugar("caixa", Vector3(0, 0, 1.4)) if posto else ponto(0.0), autor)
		return
	pessoa("cliente", "testemunha", ponto(4.0), {"rotulo": "cliente", "bo": ["Testemunha"], "fala": "Eu vi tudo. Me escondi atrás do carro." if posto
		else "Eu vi tudo. Estava entrando na farmácia."})
	if atraso < 2:
		autor.merge({"rotulo": "homem com uma sacola", "cooperacao": 50.0, "temperamento": "nervoso", "procurado_na_rua": true,
			"fala": "Eu? Estou só descansando."})
		pessoa("autor", "suspeito", ponto(52.0), autor)


func ao_chegar() -> void:
	if _modo == "no_caixa":
		objetivo("O homem com a faca está sozinho no caixa. Fale primeiro com quem conseguiu sair.", onde_esta("vitima"))
	else:
		objetivo("Veja se a vítima está bem e pergunte como era o homem.", onde_esta("vitima"))


func minuto(desde: int) -> void:
	if _modo == "no_caixa" and desde == 14 and existe("autor") and atores.autor.situacao == "normal" and not nota.has("verbalizou"):
		falar("autor", "Sujou!")
		fugir("autor")


func opcoes(quem: String) -> Array:
	var preso := detido("autor")
	match _modo + ":" + quem:
		"no_caixa:vitima":
			return [op(quem, "situacao", "Perguntar quantos são e se há mais alguém lá", not preso and existe("autor")),
				op(quem, "afastar", "Pedir que espere atrás da viatura", feito(quem, "situacao") and not preso and existe("autor")),
				op(quem, "reconhecer", "Conferir o dinheiro com a vítima", preso),
				op(quem, "ouvir", "Perguntar se está bem e o que foi levado", not existe("autor") and not preso),
				op(quem, "fim", "Registrar e encerrar", feito(quem, "ouvir") and not preso)]
		"no_caixa:autor":
			var largou: bool = nota.has("largou")
			return [op(quem, "verbalizar", "Manter distância e mandar: \"Polícia! Larga a faca!\"", not nota.has("verbalizou"), "De longe ele tem tempo de pensar."),
				op(quem, "saida", "Mostrar que há saída: \"Ninguém se machucou ainda\"", nota.has("verbalizou") and not largou,
					"Pode repetir até ele largar.", true),
				risco(op(quem, "correr", "Avançar sobre ele", not largou, "", true), "ele tem uma faca na mão."),
				op(quem, "abordar", "Fazer a abordagem completa", largou and valido(atores[quem].no)),
				op(quem, "prender", "Algemar e dar voz de prisão", largou, "", true)]
		"saiu:vitima":
			return [op(quem, "acolher", "Perguntar se está bem"),
				op(quem, "descrever", "Perguntar como era o homem"),
				op(quem, "camera", "Ver a câmera do caixa", feito(quem, "descrever")),
				op(quem, "reconhecer", "Conferir o dinheiro com a vítima", preso),
				op(quem, "fim", "Encerrar a busca e registrar", feito(quem, "descrever") and not preso,
					"Só depois de procurar nas calçadas por perto." if existe("autor") else "")]
		"saiu:cliente":
			return [op(quem, "ouvir", "Perguntar o que viu")]
		"saiu:autor":
			var sabe := feito("vitima", "descrever")
			return [op(quem, "conversar", "Perguntar de onde vem"),
				risco(op(quem, "sacola", "Pedir que mostre a sacola", sabe), "ele pode se assustar e correr. Converse antes.", not feito(quem, "conversar")),
				op(quem, "abordar", "Fazer a abordagem completa", valido(atores[quem].no), "Ele pode estar com a faca."),
				risco(op(quem, "prender", "Dar voz de prisão por roubo", sabe, "", true), "você ainda não viu o que há na sacola.", not nota.has("dinheiro"))]
	return []


func motivo_abordagem(quem: String) -> Dictionary:
	if quem == "autor":
		var certo: bool = _modo == "no_caixa" or feito("vitima", "descrever")
		return {"motivo": "Roubo ao caixa", "fundada": certo, "autor": certo, "infracao": "detido"}
	return super(quem)


func escolheu(quem: String, o: String) -> void:
	match quem + ":" + o:
		"vitima:situacao":
			falar(quem, "É um só, com uma faca de cozinha. Não ficou mais ninguém lá.")
			marcar("tecnica", 12, "Perguntou o que havia antes de chegar perto")
			objetivo("É um homem só, com faca. Fique a distância e mande largar.", onde_esta("autor"))
		"vitima:afastar":
			falar(quem, "Tá. Eu espero aqui atrás.")
			marcar("tecnica", 8, "Tirou a vítima de perto")
			andar_ate(quem, ponto(-14.0))
		"vitima:acolher":
			falar(quem, "Ele não me machucou, só mostrou a faca. Que bom que vocês vieram.")
			marcar("comunicacao", 12, "Acolheu a vítima antes de perguntar")
		"vitima:descrever":
			falar(quem, "Um homem sozinho. Pôs o dinheiro numa sacola branca e foi andando pela calçada.")
			marcar("tecnica", 10, "Pediu a descrição do autor")
			pista = "Procure um homem com uma sacola nas calçadas perto daqui."
			if existe("autor"):
				objetivo(pista, ponto(0.0))
		"vitima:camera":
			nota.camera = true
			falar(quem, "Olha ele aqui, com a faca e a sacola branca. A gravação fica guardada para vocês.")
			marcar("tecnica", 10, "Garantiu a gravação da câmera")
		"vitima:ouvir":
			falar(quem, "Estou bem. Foi só o dinheiro do caixa, uns trezentos reais.")
			marcar("comunicacao", 10, "Acolheu a vítima")
		"vitima:reconhecer":
			falar(quem, "É esse mesmo, trezentos e dez reais. Ainda está com o elástico do caixa.")
			marcar("tecnica", 10, "Conferiu o dinheiro com a vítima")
			concluir(96, "Autor do roubo ao caixa detido e dinheiro devolvido.", "conduzido", _extra())
		"vitima:fim":
			concluir(74 if nota.has("camera") or feito("cliente", "ouvir") else 58, "Autor não localizado. Vítima ouvida e características irradiadas.",
				"orientado", _extra())
		"cliente:ouvir":
			falar(quem, "Era um homem só, com uma sacola branca. Saiu andando, para não chamar atenção.")
			marcar("tecnica", 8, "Ouviu a testemunha")
		"autor:verbalizar":
			nota.verbalizou = true
			marcar("tecnica", 14, "Mandou largar a faca mantendo distância")
			testar_rendicao(quem, convence(quem, 68.0), 0.35)
		"autor:saida":
			marcar("comunicacao", 14, "Ofereceu uma saída ao autor")
			testar_rendicao(quem, convence(quem, 84.0), 0.25)
		"autor:correr":
			nota.verbalizou = true
			marcar("tecnica", -16, "Avançou sobre um homem com faca")
			testar_rendicao(quem, rng.randf() < 0.3, 0.7)
		"autor:conversar":
			falar(quem, "Do serviço. Quer dizer, de casa. Por quê?")
			marcar("comunicacao", 6, "Abriu a conversa com educação")
		"autor:sacola":
			if convence(quem, 76.0 if feito(quem, "conversar") else 45.0):
				nota.dinheiro = true
				falar(quem, "Tá bom. É o dinheiro do caixa. A faca está aqui na cintura.")
				marcar("tecnica", 12, "Achou o dinheiro antes da prisão")
				objetivo("O dinheiro é do caixa. Dê voz de prisão.", onde_esta(quem))
			else:
				fugir(quem)
		"autor:abordar":
			await abordar(quem)
		"autor:prender":
			if await voz_de_prisao(quem):
				depois_de_deter(quem)


func depois_de_deter(quem: String) -> void:
	if quem != "autor":
		return
	arrecadar("dinheiro roubado do caixa")
	arrecadar("faca")
	objetivo("Autor detido. Volte à vítima e confira o dinheiro.", onde_esta("vitima"))


func ao_abordado(quem: String, r: Dictionary) -> void:
	if detido(quem):
		depois_de_deter(quem)
	elif quem == "autor" and r.decisao == "liberado":
		marcar("tecnica", -16, "Liberou o autor do roubo")
		sair(quem)
		objetivo("Volte à vítima e registre.", onde_esta("vitima"))
	else:
		super(quem, r)


func ao_escapar(_quem: String) -> void:
	marcar("comunicacao", 4, "Irradiou as características do fugitivo")
	Copom.transmitir("Viatura", "COPOM, autor de roubo a comércio em fuga a pé, um homem com uma sacola branca, região de %s." % oc.endereco)
	objetivo("O autor escapou. Volte à vítima.", onde_esta("vitima"))


func _extra() -> Dictionary:
	return {"natureza": "roubo", "alternativas": ["furto", "extorsão"], "chegada": "andamento" if _modo == "no_caixa" else "fugiu",
		"iscas": ["revólver", "celular"], "exagero": "Autor fez funcionários reféns com um revólver e trocou tiros com a equipe."}
