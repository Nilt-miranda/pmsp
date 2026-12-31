extends "base.gd"
## Roubo com refém (rara). Aqui ficam o cerco, a testemunha e o depois; a negociação e a linha de tiro são do `combate`.
## O que se faz antes de falar com ele (isolar, descobrir o nome, pedir a equipe especializada) já o deixa mais calmo.

const VARIACOES := {"loja": 3.0, "aprendiz": 2.0}
const DESPACHOS := {
	"loja": "Roubo em loja com refém. Um autor armado, uma funcionária com ele. Mantenham distância.",
	"aprendiz": "Roubo em loja, autor segurando um cliente. Solicitante diz que ele parece muito novo e nervoso.",
}
const COMECA_PERTO := 13.0
const COMECA_EM := 9 ## minutos de jogo até ele chamar a atenção sozinho


func montar() -> void:
	var novo := variacao() == "aprendiz"
	pessoa("autor", "suspeito", ponto(0.0), {"genero": "m", "rotulo": "autor", "idade": 19 if novo else 34,
		"temperamento": "assustado" if novo else "nervoso", "armado": "revolver", "cooperacao": 55.0 if novo else 40.0,
		"itens": ["dinheiro do caixa"], "bo": ["Autor"], "fala": "Ninguém chega perto!"})
	pessoa("refem", "vitima", ponto(0.6), {"genero": "f" if not novo else "m", "rotulo": "refém", "temperamento": "assustado",
		"bo": ["Vítima"], "fala": "Por favor..."})
	pessoa("testemunha", "testemunha", ponto(-24.0), {"rotulo": "gerente da loja", "temperamento": "nervoso", "bo": ["Testemunha"],
		"fala": "Ele está com a minha funcionária!" if not novo else "Ele pegou um cliente! É um menino, está tremendo."})
	coisa("cerco", "Isolar a calçada", ponto(-19.0))
	nota.calma = 40.0 if novo else 28.0
	if atraso == 2:
		nota.calma -= 8.0


func ao_chegar() -> void:
	objetivo("Não se aproxime. Isole a área e fale com o gerente antes de negociar.", ponto(-19.0))
	aviso("Autor armado com refém. A vida do refém vem primeiro.", "ruim")


func opcoes(quem: String) -> Array:
	var depois: bool = nota.has("fim_cena")
	match quem:
		"cerco":
			return [op(quem, "isolar", "Afastar os curiosos e fechar a calçada", not depois),
				op(quem, "equipe", "Pedir apoio e equipe especializada pelo rádio", not depois)]
		"testemunha":
			return [op(quem, "ouvir", "Perguntar quantos são e o que ele quer", not depois),
				op(quem, "nome", "Perguntar se alguém sabe o nome dele", feito(quem, "ouvir") and not depois),
				op(quem, "camera", "Pedir a gravação da loja", depois),
				_fim(op(quem, "fim", "Preservar o local e encerrar", depois and _resolvido()))]
		"refem":
			return [op(quem, "acolher", "Ficar junto e perguntar se houve ferimento", depois),
				op(quem, "socorro", "Chamar o SAMU", depois and not nota.has("samu")),
				_fim(op(quem, "fim", "Preservar o local e encerrar", depois and feito(quem, "acolher") and _resolvido()))]
		"autor":
			return [op(quem, "socorro_autor", "Chamar socorro para ele", atores.autor.situacao == "ferido" and not nota.has("samu"))]
	return []


func _fim(o: Dictionary) -> Dictionary:
	return risco(o, "há um ferido sem socorro.", not nota.has("samu") and (atores.refem.situacao == "ferido" or atores.autor.situacao == "ferido"))


func proximo_passo() -> Array:
	var r := super()
	if not r.is_empty() or nota.has("cena"):
		return r
	return ["Tudo pronto. Chegue devagar perto do autor para começar a negociar.", ponto(0.0)]


func _resolvido() -> bool:
	return not existe("autor") or detido("autor") or atores.autor.situacao == "ferido"


func motivo_abordagem(quem: String) -> Dictionary:
	if quem == "autor":
		return {"motivo": "Roubo com refém", "fundada": true, "autor": true, "infracao": "detido"}
	return super(quem)


func minuto(desde: int) -> void:
	if not nota.has("cena") and desde >= COMECA_EM:
		_negociar()


func vigiar() -> void:
	super()
	if acabou or ocupado or nota.has("cena") or Jogo.jogador == null or not valido(atores.autor.no):
		return
	if d.get("chegou", false) and Jogo.jogador.global_position.distance_to(atores.autor.no.global_position) < COMECA_PERTO:
		_negociar()


