extends RefCounted
## Regras de uma abordagem, sem cena nem tela: estado do abordado, efeito de cada atitude, risco de reação e
## avaliação final. abordagem.gd mostra isto no mundo. Aqui dá para simular centenas de conversas em teste.

const Fatos := preload("res://abordagem/fatos.gd")

## Humor de partida: quanto aguenta, quão tenso está e quanto ajuda (a cooperação da ficha já traz o
## temperamento; aqui só o que a presença da polícia muda).
const HUMOR := {
	"calmo": {"paciencia": 80.0, "tensao": 15.0, "coop": 0.0},
	"nervoso": {"paciencia": 60.0, "tensao": 45.0, "coop": 0.0},
	"folgado": {"paciencia": 58.0, "tensao": 15.0, "coop": -6.0},
	"agressivo": {"paciencia": 42.0, "tensao": 38.0, "coop": -4.0},
	"assustado": {"paciencia": 66.0, "tensao": 52.0, "coop": 0.0},
}
## Efeito do tom: [cooperação, tensão, paciência, tratamento].
const EFEITO_TOM := {
	"calmo": {"calmo": [6, -6, -2, 4], "nervoso": [6, -9, -2, 4], "folgado": [2, -2, -3, 2], "agressivo": [4, -6, -4, 3], "assustado": [8, -12, -1, 5]},
	"firme": {"calmo": [3, 0, -4, 0], "nervoso": [3, 3, -4, 0], "folgado": [9, 2, -5, 0], "agressivo": [2, 5, -7, 0], "assustado": [2, 5, -3, 0]},
	"duro": {"calmo": [-6, 10, -14, -12], "nervoso": [-2, 14, -12, -12], "folgado": [16, 6, -10, -8], "agressivo": [-4, 18, -16, -10], "assustado": [0, 20, -8, -14]},
}
const PENDOR_FUGA := {"calmo": 0.8, "nervoso": 1.3, "folgado": 0.7, "agressivo": 0.8, "assustado": 1.4}
const PENDOR_BRIGA := {"calmo": 0.15, "nervoso": 0.5, "folgado": 0.6, "agressivo": 1.6, "assustado": 0.2}
const PENDOR_ARMA := {"calmo": 0.4, "nervoso": 1.0, "folgado": 0.6, "agressivo": 1.5, "assustado": 0.5}
const PENDOR_QUEIXA := {"calmo": 1.1, "nervoso": 0.9, "folgado": 1.3, "agressivo": 1.1, "assustado": 0.6}
## Tempo de cada etapa, em passos. A paciência e a acusação de demora contam passos, não o relógio:
## ler devagar não é culpa do policial.
const CUSTO := {"radio": 2, "placa": 2, "busca": 2, "busca_carro": 3}
const EXIGENCIAS := ["posicionar", "documento", "doc_carro", "descer", "busca", "busca_carro"]
const TEXTO_EXCESSO := {
	"sem_motivo": "Abordou sem nenhum fato que justificasse.",
	"sem_verbalizar": "Agiu sem se anunciar como polícia.",
	"motivo_nao_explicado": "Não explicou o motivo da abordagem.",
	"busca_sem_suspeita": "Revistou sem fundada suspeita.",
	"demora": "Segurou a pessoa tempo demais sem necessidade.",
	"grito": "Gritou com quem estava colaborando.",
	"humilhacao": "Tratou a pessoa de forma humilhante.",
	"forca_demais": "Usou algema ou força sem necessidade.",
	"detencao_indevida": "Deteve sem crime que sustentasse.",
	"autuacao_indevida": "Autuou sem infração.",
	"reabordagem": "Parou de novo a mesma pessoa sem fato novo.",
	"nao_identificou": "Estava à paisana e não se identificou.",
}
const PESO_GRAVIDADE := {"leve": 1, "media": 2, "grave": 4}

var ficha: Dictionary
## {"reputacao", "percepcao", "comunicacao", "controle", "descontrole", "colegas", "noite", "blitz", "fundada",
##  "autor", "infracao", "paisana": ""|"identificado"|"anonimo", "reabordagem": bool}
var amb: Dictionary
## Ficha do veículo, {} se for só pessoa.
var carro: Dictionary
var rng: RandomNumberGenerator

