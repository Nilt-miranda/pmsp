extends "base.gd"
## No Estacionamento Lisboa: vidro quebrado e mochila levada, com o autor por perto ou já longe; ou o dono que esqueceu onde parou.

const VARIACOES := {"vidro": 3.0, "longe": 2.0, "esqueceu": 2.0}
const LUGARES := {"vidro": ["estacionamento"], "longe": ["estacionamento"], "esqueceu": ["estacionamento"]}
const NATUREZAS := {"esqueceu": "furto de veículo"}
const DESPACHOS := {
	"vidro": "Estacionamento Lisboa. Quebraram o vidro de um carro e levaram uma mochila. Foi agora há pouco.",
	"longe": "Estacionamento Lisboa. Dono encontrou o carro com o vidro quebrado. Não sabe a que horas foi.",
	"esqueceu": "Estacionamento Lisboa. Solicitante diz que o carro sumiu da vaga.",
}

var _modelo := ""
var _vaga := Transform3D.IDENTITY


func montar() -> void:
	var f: Dictionary = Veiculos.nova_ficha(sortear(["hatch", "sedan"]))
	f.situacao = "regular"
	_modelo = "%s %s" % [{"hatch": "hatch", "sedan": "sedã"}[f.modelo], f.cor]
	d.placa = f.placa
	var esqueceu := variacao() == "esqueceu"
	if not esqueceu:
		f.sinais = ["vidro_quebrado"]
	var vagas := vagas_livres()
	# Estacionamento cheio: o carro do caso está na rua em frente.
	_vaga = vaga(0.0) if vagas.is_empty() else vagas[-1 if esqueceu else 0]
	var v := carro(f.modelo, _vaga, f)
	coisa("carro", "Ver o carro", _vaga.origin, v)
	pessoa("guarda", "comerciante", no_lugar("guarita", Vector3(0, 0, 1.6)), {"funcao": "guarita", "rotulo": "atendente do estacionamento",
		"bo": ["Testemunha"], "fala": "Boa. Eu fico aqui na guarita o dia inteiro."})
	# De pé, atrás do carro (-Z é a frente); quem esqueceu a vaga está na entrada.
	var ao_lado := ponto(2.5) if esqueceu else _no_piso(_vaga * Vector3(1.9, 0, 2.6))
	pessoa("dono", "vitima", ao_lado, {"rotulo": "quem deixou o carro", "temperamento": "nervoso",
		"bo": ["Solicitante", "Parte envolvida"] if esqueceu else ["Vítima", "Solicitante"],
		"fala": "Meu carro sumiu! Eu deixei aqui e não está mais!" if esqueceu else "Olha o que fizeram com o meu carro. Levaram a minha mochila."})
	if esqueceu:
		atores.carro.alca.ativo = false
	else:
		_cacos(v)
		if variacao() == "vidro" and atraso < 2:
			pessoa("autor", "suspeito", ponto(40.0), {"genero": "m", "rotulo": "homem com uma mochila", "procurado_na_rua": true, "temperamento": "nervoso",
				"cooperacao": 55.0, "bo": ["Autor"], "itens": ["mochila furtada", "documento"], "animar": "sentar_chao",
				"fala": "Opa. Estou só descansando um pouco."})


func _no_piso(p: Vector3) -> Vector3:
	return Vector3(p.x, Mundo.altura_piso(p), p.z)


## Vidro moído no chão, do lado direito do carro. Some junto com ele.
func _cacos(v: Node3D) -> void:
	if v == null:
		return
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	var caco := PrismMesh.new()
	caco.size = Vector3(0.05, 0.05, 0.008)
	var vidro := StandardMaterial3D.new()
	vidro.albedo_color = Color(0.62, 0.78, 0.76)
	vidro.roughness = 0.1
	vidro.metallic_specular = 0.9
	caco.material = vidro
	m.mesh = caco
	m.instance_count = 70
	for i in m.instance_count:
		var longe := absf(rng.randfn(0.0, 0.28))
		var giro := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, PI / 2.0 + rng.randf_range(-0.25, 0.25))
		m.set_instance_transform(i, Transform3D(giro.scaled(Vector3.ONE * rng.randf_range(0.4, 1.2)), Vector3(1.0 + longe, 0.012, rng.randf_range(-0.55, 0.45))))
	var chao := MultiMeshInstance3D.new()
	chao.multimesh = m
	chao.visibility_range_end = 40.0
	v.add_child(chao)


func ao_chegar() -> void:
	if variacao() == "esqueceu":
		objetivo("Pergunte como é o carro e onde foi deixado.", onde_esta("dono"))
	else:
		objetivo("Veja o carro e fale com quem chamou.", onde_esta("dono"))


func opcoes(quem: String) -> Array:
	return _op_esqueceu(quem) if variacao() == "esqueceu" else _op_vidro(quem)