func escolheu(quem: String, o: String) -> void:
	match quem + ":" + o:
		"cerco:isolar":
			nota.calma += 12.0
			marcar("tecnica", 16, "Isolou a área antes de negociar")
			aviso("Calçada fechada. Sem plateia, ele fala mais baixo.", "bom")
		"cerco:equipe":
			nota.calma += 6.0
			marcar("tecnica", 14, "Pediu apoio e equipe especializada")
			Copom.pedir_apoio("roubo com refém", 3)
		"testemunha:ouvir":
			marcar("tecnica", 8, "Levantou informações antes de agir")
			falar(quem, "É um só. Pediu o dinheiro, ouviu a sirene e se apavorou. Eu acho que eram dois. Não, o outro era cliente.")
		"testemunha:nome":
			nota.calma += 12.0
			marcar("comunicacao", 14, "Descobriu como chamar o autor pelo nome")
			falar(quem, "A moça do caixa estudou com ele. %s. Disse que a mãe dele mora aqui perto." % nome("autor").get_slice(" ", 0))
		"testemunha:camera":
			marcar("tecnica", 6, "Garantiu a gravação da câmera")
			falar(quem, "Está tudo gravado. Levo no distrito.")
		"refem:acolher":
			marcar("comunicacao", 12, "Acolheu a vítima")
			falar(quem, "Acabou? Acabou mesmo? Minhas pernas não param." if atores.refem.situacao != "ferido"
				else "Está doendo. Não sai daqui.")
		"refem:socorro":
			socorrer(quem)
		"autor:socorro_autor":
			socorrer(quem)
		"testemunha:fim", "refem:fim":
			_encerrar()


func _negociar() -> void:
	if nota.has("cena") or acabou or not existe("autor") or not existe("refem"):
		return
	nota.cena = true
	var r: Dictionary = await Combate.cena_refem(atores.autor.no, atores.refem.no, {"oc": oc, "variacao": variacao(),
		"calma": nota.calma, "apoio": apoio})
	if acabou:
		return
	if r.resultado == "cancelado":
		nota.erase("cena") # interrompida de fora: recomeça quando o policial voltar
		return
	nota.fim_cena = r.resultado
	d.negociou = r.negociou
	if r.negociou:
		marcar("comunicacao", 16, "Negociou com o autor")
	match r.resultado:
		"rendido":
			atores.autor.situacao = "contido"
			atores.autor.alca.texto = "Algemar " + nome("autor")
			objetivo("Ele se entregou. Algeme e cuide do refém.", atores.autor.no.global_position)
		"alvejado", "alvejado_morto":
			fatos_forca("disparo")
			d.forca_legitima = r.tiro_legitimo
			atores.autor.situacao = "ferido" if r.resultado == "alvejado" else "morto"
			if valido(atores.autor.no) and r.resultado == "alvejado":
				atores.autor.alca.texto = "Socorrer " + nome("autor")
			objetivo("O refém está livre. Chame o socorro e preserve o local.", ponto(0.0))
		"refem_ferido":
			atores.refem.situacao = "ferido"
			atores.autor.situacao = "reagindo"
			if valido(atores.autor.alca):
				atores.autor.alca.texto = "Conter " + nome("autor")
			objetivo("O refém foi ferido. Contenha o autor e chame o socorro.", ponto(0.0))
		"fugiu":
			escapou("autor")


## Durante a cena, a morte do autor é contada pelo retorno do combate.
func ao_morrer(quem: String) -> void:
	if quem == "autor":
		nota.fim_cena = nota.get("fim_cena", "alvejado_morto")
		objetivo("O autor morreu. Cuide do refém e preserve o local.", ponto(0.0))
	else:
		super(quem)


func depois_de_deter(_quem: String) -> void:
	arrecadar("revólver")
	arrecadar("dinheiro do caixa")
	objetivo("Autor detido. Fique com o refém.", ponto(0.0))


func ao_abordado(quem: String, r: Dictionary) -> void:
	if detido(quem):
		depois_de_deter(quem)
	else:
		super(quem, r)


func ao_escapar(_quem: String) -> void:
	nota.fim_cena = "fugiu"
	objetivo("O autor escapou. Cuide do refém.", ponto(0.0))


func _encerrar() -> void:
	var fim: String = nota.fim_cena
	var ferido: bool = atores.refem.situacao == "ferido"
	if ferido:
		concluir(35 if nota.has("samu") else 15, "O refém foi ferido pelo autor durante o cerco.", "socorro", _extra())
	elif detido("autor"):
		concluir(100, "Refém libertado sem ferimentos e autor detido.", "conduzido", _extra())
	elif fim == "fugiu":
		concluir(60, "Refém a salvo. O autor escapou.", "preservado", _extra())
	else:
		if nota.has("samu"):
			marcar("tecnica", 6, "Socorreu também o autor")
		concluir(68 if d.get("forca_legitima", false) else 15, "Refém a salvo. O autor foi atingido e o local, preservado para a perícia.",
			"preservado", _extra())


func _extra() -> Dictionary:
	return {"natureza": "roubo com refém", "alternativas": ["roubo", "sequestro"], "chegada": "andamento",
		"iscas": ["pistola"], "exagero": "Autor atirou várias vezes contra a equipe antes de se entregar."}