var paciencia := 50.0
var tensao := 30.0
var cooperacao := 50.0
## Como a pessoa está se sentindo tratada.
var tratamento := 60.0
var tom := "firme"
var fatos: Array[Dictionary] = []
var achados: Array[Dictionary] = []
var excessos: Array[Dictionary] = []
var observado: Array[String] = []
var passos := 0
var verbalizou := false
var posicionado := false
var contido := false ## rendido depois de fuga, luta ou arma
var no_carro := false
var revistado := false
var carro_revistado := false
var consultado := false
var motivo_dito := ""
var esclarecido := false
## "" | "documento" | "nome" | "nome_falso"
var identificacao := ""
var provas := {"crime": [], "infracao": []}
var medidas: Array[String] = []

var _recusas := {}
var _perguntas := {}
var _duros := 0
var _protestou := false


func _init(ficha_: Dictionary, ambiente: Dictionary, fatos_: Array[Dictionary], gerador: RandomNumberGenerator, carro_: Dictionary = {}) -> void:
	ficha = ficha_
	amb = ambiente
	fatos = fatos_
	rng = gerador
	carro = carro_
	no_carro = not carro.is_empty()
	var h: Dictionary = HUMOR[temperamento()]
	var bebida := embriaguez()
	paciencia = h.paciencia
	tensao = h.tensao + _culpa() * 18.0 + (6.0 if amb.get("noite", false) else 0.0) + bebida * 6.0
	cooperacao = float(ficha.get("cooperacao", 60.0)) + h.coop + float(amb.get("reputacao", 0.0)) * 0.15 - bebida * 15.0 - _culpa() * 8.0
	if ficha.get("conhece_jogador", false):
		cooperacao += clampf(float(amb.get("reputacao", 0.0)) * 0.2, -10.0, 10.0)
	match str(amb.get("paisana", "")):
		"identificado":
			tensao += 10.0
			cooperacao -= 12.0
		"anonimo":
			tensao += 32.0
			cooperacao -= 25.0
			_excesso("nao_identificou", "media")
	if amb.get("reabordagem", false):
		paciencia -= 20.0
		tratamento -= 10.0
		_excesso("reabordagem", "leve")
	if amb.get("autor", false):
		provas.crime.append("apontado como autor")
	match str(amb.get("infracao", "")):
		"detido":
			provas.crime.append("crime da ocorrência")
		"autuado":
			provas.infracao.append("infração da ocorrência")
	if carro.get("situacao", "") in ["roubado", "furtado"] and tem_fato("placa_irregular"):
		_provar_roubo()
	if tem_fato("licenciamento"):
		_provar_licenciamento()
	_limitar()


func temperamento() -> String:
	var t: String = ficha.get("temperamento", "calmo")
	return t if HUMOR.has(t) else "calmo"


func embriaguez() -> float:
	return clampf(float(ficha.get("embriaguez", 0.0)), 0.0, 1.0)


## O que a pessoa tem a perder. O jogador não vê; só o comportamento denuncia.
func _culpa() -> float:
	var c := 0.0
	if ficha.get("procurado", false):
		c += 0.9
	if ficha.get("armado", "") != "":
		c += 0.6
	match Fatos.pior(Fatos.achados_pessoa(ficha).filter(func(a: Dictionary) -> bool: return a.id != ficha.get("armado", ""))):
		"crime":
			c += 0.7
		"infracao":
			c += 0.25
	if carro.get("situacao", "") in ["roubado", "furtado"]:
		c += 0.9
	if amb.get("autor", false) or amb.get("infracao", "") == "detido":
		c += 0.4
	return minf(c, 1.3)


## Quantas vezes o policial falou duro.
func duros() -> int:
	return _duros


func soma_fatos() -> int:
	return fatos.reduce(func(s: int, f: Dictionary) -> int: return s + int(f.peso), 0)


func tem_fato(id: String) -> bool:
	return fatos.any(func(f: Dictionary) -> bool: return f.id == id)


