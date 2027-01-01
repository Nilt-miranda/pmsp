extends RefCounted
## O que uma pessoa conta quando chama o policial na rua. Só textos e regras; quem conduz é rua.gd.
##
## motivo = {"aceno": o que grita, "fala": o caso ({onde} vira "na Rua Tal, nº 10"), "perguntas": [{"id","texto","resposta"}],
##   "tipo","variacao": ocorrência que existe de verdade no lugar; sem "tipo", resolve ali mesmo,
##   "lugar": o caso é no posto, estacionamento, quadra ou farmácia: só aparece se ele estiver aberto e a uma distância boa,
##   "atender": [opção, resposta], "copom": resposta, "orientar": [opção, resposta],
##   "certas": escolhas que ajudam, "urgente": gente em risco, "crime": bool, "peso", "horas": [de, até]}

const MOTIVOS := {
	"roubo": {"peso": 2.0, "crime": true, "urgente": true, "tipo": "roubo_pedestre", "variacao": "saiu", "certas": ["atender"],
		"aceno": "Polícia! Aqui, por favor!",
		"fala": "Acabaram de tomar o celular de uma pessoa {onde}. Ela ficou lá, tremendo.",
		"perguntas": [{"id": "viu", "texto": "Perguntar se viu para onde ele foi", "resposta": "Saiu andando pela calçada. De boné. Mais que isso eu não vi."}],
		"atender": ["Ir até lá agora", "Vai, vai! Ela está sozinha."],
		"copom": "Tá. Mas fala para virem logo, ela está sozinha.",
		"orientar": ["Pedir que a vítima ligue 190", "Ligar como? Levaram o celular dela..."]},
	"furto": {"peso": 2.0, "crime": true, "tipo": "furto_comercio", "variacao": "fugiu", "horas": [8, 20], "certas": ["atender"],
		"aceno": "Ô, polícia! Um minuto!",
		"fala": "Levaram mercadoria de uma loja {onde}. O gerente está na porta, bravo.",
		"perguntas": [{"id": "tempo", "texto": "Perguntar faz quanto tempo", "resposta": "Agorinha. Uns cinco minutos, no máximo."}],
		"atender": ["Ir falar com o gerente", "Ele vai ficar aliviado. Já é a terceira vez."],
		"copom": "Certo. Eu aviso o gerente que vem alguém.",
		"orientar": ["Orientar a registrar pela internet", "Vou falar para ele. Não sei se ele sabe mexer."]},
	"agressao": {"peso": 1.4, "crime": true, "urgente": true, "tipo": "violencia_domestica", "variacao": "agressao", "certas": ["atender"],
		"aceno": "Moço da polícia! Preciso falar com você!",
		"fala": "Tem uma mulher pedindo socorro numa casa {onde}. Não diz que fui eu que falei, por favor.",
		"perguntas": [{"id": "sigilo", "texto": "Garantir que ninguém vai saber quem avisou", "resposta": "Obrigada. Fiquei com medo de ligar."}], "genero": "f",
		"atender": ["Ir até a casa agora", "Graças a Deus. Vai com cuidado."],
		"copom": "Eles demoram? Ela estava gritando.",
		"orientar": ["Explicar o Ligue 180", "Eu guardo o número. Mas é agora que ela precisa."]},
	"briga": {"peso": 1.6, "crime": true, "tipo": "briga_bar", "variacao": "amigos", "horas": [17, 3], "certas": ["atender", "copom"],
		"aceno": "Ei! Polícia!",
		"fala": "Dois sujeitos estão se pegando {onde}. Começou por causa de dinheiro.",
		"perguntas": [{"id": "arma", "texto": "Perguntar se alguém está armado", "resposta": "Arma eu não vi. Só empurrão e muito grito."}],
		"atender": ["Ir separar os dois", "Beleza. Eu é que não me meto."],
		"copom": "Tá bom. Espero que não piore até lá.",
		"orientar": ["Pedir que se afaste e ligue 190 se piorar", "Já estou longe. Era só para vocês saberem."]},
	"macanetas": {"peso": 1.6, "crime": true, "tipo": "atitude_suspeita", "variacao": "macanetas", "certas": ["atender", "copom"],
		"aceno": "Seu guarda! Dá uma olhada aqui!",
		"fala": "Tem um homem puxando a maçaneta dos carros {onde}. Um por um.",
		"perguntas": [{"id": "fez", "texto": "Perguntar se ele abriu algum carro", "resposta": "Abrir, não vi. Mas ele mexeu com um ferrinho num deles."}],
		"atender": ["Ir verificar", "Vai lá que ainda pega ele."],
		"copom": "Certo. Vou ficar de olho no meu carro.",
		"orientar": ["Orientar a conferir as portas do carro", "O meu está trancado. E os dos outros?"]},
	"carro_largado": {"peso": 1.4, "crime": true, "tipo": "veiculo_localizado", "variacao": "abandonado", "certas": ["atender", "copom"],
		"aceno": "Opa! Vocês podem ver uma coisa?",
		"fala": "Largaram um carro {onde} faz dias. Vidro aberto e tudo.",
		"perguntas": [{"id": "dono", "texto": "Perguntar se é de alguém da rua", "resposta": "De ninguém. Perguntei em todas as casas."}],
		"atender": ["Ir conferir a placa", "Boa. Aquilo está me dando agonia."],
		"copom": "Tá. Se guincharem, melhor ainda.",
		"orientar": ["Explicar como denunciar carro abandonado", "Vou ligar, então. Valeu."]},
	"perdido": {"peso": 1.6, "tipo": "atitude_suspeita", "variacao": "perdido", "certas": ["atender"],
		"aceno": "Por favor! Alguém ajuda aqui!",
		"fala": "Tem uma pessoa idosa perdida {onde}. Está tentando abrir um portão que não é dela.",
		"perguntas": [{"id": "nome", "texto": "Perguntar se ela disse o nome", "resposta": "Disse que mora ali. Mas ali mora outra pessoa."}],
		"atender": ["Ir ajudar", "Que bom. Fiquei com dó, parece minha avó."],
		"copom": "Tá bom. Só não deixem a pessoa esperando muito.",
		"orientar": ["Pedir que fique com a pessoa até a família chegar", "Eu ficaria, mas entro no serviço agora."]},
	"barulho": {"peso": 1.4, "tipo": "perturbacao", "variacao": "festa", "horas": [18, 4], "certas": ["atender", "copom", "orientar"],
		"aceno": "Ô, polícia! Olha esse barulho!",
		"fala": "Está ouvindo? É festa {onde}. Ninguém dorme mais nessa rua.",
		"perguntas": [{"id": "pediu", "texto": "Perguntar se já pediu para baixar", "resposta": "Pedi uma vez. Baixaram por dez minutos."}],
		"atender": ["Ir conversar com o dono da festa", "Isso. De vocês eles têm respeito."],
		"copom": "Tá. Vou pôr um algodão no ouvido.",
		"orientar": ["Explicar o horário de silêncio e o 190", "Não sabia que podia ligar para isso. Valeu."]},
	"sem_pagar": {"peso": 2.0, "crime": true, "tipo": "furto_comercio", "variacao": "posto_sem_pagar", "lugar": "posto", "certas": ["atender", "copom"],
		"aceno": "Polícia! Vocês viram um carro correndo?",
		"fala": "Um carro encheu o tanque no Posto Sabiá e foi embora sem pagar. O frentista está lá, desesperado.",
		"perguntas": [{"id": "carro", "texto": "Perguntar como era o carro", "resposta": "Não reparei. O frentista viu melhor e leu um pedaço da placa."}],
		"atender": ["Ir falar com o frentista", "Vai lá. Se não acharem, descontam dele."],
		"copom": "Tá. Eu aviso o rapaz do posto que vem alguém.",
		"orientar": ["Dizer que o posto registre pela internet", "Vou falar. Mas o carro ainda deve estar por aqui..."]},
	"vidro": {"peso": 2.0, "crime": true, "tipo": "furto_veiculo", "variacao": "vidro", "lugar": "estacionamento", "certas": ["atender", "copom"],
		"aceno": "Ei, polícia! Aqui!",
		"fala": "Quebraram o vidro de um carro no Estacionamento Lisboa. Vi um homem saindo de lá com uma mochila.",
		"perguntas": [{"id": "onde", "texto": "Perguntar para onde ele foi", "resposta": "Ficou ali perto, na mesma calçada. Nem correu."}],
		"atender": ["Ir até o estacionamento", "Boa. O atendente da guarita também viu."],
		"copom": "Certo. Espero que cheguem antes de ele ir embora.",
		"orientar": ["Pedir que o dono do carro ligue 190", "O dono está lá tremendo de raiva. Mas eu falo."]},
	"remedio": {"peso": 2.0, "tipo": "perturbacao", "variacao": "farmacia", "lugar": "farmacia", "certas": ["atender"],
		"aceno": "Licença! Podem dar uma ajuda?",
		"fala": "Tem uma pessoa de idade gritando na porta da Farmácia Boa Hora. Não é briga, acho que é desespero.",
		"perguntas": [{"id": "motivo", "texto": "Perguntar se sabe o motivo", "resposta": "Parece que o remédio acabou. Ninguém está conseguindo conversar."}],
		"atender": ["Ir conversar com a pessoa", "Que bom. Com jeito, acho que se acalma."],
		"copom": "Tá. Só pede para virem com calma.",
		"orientar": ["Dizer que a farmácia resolve", "Eles já tentaram. Mas tudo bem."]},
	"caminho": {"peso": 1.5, "certas": ["atender", "orientar"],
		"aceno": "Moço! Uma informação!",
		"fala": "Estou procurando a delegacia. Perdi meus documentos e me mandaram ir lá.",
		"perguntas": [],
		"atender": ["Explicar o caminho com calma", "Avenida Nove de Julho Nova, pertinho da Itapuã. Achei no mapa, valeu!"],
		"copom": "No rádio? Era só para saber a rua...",
		"orientar": ["Dizer que documento perdido se registra pela internet", "Sério? Economizei uma viagem. Valeu!"]},
	"garagem": {"peso": 1.4, "certas": ["atender", "copom", "orientar"],
		"aceno": "Polícia! Dá para me ajudar aqui?",
		"fala": "Pararam na frente da minha garagem de novo e eu preciso sair para trabalhar.",
		"perguntas": [{"id": "dono", "texto": "Perguntar se sabe de quem é o carro", "resposta": "É de gente que vai no salão ali da esquina. Todo dia é um."}],
		"atender": ["Sugerir chamar o dono no salão da esquina", "Vou lá pedir. Com a polícia aqui ele vem rapidinho."],
		"copom": "O trânsito manda o guincho? Ótimo. Vou esperar aqui.",
		"orientar": ["Passar o telefone da fiscalização de trânsito", "Anotei. Da próxima vez ligo direto para eles."]},
	"susto": {"peso": 1.1, "certas": ["atender", "orientar"], "horas": [18, 5],
		"aceno": "Licença! Vocês vão ficar por aqui?",
		"fala": "Vou descer a rua de trás sozinha e o poste está apagado. Fiquei com receio.",
		"perguntas": [],
		"atender": ["Acompanhar com os olhos até a esquina", "Obrigada. Só de saber que tem alguém olhando já ajuda."],
		"copom": "Precisa disso tudo? Era só até a esquina.",
		"orientar": ["Indicar o caminho mais iluminado", "Pela avenida? É verdade, lá está claro. Obrigada!"], "genero": "f"},
}


## Ainda nesse horário? "horas": [17, 3] atravessa a meia-noite.
static func cabe(m: Dictionary, hora: int) -> bool:
	if not m.has("horas"):
		return true
	var de: int = m.horas[0]
	var ate: int = m.horas[1]
	return hora >= de and hora < ate if de < ate else hora >= de or hora < ate


static func ids(hora: int, crime: bool) -> Array:
	return MOTIVOS.keys().filter(func(k: String) -> bool: return cabe(MOTIVOS[k], hora) and MOTIVOS[k].get("crime", false) == crime)


## "na Rua das Palmeiras, nº 338"; lugar sem nome de via fica com "em".
static func onde(endereco: String) -> String:
	return ("na " if endereco.get_slice(" ", 0) in ["Rua", "Avenida", "Praça", "Travessa", "Alameda", "Estrada"] else "em ") + endereco
