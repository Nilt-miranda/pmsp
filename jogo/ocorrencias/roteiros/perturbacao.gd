extends "base.gd"
## Perturbação de sossego: festa em casa, paredão na calçada, som alto na quadra, ou silêncio quando a viatura chega.
## O cliente exaltado da farmácia tem roteiro próprio.

const VARIACOES := {"festa": 4.0, "paredao": 3.0, "nada": 1.5, "quadra": 2.5, "farmacia": 3.0}
const LUGARES := {"quadra": ["quadra"], "farmacia": ["farmacia"]}
const ARQUIVOS := {"farmacia": "exaltado_farmacia"}
const NATUREZAS := {"farmacia": "cliente exaltado na farmácia"}
const DESPACHOS := {
	"festa": "Vizinho reclama de som alto em festa numa residência. Diz que já pediu para baixar.",
	"paredao": "Carro com som alto na calçada. Solicitante diz que ninguém dorme na rua.",
	"nada": "Som alto vindo de uma casa, solicitante não quis se identificar.",
	"quadra": "Quadra da Vila. Caixa de som muito alta durante o jogo. Uma moradora pede que baixem.",
	"farmacia": "Farmácia Boa Hora. Cliente gritando no balcão porque o remédio acabou. Ninguém foi agredido.",
}
## Por variação: quem é o responsável, o que ele diz, como resiste, e a queixa da vizinha.
const FALAS := {
	"festa": {"rotulo": "dono da festa", "fala": "Opa. Que foi? É aniversário da minha filha.",
		"nao": "Ih, isso é coisa daquela vizinha. Estou na minha festa.",
		"queixa": "Está assim desde as duas da tarde. Todo santo fim de semana é isso! Minha mãe tem oitenta e nove anos e não dorme."},
	"paredao": {"rotulo": "dono do carro", "fala": "Opa, chefia. Só um sonzinho com os amigos.", "nao": "A rua é pública, ué.",
		"queixa": "Está assim desde as duas da tarde. Todo santo fim de semana é isso! Minha mãe tem oitenta e nove anos e não dorme."},
	"quadra": {"rotulo": "quem organiza o jogo", "fala": "Opa. É só o nosso jogo, com um som para animar.", "nao": "A quadra é pública, ué.",
		"queixa": "O jogo não me incomoda, é bom ver a quadra cheia. O problema é a caixa de som virada para a minha janela."}}


func montar() -> void:
	if variacao() == "nada":
		coisa("portao", "Escutar no portão", ponto(0.0))
		return
	var f: Dictionary = FALAS[variacao()]
	var quadra := variacao() == "quadra"
	pessoa("vizinha", "testemunha", ponto(2.0 if atraso == 2 else 15.0), {"genero": "f", "rotulo": "solicitante", "idade": 63,
		"temperamento": "nervoso", "bo": ["Solicitante"],
		"fala": "Até que enfim! Fui eu que chamei. Olha a altura desse som!"})
	pessoa("responsavel", "civil", no_lugar("portao") if quadra else ponto(0.0), {"funcao": "jogador" if quadra else "", "genero": "m", "rotulo": f.rotulo,
		"temperamento": "folgado" if rng.randf() < 0.5 else "calmo", "embriaguez": {"festa": 0.2, "paredao": 0.5}.get(variacao(), 0.0),
		"bo": ["Autor", "Parte envolvida"], "animar": "conversar",
		"fala": f.fala})
	if variacao() == "paredao":
		carro("hatch", vaga(-2.0), Veiculos.nova_ficha("hatch"))
		pessoa("amiga", "civil", ponto(-4.0), {"genero": "f", "rotulo": "amiga dele", "idade": 27,
			"fala": "Eu vim de ônibus. Não bebo, tomo remédio."})
	nota.recusas = 0