func juntar_fato(id: String) -> void:
	if not tem_fato(id):
		fatos.append(Fatos.fato(id))


## Suspeita que sustenta uma busca: um fato forte, dois fracos somados, ou o que a ocorrência já trouxe.
func suspeita_fundada() -> bool:
	return amb.get("fundada", false) or soma_fatos() >= 2 or not provas.crime.is_empty()


func parada_justificada() -> bool:
	return amb.get("blitz", false) or amb.get("fundada", false) or not fatos.is_empty()


func _excesso(tipo: String, gravidade: String) -> void:
	for e in excessos:
		if e.tipo == tipo:
			if PESO_GRAVIDADE[gravidade] > PESO_GRAVIDADE[e.gravidade]:
				e.gravidade = gravidade
			return
	excessos.append({"tipo": tipo, "texto": TEXTO_EXCESSO[tipo], "gravidade": gravidade})


func peso_excessos() -> int:
	return excessos.reduce(func(s: int, e: Dictionary) -> int: return s + int(PESO_GRAVIDADE[e.gravidade]), 0)


func _limitar() -> void:
	paciencia = clampf(paciencia, 0.0, 100.0)
	tensao = clampf(tensao, 0.0, 100.0)
	cooperacao = clampf(cooperacao, 0.0, 100.0)
	tratamento = clampf(tratamento, 0.0, 100.0)


# --- Atitudes ---

## Executa uma atitude. Devolve {"pm": chave, "tom": tom que saiu, "npc": chave, "narra": String, "anim": String,
## "escapou": bool (saiu mais duro que o escolhido), "cedeu": bool, "evento": ""|"fuga"|"luta"|"saque", "estresse": float}
func agir(acao: String, arg: String = "") -> Dictionary:
	var r := {"pm": acao, "tom": tom, "npc": "", "narra": "", "anim": "", "escapou": false, "cedeu": true, "evento": "", "estresse": 0.0}
	passos += CUSTO.get(acao, 1)
	if not verbalizou and acao in EXIGENCIAS:
		verbalizou = true
		_excesso("sem_verbalizar", "leve")
		tensao += 10.0
		tratamento -= 8.0
	if acao in EXIGENCIAS or acao in ["radio", "pergunta"]:
		_cobrar_motivo(r)
	var gatilho := 1.0
	match acao:
		"hesitar":
			gatilho = 1.3
		"verbalizar", "tom":
			if arg != "":
				tom = arg
			r.tom = _tom_que_sai(r)
			_aplicar_tom(r.tom, 1.0)
			if acao == "tom":
				r.npc = "reage_" + r.tom
			elif contido or no_carro:
				r.npc = "janela" if no_carro else ""
			else:
				r.npc = "parou"
			verbalizou = true
			gatilho = 0.3 if r.tom == "calmo" else 1.0
		"posicionar":
			if _pedir(acao, r, 0.12):
				posicionado = true
				r.npc = "posiciona_ok"
				r.anim = "maos_cabeca"
				if not suspeita_fundada():
					tratamento -= 6.0
					paciencia -= 5.0
		"documento":
			if _pedir(acao, r, 0.08):
				_identificar(r)
		"doc_carro":
			if _pedir(acao, r, 0.08):
				_documento_do_carro(r)
		"descer":
			if _pedir(acao, r, 0.05):
				no_carro = false
				r.npc = "descer_ok"
			gatilho = 1.4
		"pergunta":
			_perguntar(arg, r)
			gatilho = 0.8
		"justificar":
			_justificar(arg, r)
			gatilho = 0.3
		"busca":
			gatilho = 2.2
			if _pedir(acao, r, 0.15):
				r.npc = "busca_ok"
				r.anim = "revistado"
		"busca_carro":
			gatilho = 1.6
			if _pedir(acao, r, 0.1):
				r.npc = "busca_carro"
	_limitar()
	r.evento = _reacao(gatilho)
	if r.evento == "" and r.npc == "" and passos > 12 and passos % 3 == 0 and not contido:
		r.npc = "demora"
	return r