func _op_vidro(quem: String) -> Array:
	var ouviu := feito("dono", "ouvir")
	match quem:
		"carro":
			return [op(quem, "olhar", "Olhar o carro sem tocar"),
				op(quem, "pericia", "Deixar como está e pedir a perícia", feito(quem, "olhar")),
				risco(op(quem, "revirar", "Abrir a porta e mexer por dentro", feito(quem, "olhar") and not feito(quem, "pericia")),
					"apaga as digitais de quem quebrou o vidro.")]
		"dono":
			return [op(quem, "ouvir", "Perguntar o que foi levado"),
				op(quem, "detalhe", "Perguntar como reconhecer a mochila", ouviu),
				op(quem, "reconhecer", "Conferir se a mochila é essa", detido("autor")),
				op(quem, "fim", "Registrar o furto e encerrar", ouviu and not detido("autor"),
					"Só depois de falar com o atendente e procurar por perto." if existe("autor") else "")]
		"guarda":
			return [op(quem, "ouvir", "Perguntar se viu alguém mexendo no carro"),
				op(quem, "camera", "Pedir a gravação da câmera", feito(quem, "ouvir"))]
		"autor":
			return [op(quem, "conversar", "Perguntar se a mochila é dele"),
				risco(op(quem, "mochila", "Pedir que abra a mochila", ouviu), "ele pode se assustar e correr. Converse antes.", not feito(quem, "conversar")),
				op(quem, "abordar", "Fazer a abordagem completa", valido(atores[quem].no)),
				risco(op(quem, "prender", "Dar voz de prisão por furto", ouviu, "", true), "você ainda não viu o que há na mochila.", not nota.has("achou"))]
	return []


func _op_esqueceu(quem: String) -> Array:
	match quem:
		"dono":
			return [op(quem, "ouvir", "Perguntar como é o carro e a placa"),
				op(quem, "vaga", "Perguntar onde deixou", feito(quem, "ouvir")),
				op(quem, "mostrar", "Mostrar onde o carro está", nota.has("confere")),
				op(quem, "encerrar", "Encerrar: o carro foi encontrado", feito(quem, "mostrar")),
				risco(op(quem, "registrar", "Registrar como furto de veículo", feito(quem, "ouvir") and not nota.has("confere")),
					"ninguém procurou o carro nas outras vagas.")]
		"guarda":
			return [op(quem, "saiu", "Perguntar se esse carro saiu pela cancela", feito("dono", "ouvir"))]
		"carro":
			return [op(quem, "placa", "Comparar a placa com a que você anotou", feito("dono", "ouvir"))]
	return []


func motivo_abordagem(quem: String) -> Dictionary:
	if quem == "autor":
		var sabe := feito("dono", "ouvir") or feito("guarda", "ouvir")
		return {"motivo": "Mochila levada do carro", "fundada": sabe, "autor": nota.has("achou") or feito("dono", "detalhe"), "infracao": "detido"}
	return super(quem)


func escolheu(quem: String, o: String) -> void:
	if variacao() == "esqueceu":
		_esqueceu(quem, o)
	else:
		await _vidro(quem, o)


func _vidro(quem: String, o: String) -> void:
	match quem + ":" + o:
		"carro:olhar":
			atores.carro.fala = "Vidro quebrado, cacos no chão e porta-luvas aberto. Não mexa: pode haver digitais."
			marcar("tecnica", 10, "Olhou o carro antes de tocar")
			aviso(atores.carro.fala)
		"carro:pericia":
			atores.carro.fala = "Perícia pedida. O carro fica como está."
			marcar("tecnica", 12, "Preservou o carro para a perícia")
			aviso(atores.carro.fala)
		"carro:revirar":
			atores.carro.fala = "Não tem mais nada de valor aqui. Agora as suas digitais também estão no carro."
			marcar("tecnica", -12, "Mexeu no carro antes da perícia")
			aviso(atores.carro.fala, "ruim")
		"dono:ouvir":
			falar(quem, "Uma mochila, com o meu notebook dentro. Estava no banco de trás.")
			marcar("comunicacao", 12, "Ouviu a vítima")
			if existe("autor"):
				pista = "Procure um homem com uma mochila na calçada perto da entrada."
		"dono:detalhe":
			falar(quem, "Tem um chaveiro de bola de futebol no zíper, e o meu nome no notebook.")
			marcar("tecnica", 10, "Perguntou como reconhecer a mochila")
		"dono:reconhecer":
			falar(quem, "É a minha! Olha o chaveiro e o meu nome aqui. Que alívio, de verdade.")
			marcar("tecnica", 10, "Conferiu a mochila com a vítima")
			concluir(96, "Autor do furto detido e mochila devolvida à vítima.", "conduzido", _extra())
		"dono:fim":
			var bem: bool = feito("guarda", "camera") or feito("carro", "pericia")
			concluir(76 if bem else 58, "Vidro quebrado e mochila com notebook levada. Autor não localizado%s." % (
				", imagens e perícia pedidas" if feito("guarda", "camera") and feito("carro", "pericia") else ""), "orientado", _extra())
		"guarda:ouvir":
			falar(quem, "Um homem saiu a pé com uma mochila, faz pouco. Ficou aqui na calçada, perto da entrada." if existe("autor")
				else "Ver, não vi. Um homem saiu a pé com uma mochila, mas já faz tempo.")
			marcar("comunicacao", 8, "Ouviu o atendente")
			if existe("autor"):
				pista = "Procure um homem com uma mochila na calçada perto da entrada."
				objetivo(pista, ponto(0.0))
		"guarda:camera":
			falar(quem, "A câmera pega aquela vaga. Eu salvo e entrego para a delegacia.")
			marcar("tecnica", 12, "Garantiu a gravação da câmera")
		"autor:conversar":
			falar(quem, "É minha, sim. Quer dizer... é de um amigo. Por quê?")
			marcar("comunicacao", 6, "Abriu a conversa com educação")
		"autor:mochila":
			if convence(quem, 78.0 if feito(quem, "conversar") else 48.0):
				nota.achou = true
				falar(quem, "Tá bom. Tem um notebook que não é meu. Fui eu que quebrei o vidro.")
				marcar("tecnica", 12, "Achou o notebook antes da prisão")
				objetivo("É a mochila do carro. Dê voz de prisão.", onde_esta(quem))
			else:
				fugir(quem)
		"autor:abordar":
			await abordar(quem)
		"autor:prender":
			if await voz_de_prisao(quem):
				depois_de_deter(quem)