func ao_chegar() -> void:
	if variacao() == "nada":
		objetivo("A rua está quieta. Confira no portão.", ponto(0.0))
	elif atraso == 2:
		nota.bate_boca = true
		animar("vizinha", "discutir")
		animar("responsavel", "discutir")
		falar("vizinha", "Eu esperei uma vida por vocês! Vim resolver eu mesma!")
		objetivo("A vizinha e o responsável pelo som estão batendo boca. Separe os dois.", onde_esta("responsavel"))
	else:
		objetivo("Fale com quem reclamou e com o responsável pelo som.", onde_esta("vizinha"))


func opcoes(quem: String) -> Array:
	var briga: bool = nota.get("bate_boca", false)
	match quem:
		"portao":
			return [op(quem, "escutar", "Escutar da calçada"),
				op(quem, "bater", "Bater no portão", feito(quem, "escutar")),
				op(quem, "nada", "Informar que nada foi constatado", feito(quem, "escutar"))]
		"morador":
			return [op(quem, "perguntar", "Perguntar pela festa"),
				op(quem, "fim", "Orientar sobre o horário e encerrar", feito(quem, "perguntar"))]
		"vizinha":
			return [op(quem, "separar", "Pedir que ela espere ali do lado", briga),
				op(quem, "ouvir", "Ouvir a reclamação", not briga),
				op(quem, "antes", "Perguntar se já chamou a polícia antes", feito(quem, "ouvir")),
				op(quem, "retorno", "Contar o que ficou combinado", nota.get("baixou", false) and feito(quem, "ouvir"))]
		"responsavel":
			var livre: bool = not briga and not nota.get("baixou", false)
			return [op(quem, "separar", "Entrar no meio e pedir calma aos dois", briga),
				op(quem, "calma", "Explicar a reclamação e pedir para baixar", livre),
				op(quem, "lei", "Explicar a lei e o que acontece se continuar", livre and nota.recusas > 0),
				risco(op(quem, "ordem", "\"Desliga agora ou vai preso\"", livre), "ameaça logo de cara costuma irritar e tira pontos."),
				op(quem, "termo", "Registrar termo e recolher o equipamento", livre and nota.recusas > 1,
					"Para quando a conversa não resolveu."),
				op(quem, "horario", "Combinar um horário para desligar o som", variacao() == "quadra" and nota.get("baixou", false)),
				op(quem, "dirigir", "Perguntar quem vai levar o carro", variacao() == "paredao" and nota.get("baixou", false)),
				risco(op(quem, "encerrar", "Conferir da calçada e encerrar", nota.get("baixou", false),
					"" if feito("vizinha", "ouvir") else "Quem chamou ainda não foi ouvida."),
					"ele bebeu e ninguém perguntou quem vai dirigir.", variacao() == "paredao" and not feito(quem, "dirigir"))]
		"amiga":
			return [op(quem, "chave", "Pedir que ela leve o carro", feito("responsavel", "dirigir"))]
	return []