## O tom escolhido nem sempre é o que sai: estresse alto e provocação encurtam a paciência do policial.
func _tom_que_sai(r: Dictionary) -> String:
	var chance: float = amb.get("descontrole", 0.0)
	if temperamento() in ["folgado", "agressivo"] and cooperacao < 45.0:
		chance += 0.10 * maxf(0.0, 1.2 - float(amb.get("controle", 1.0)))
	if tom != "duro" and rng.randf() < chance:
		r.escapou = true
		return "firme" if tom == "calmo" else "duro"
	return tom


func _aplicar_tom(t: String, medida: float) -> void:
	var e: Array = EFEITO_TOM[t][temperamento()]
	var bebida := embriaguez()
	var ganho := float(amb.get("comunicacao", 1.0)) * (1.0 - bebida * 0.5)
	var irrita := 1.0 + bebida * 0.4
	var ajuda: float = e[0]
	# Repetir a mesma conversa rende cada vez menos.
	cooperacao += ajuda * medida * (ganho if ajuda > 0.0 else irrita)
	tensao += e[1] * medida * (ganho if e[1] < 0 else irrita)
	paciencia += e[2] * medida * irrita
	tratamento += e[3] * medida
	if t == "duro":
		_duros += 1
		# Um grito pode passar; virar o jeito da conversa inteira dificilmente passa.
		if (cooperacao >= 50.0 or temperamento() == "assustado") and rng.randf() < 0.3:
			_excesso("grito", "leve")
		if _duros >= 4 and provas.crime.is_empty() and rng.randf() < 0.14:
			_excesso("humilhacao", "media")


## Ordem que a pessoa pode cumprir ou enrolar. Insistir sempre avança: ninguém fica preso num "não".
func _pedir(acao: String, r: Dictionary, dificuldade: float) -> bool:
	r.tom = _tom_que_sai(r)
	_aplicar_tom(r.tom, 0.35)
	if contido:
		return true
	var vezes: int = _recusas.get(acao, 0)
	var forca: float = {"calmo": 0.0, "firme": 0.12, "duro": 0.24}[r.tom]
	if temperamento() == "folgado" and r.tom == "calmo":
		forca -= 0.16
	var chance := 0.28 + cooperacao * 0.0075 + forca + vezes * 0.14 - dificuldade
	if motivo_dito != "" and motivo_dito != "rotina":
		chance += 0.08
	if rng.randf() < clampf(chance, 0.08, 0.98):
		return true
	_recusas[acao] = vezes + 1
	paciencia -= 3.0
	cooperacao += 4.0
	r.cedeu = false
	r.npc = "embriagado" if embriaguez() > 0.6 and rng.randf() < 0.5 else "enrola"
	r.anim = "bracos_cruzados" if temperamento() == "folgado" else "gesticular"
	# Ser enrolado cansa mais quem tem pouco controle emocional.
	r.estresse = 1.6 * maxf(0.2, 1.4 - float(amb.get("controle", 1.0)))
	if vezes + 1 >= 3:
		juntar_fato("recusou_ordem")
		if not provas.infracao.has("desobediência"):
			provas.infracao.append("desobediência")
	return false


func _cobrar_motivo(r: Dictionary) -> void:
	if motivo_dito != "" or contido:
		return
	paciencia -= 3.0
	if not parada_justificada():
		paciencia -= 3.0
		tratamento -= 4.0
	if passos >= 5 and not _protestou:
		_protestou = true
		cooperacao -= 6.0
		r.narra = "Quer saber por que foi parado." if ficha.get("genero", "m") == "m" else "Quer saber por que foi parada."


func _identificar(r: Dictionary) -> void:
	r.anim = "entregar_documento"
	if str(ficha.get("documento", "")) != "":
		identificacao = "documento"
		r.npc = "doc_entrega"
	else:
		r.npc = "doc_sem"
		identificacao = "nome_falso" if ficha.get("procurado", false) and rng.randf() < 0.7 else "nome"
	if not carro.is_empty() and not cnh_em_dia():
		_observar("sem_cnh")
		_infracao("dirigir sem habilitação")
		medidas_por("multa")
		medidas_por("recolhido")
		r.npc = "cnh_nao_tem"
	if embriaguez() > 0.35:
		_sentir_bebida()