func _esqueceu(quem: String, o: String) -> void:
	match quem + ":" + o:
		"dono:ouvir":
			falar(quem, "É um %s, placa %s. Cheguei de manhã e agora não está mais." % [_modelo, _placa()])
			marcar("comunicacao", 10, "Ouviu quem chamou")
			atores.carro.alca.ativo = true
			atores.carro.procurado_na_rua = true
			pista = "Procure nas vagas um %s, placa %s." % [_modelo, _placa()]
		"dono:vaga":
			falar(quem, "Perto da entrada. Eu acho. Estava com pressa, falando ao telefone.")
			marcar("comunicacao", 8, "Percebeu que a pessoa não tinha certeza da vaga")
		"guarda:saiu":
			falar(quem, "Esse não saiu, não. A cancela anota todas as placas. Deve estar em outra vaga, mais para o fundo.")
			marcar("tecnica", 14, "Conferiu se o carro tinha saído")
			objetivo(pista, _vaga.origin)
		"carro:placa":
			nota.confere = true
			atores.carro.fala = "%s, placa %s. É o carro que estavam procurando, inteiro e trancado." % [_modelo.left(1).to_upper() + _modelo.substr(1), _placa()]
			marcar("tecnica", 14, "Achou o carro comparando a placa")
			aviso(atores.carro.fala, "bom")
		"dono:mostrar":
			falar(quem, "Ali no fundo? Ai, que vergonha. Eu jurava que era na entrada. Desculpa fazer vocês virem.")
			marcar("comunicacao", 10, "Deu a notícia sem constranger")
		"dono:encerrar":
			concluir(96, "O carro não foi furtado. Estava em outra vaga do mesmo estacionamento.", "nada", _extra_esqueceu())
		"dono:registrar":
			concluir(35, "Furto registrado sem procurar o carro, que estava em outra vaga do estacionamento.", "orientado", _extra_esqueceu())


func depois_de_deter(quem: String) -> void:
	if quem == "autor":
		arrecadar(atores.autor.ficha.itens[0])
		objetivo("Autor detido. Mostre a mochila para quem perdeu.", onde_esta("dono"))


func ao_abordado(quem: String, r: Dictionary) -> void:
	if detido(quem):
		depois_de_deter(quem)
	elif quem == "autor" and r.decisao == "liberado":
		marcar("tecnica", -14, "Liberou o autor do furto")
		sair(quem)
		objetivo("Volte ao dono do carro e registre.", onde_esta("dono"))
	else:
		super(quem, r)


func ao_escapar(_quem: String) -> void:
	objetivo("O autor escapou. Volte ao dono do carro e registre.", onde_esta("dono"))


func _placa() -> String:
	return str(d.placa).insert(3, " ")


func _extra() -> Dictionary:
	return {"natureza": "furto", "alternativas": ["roubo", "dano"], "chegada": "fugiu", "iscas": ["chave de fenda", "celular"],
		"exagero": "Vítima foi ameaçada com uma arma e obrigada a entregar o carro."}


func _extra_esqueceu() -> Dictionary:
	return {"natureza": "averiguação sem crime", "alternativas": ["furto de veículo", "roubo"], "chegada": "nada",
		"exagero": "Carro levado por dois homens armados e recuperado pela equipe."}