func escolheu(quem: String, o: String) -> void:
	match quem + ":" + o:
		"portao:escutar":
			atores.portao.fala = "Nenhum som. Tem copo descartável no chão e uma luz acesa na sala."
			marcar("tecnica", 8, "Conferiu o local antes de dar baixa")
			aviso(atores.portao.fala)
		"portao:bater":
			pessoa("morador", "civil", ponto(1.5), {"rotulo": "quem atendeu", "bo": ["Parte envolvida"]})
			falar("morador", "Oi? Aconteceu alguma coisa?")
		"portao:nada":
			concluir(70, "Local em silêncio. Nada constatado.", "nada", {"chegada": "nada", "exagero":
				"Festa com som excessivo, encerrada por ordem da equipe."})
		"morador:perguntar":
			if atraso > 0:
				falar(quem, "Teve um churrasco, sim, mas acabou faz mais de hora. Já foi todo mundo.")
			else:
				falar(quem, "Festa? Aqui não. O som era do carro que passou anunciando a pizzaria. Ou alguém passou trote.")
			marcar("comunicacao", 10, "Ouviu o morador com educação")
		"morador:fim":
			concluir(90, "Som já desligado. Morador orientado sobre o horário de silêncio.", "nada", {"chegada": "nada",
				"exagero": "Festa com som excessivo, encerrada por ordem da equipe."})
		"vizinha:separar", "responsavel:separar":
			nota.bate_boca = false
			marcar("tecnica", 12, "Separou as partes antes de ouvir")
			animar("vizinha", "parado")
			animar("responsavel", "parado")
			andar_ate("vizinha", ponto(9.0))
			falar("vizinha", "Tá bom, tá bom. Eu espero ali.")
			falar("responsavel", "Ela já chegou gritando, chefe. Eu ia baixar.")
			objetivo("Ouça cada um em separado.", onde_esta("responsavel"))
		"vizinha:ouvir":
			falar(quem, FALAS[variacao()].queixa)
			marcar("comunicacao", 8, "Ouviu a solicitante")
		"vizinha:antes":
			falar(quem, "Bom... chamar, chamar, é a primeira vez. Da outra vez era a casa do lado. Mas hoje passou do limite.")
			marcar("tecnica", 5, "Percebeu a contradição no relato")
		"vizinha:retorno":
			falar(quem, "Se ficar assim, está ótimo. Obrigada por voltar para me avisar.")
			marcar("comunicacao", 12, "Deu retorno a quem chamou")
		"responsavel:calma":
			marcar("comunicacao", 12, "Pediu com respeito e explicou o motivo")
			_resposta(convence(quem, 66.0), "Puxa, não sabia que estava incomodando. Vou baixar já.",
				FALAS[variacao()].nao)
		"responsavel:lei":
			marcar("comunicacao", 6, "Explicou a lei sem ameaçar")
			_resposta(convence(quem, 88.0), "Tá certo. Não quero problema. Pronto, desliguei.", "Quero ver onde está escrito isso.")
		"responsavel:ordem":
			marcar("comunicacao", -18, "Ameaçou com prisão logo de cara")
			_resposta(convence(quem, 48.0), "Precisa falar assim? Desliguei, pronto.", "Preso por causa de música? Filma aí, gente!")
		"responsavel:termo":
			arrecadar("equipamento de som")
			concluir(78, "Responsável recusou os pedidos. Termo assinado e equipamento de som recolhido.", "termo",
				{"alternativas": ["desobediência", "ameaça"],
				"exagero": "Responsável agrediu a equipe verbalmente e resistiu à ação."})
		"responsavel:horario":
			falar(quem, "Às nove a gente desliga a caixa e joga sem som. Pode avisar a vizinha.")
			marcar("comunicacao", 10, "Combinou um horário com quem usa a quadra")
		"responsavel:dirigir":
			falar(quem, "Eu mesmo levo, moro ali na esquina... é, bebi umas quatro. Melhor não, né?")
			marcar("tecnica", 12, "Pensou em quem ia dirigir depois")
		"amiga:chave":
			falar(quem, "Levo sim. Dá a chave aí, seu teimoso.")
			marcar("tecnica", 8, "Garantiu motorista sóbrio")
		"responsavel:encerrar":
			_encerrar()


func _resposta(aceitou: bool, sim: String, nao: String) -> void:
	falar("responsavel", sim if aceitou else nao)
	if aceitou:
		nota.baixou = true
		objetivo("O som baixou. Confira e encerre.", onde_esta("responsavel"))
	else:
		nota.recusas += 1


func _encerrar() -> void:
	var extra := {"alternativas": ["ameaça", "vias de fato"], "exagero":
		"Som em volume extremo; responsável desacatou a equipe e só obedeceu sob ameaça de prisão."}
	if variacao() == "paredao" and not feito("responsavel", "dirigir"):
		concluir(62, "Som desligado, mas o dono do carro saiu dirigindo depois de beber.", "orientado", extra)
	elif feito("vizinha", "ouvir") or feito("vizinha", "separar") or feito("responsavel", "separar"):
		concluir(94, "Som baixado na conversa. As duas partes ficaram orientadas.", "orientado", extra)
	else:
		concluir(80, "Som baixado. A solicitante não chegou a ser ouvida.", "orientado", extra)