func cnh_em_dia() -> bool:
	return ficha.get("cnh", Fatos.sorte(ficha, "cnh") > 0.06)


func _documento_do_carro(r: Dictionary) -> void:
	r.anim = "entregar_documento"
	match str(carro.get("situacao", "regular")):
		"roubado", "furtado":
			r.npc = "crlv_nao_e_meu"
			juntar_fato("resposta_nao_bate")
		"licenciamento_vencido":
			r.npc = "crlv_vencido"
			_provar_licenciamento()
		_:
			r.npc = "crlv_ok"


func _provar_licenciamento() -> void:
	_observar("documento_vencido")
	_infracao("licenciamento vencido")
	medidas_por("multa")
	medidas_por("recolhido")


func _provar_roubo() -> void:
	_observar("roubado")
	provas.crime.append("veículo produto de crime")
	medidas_por("recolhido")


func medidas_por(m: String) -> void:
	if not medidas.has(m):
		medidas.append(m)


func _infracao(texto: String) -> void:
	if not provas.infracao.has(texto):
		provas.infracao.append(texto)


func _observar(o: String) -> void:
	if not observado.has(o):
		observado.append(o)


func _sentir_bebida() -> void:
	_observar("halito")
	if embriaguez() > 0.6:
		_observar("fala_enrolada")
	# Na blitz quem mede e enquadra é a operação, com o bafômetro.
	if not carro.is_empty() and not amb.get("blitz", false):
		_infracao("sinais de embriaguez ao volante")
		medidas_por("multa")
		medidas_por("cnh_retida")
		medidas_por("recolhido")


func _perguntar(assunto: String, r: Dictionary) -> void:
	r.pm = assunto
	r.tom = _tom_que_sai(r)
	_aplicar_tom(r.tom, 0.45)
	var vezes: int = _perguntas.get(assunto, 0)
	_perguntas[assunto] = vezes + 1
	if vezes > 0:
		paciencia -= 6.0
	if embriaguez() > 0.35:
		_sentir_bebida()
	var culpa := _culpa()
	var esconde := culpa > 0.3
	# Quem é tratado com calma e confia acaba contando; quem é acuado se fecha.
	var abre := clampf((cooperacao - 58.0) / 60.0, 0.0, 0.6) * (1.3 if r.tom == "calmo" else 0.7) * float(amb.get("comunicacao", 1.0))
	match assunto:
		"destino":
			r.npc = "evasiva" if esconde and rng.randf() < 0.75 else "destino"
		"ilicito":
			if _leva_algo() and rng.randf() < abre:
				r.npc = "confessa"
				juntar_fato("admitiu")
			else:
				r.npc = "ilicito_nega"
		"passagem":
			r.npc = "passagem_nao"
			if not ficha.get("antecedentes", []).is_empty() and (not esconde or rng.randf() < 0.4):
				r.npc = "passagem_sim"
				r.narra = "Passagem antiga não é motivo para revistar."
		"fato":
			r.npc = "explica"
			if not esconde:
				esclarecido = true
				r.narra = "A explicação faz sentido."
			else:
				r.npc = "evasiva" if rng.randf() < 0.5 else "explica"
	if embriaguez() > 0.6 and r.npc != "confessa" and rng.randf() < 0.6:
		r.npc = "embriagado"
	elif esconde and r.npc != "confessa" and not tem_fato("resposta_nao_bate"):
		var nota := (0.42 if r.npc == "evasiva" else 0.2) * float(amb.get("percepcao", 1.0))
		if rng.randf() < nota:
			juntar_fato("resposta_nao_bate")
			r.narra = "A história não fecha: mudou o detalhe no meio da frase."
	if r.npc == "evasiva":
		r.anim = "nervoso"


func _leva_algo() -> bool:
	return Fatos.pior(Fatos.achados_pessoa(ficha)) != "nenhuma"


## arg: id de um fato observado, "fiscalizacao" ou "rotina".
func _justificar(arg: String, r: Dictionary) -> void:
	r.tom = _tom_que_sai(r)
	motivo_dito = arg
	if arg == "rotina":
		r.pm = "rotina"
		r.npc = "motivo_protesta"
		cooperacao -= 6.0
		paciencia -= 6.0
		tratamento -= 6.0
		return
	if arg == "fiscalizacao":
		r.pm = "fiscalizacao"
	_aplicar_tom(r.tom, 0.4)
	r.npc = "motivo_aceita"
	cooperacao += 9.0
	tensao -= 7.0
	paciencia += 10.0
	tratamento += 10.0


## Depois de uma busca que não foi interrompida.
func revistar() -> Array[Dictionary]:
	revistado = true
	if ficha.get("genero", "m") == "f":
		passos += 2
	if not suspeita_fundada():
		_excesso("busca_sem_suspeita", "media")
		tratamento -= 18.0
		paciencia -= 14.0
	var novos := Fatos.achados_pessoa(ficha)
	_somar_achados(novos)
	if Fatos.pior(novos) == "nenhuma":
		tensao -= 8.0
	_limitar()
	return novos


func revistar_carro() -> Array[Dictionary]:
	carro_revistado = true
	if not suspeita_fundada():
		_excesso("busca_sem_suspeita", "media")
		tratamento -= 14.0
		paciencia -= 12.0
	var novos := Fatos.achados_veiculo(carro)
	_somar_achados(novos)
	_limitar()
	return novos


func _somar_achados(novos: Array[Dictionary]) -> void:
	for a in novos:
		if achados.any(func(x: Dictionary) -> bool: return x.nome == a.nome):
			continue
		achados.append(a)
		if a.gravidade == "crime":
			provas.crime.append(a.nome)
		elif a.gravidade == "infracao":
			_infracao(a.nome)


## Olhar placa, lacre e chassi com atenção. Devolve o que se pode dizer do que viu.
func conferir_sinais() -> String:
	passos += 1
	paciencia -= 3.0
	if not carro.get("adulterado", false):
		_limitar()
		return "Placa, lacre e chassi batem."
	if rng.randf() < 0.55 * float(amb.get("percepcao", 1.0)) + 0.2 * _perguntas.get("sinais", 0):
		juntar_fato("adulteracao")
		_observar("adulterado")
		if not provas.crime.has("identificação adulterada"):
			provas.crime.append("identificação adulterada")
		medidas_por("recolhido")
		return "O número do chassi foi regravado e o lacre da placa não é original."
	_perguntas["sinais"] = _perguntas.get("sinais", 0) + 1
	return "Nada que salte aos olhos. O chassi está sujo, difícil de ler."


func resultado_placa(consulta: Dictionary) -> String:
	passos += CUSTO.placa
	var f := Fatos.fato_da_consulta(consulta)
	if f.is_empty():
		return ""
	juntar_fato(f.id)
	if f.id == "placa_irregular":
		if not provas.crime.has("veículo produto de crime"):
			_provar_roubo()
		tensao += 22.0
		_limitar()
		return _reacao(2.2)
	_provar_licenciamento()
	return ""


## Resposta do COPOM sobre a pessoa. Devolve a reação do abordado ao ouvir.
func resultado_consulta(consulta: Dictionary) -> Dictionary:
	passos += CUSTO.radio
	consultado = true
	var r := {"npc": "espera_radio", "narra": "", "evento": ""}
	if not consulta.get("encontrado", true):
		juntar_fato("resposta_nao_bate")
		consultado = false # o nome não serve: dá para insistir no documento
		identificacao = ""
		r.npc = "nome_falso"
		r.narra = "O nome não existe no cadastro."
		tensao += 14.0
		_limitar()
		r.evento = _reacao(1.8)
	elif consulta.get("procurado", false):
		provas.crime.append("mandado de prisão")
		r.npc = "procurado"
		tensao += 26.0
		_limitar()
		r.evento = _reacao(2.5)
	elif not consulta.get("antecedentes", []).is_empty():
		r.narra = "Tem passagem antiga, nada em aberto."
	else:
		r.narra = "Nada consta."
	paciencia -= 4.0
	_limitar()
	return r


## Rendido depois de correr, lutar ou apontar arma.
func conter(como: String) -> void:
	contido = true
	posicionado = true
	no_carro = false
	tensao = minf(tensao, 55.0)
	if como == "fuga":
		juntar_fato("tentou_fugir")
		_infracao("desobediência")
	else:
		provas.crime.append("resistência" if como == "luta" else "ameaça com arma")
	recolher_arma()


## Quis fugir de carro, ficou sem saída e se entregou. Continua ao volante.
func desistir_da_fuga() -> void:
	contido = true
	tensao = minf(tensao, 55.0)
	juntar_fato("fuga_carro")
	_infracao("desobediência")


## Arma largada no chão é recolhida na hora, sem depender de busca.
func recolher_arma() -> void:
	if ficha.get("arma_largada", "") != "":
		_somar_achados(Fatos.achados_pessoa(ficha).filter(func(a: Dictionary) -> bool: return a.id == ficha.arma_largada))


## O Combate já puniu este excesso; aqui ele só entra no relatório.
func excesso_na_luta() -> void:
	_excesso("forca_demais", "grave")
	for e in excessos:
		if e.tipo == "forca_demais":
			e.ja_punido = true


# --- Reação ---

func _reacao(gatilho: float) -> String:
	if contido:
		return ""
	var medo := maxf(0.0, (tensao - 50.0) / 50.0)
	var seguro := 1.0 / (1.0 + 0.35 * float(amb.get("colegas", 0)))
	var t := temperamento()
	var culpa := _culpa()
	var armado: bool = ficha.get("armado", "") != "" and not revistado
	if armado and gatilho >= 1.4:
		var saca: float = (0.02 + 0.16 * medo) * PENDOR_ARMA[t] * gatilho * 0.5 * seguro * (0.25 if posicionado else 1.0)
		if not no_carro and rng.randf() < saca:
			return "saque"
	var foge: float = culpa * (0.008 + 0.13 * medo) * PENDOR_FUGA[t] * gatilho
	if culpa < 0.2 and tensao > 92.0 and t == "assustado":
		foge = 0.03
	foge *= seguro * (0.35 if posicionado else 1.0) * (1.0 - 0.5 * embriaguez())
	if rng.randf() < foge:
		return "fuga"
	var briga: float = 0.0
	if paciencia < 25.0:
		briga += (25.0 - paciencia) / 25.0 * 0.12
	if gatilho >= 2.5:
		briga += (0.03 + 0.12 * medo)
	briga *= PENDOR_BRIGA[t] * (1.0 + 0.8 * embriaguez()) * seguro * (0.5 if posicionado else 1.0) * (0.3 if no_carro else 1.0)
	if rng.randf() < briga:
		return "luta"
	return ""


func reacao_a_prisao() -> String:
	tensao += 16.0
	_limitar()
	return _reacao(3.0)


## O que se vê no corpo da pessoa: {"chave": postura em falas.json, "anim": animação}. Medo e culpa se parecem de propósito.
func postura() -> Dictionary:
	if contido:
		return {"chave": "contido", "anim": "maos_cabeca"}
	var parada := "maos_cabeca" if posicionado else ""
	if paciencia < 25.0 and temperamento() != "assustado":
		return {"chave": "irritado", "anim": parada if parada != "" else "gesticular"}
	if tensao > 76.0:
		return {"chave": "pronto_para_correr", "anim": parada if parada != "" else "nervoso"}
	if embriaguez() > 0.6:
		return {"chave": "embriagado", "anim": parada}
	if tensao > 52.0:
		return {"chave": "tenso", "anim": parada if parada != "" else "nervoso"}
	if temperamento() == "folgado" and cooperacao < 55.0:
		return {"chave": "folgado", "anim": parada if parada != "" else "bracos_cruzados"}
	if cooperacao < 38.0:
		return {"chave": "fechado", "anim": parada if parada != "" else "bracos_cruzados"}
	if cooperacao > 68.0:
		return {"chave": "colaborando", "anim": parada}
	return {"chave": "neutro", "anim": parada}


# --- Fechamento ---

## O que as provas reunidas sustentam: "liberado", "autuado" ou "detido".
func cabivel() -> String:
	if not provas.crime.is_empty():
		return "detido"
	return "autuado" if not provas.infracao.is_empty() else "liberado"


## Suspeita forte que ninguém verificou: liberar assim é omissão.
func suspeita_em_aberto() -> bool:
	return soma_fatos() >= 3 and not revistado and not consultado and not esclarecido


## decisao: "liberado" | "mandado_embora" | "autuado" | "detido" | "fugiu" | "luta". Fecha e devolve o resultado do contrato.
func encerrar(decisao: String) -> Dictionary:
	var final := "liberado" if decisao == "mandado_embora" else decisao
	var cabe := cabivel()
	if decisao == "liberado":
		_aplicar_tom(tom, 0.5)
		tratamento += 12.0 if tom == "calmo" else (4.0 if tom == "firme" else 0.0)
	elif decisao == "mandado_embora":
		tratamento -= 8.0
	if final in ["liberado", "autuado", "detido"]:
		_fechar_excessos(final, cabe)
	var ordem := {"liberado": 0, "autuado": 1, "detido": 2}
	var avaliacao := "correta"
	var explicacao := ""
	if final in ["fugiu", "luta"]:
		explicacao = "A pessoa fugiu." if final == "fugiu" else "A abordagem terminou em confronto."
	elif ordem[final] > ordem[cabe]:
		avaliacao = "exagerada"
		explicacao = "Não havia crime que sustentasse a detenção." if final == "detido" else "Não havia infração a registrar."
	elif ordem[final] < ordem[cabe]:
		avaliacao = "omissa"
		explicacao = "Havia motivo para agir: %s." % ", ".join(provas.crime if cabe == "detido" else provas.infracao)
	elif final == "liberado" and suspeita_em_aberto():
		avaliacao = "omissa"
		explicacao = "A suspeita era forte e ficou sem verificar."
	else:
		explicacao = "A decisão acompanhou o que foi apurado."
	_limitar()
	var queixa := 0.0
	if final != "fugiu":
		queixa = ((48.0 - tratamento) / 90.0 + peso_excessos() * 0.09) * PENDOR_QUEIXA[temperamento()]
		if cabe == "detido":
			queixa *= 0.35
	var reclamou := rng.randf() < clampf(queixa, 0.0, 0.92)
	return {"decisao": final, "correto": avaliacao == "correta" and peso_excessos() < 3,
		"excessos": excessos.size(), "achados": achados.duplicate(true), "excessos_lista": excessos.duplicate(true),
		"avaliacao": avaliacao, "explicacao": explicacao, "reclamacao": reclamou, "tratamento": roundi(tratamento),
		"motivo": _texto_motivo(), "observado": observado.duplicate(), "passos": passos,
		"provas": provas.crime + provas.infracao, "medidas": medidas.duplicate()}


func _fechar_excessos(final: String, cabe: String) -> void:
	if not parada_justificada():
		_excesso("sem_motivo", "media")
	elif motivo_dito in ["", "rotina"] and not contido and not amb.get("blitz", false):
		_excesso("motivo_nao_explicado", "leve")
	if final == "liberado" and cabe == "liberado":
		if passos > 24:
			_excesso("demora", "media")
		elif passos > 17:
			_excesso("demora", "leve")
	if final == "detido" and cabe != "detido":
		_excesso("detencao_indevida", "grave" if cabe == "liberado" else "media")
		if not contido:
			_excesso("forca_demais", "media")
		tratamento -= 35.0
	elif final == "autuado" and cabe == "liberado":
		_excesso("autuacao_indevida", "media")
		tratamento -= 20.0


func _texto_motivo() -> String:
	for f in fatos:
		if f.id == motivo_dito:
			return f.texto
	if amb.get("blitz", false):
		return "Fiscalização de trânsito"
	return fatos[0].texto if not fatos.is_empty() else "Sem motivo registrado"
