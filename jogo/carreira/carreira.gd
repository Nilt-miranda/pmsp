extends Node
## CONTRATO do agente `carreira`: pontos, funções, disciplina, reputação por bairro, relações, ameaça/suborno.
##
## Quem faz o quê: disciplina.gd (ouvida, sanção, detenção, Corregedoria), rua.gd (ameaça e suborno), padaria.gd e bar.gd.
## Dividido com os outros: `combate` pune por força, `quartel` por falta e atraso, `ocorrencias` por BO, `operacoes` na blitz.
## Aqui se pontua ocorrência encerrada, abordagem fora de blitz e o rádio do turno.
## punir() já tira pontos e abre comunicação; a sanção sai depois, em Eventos.punicao_aplicada, com
## {gravidade, motivo, sancao, dias, ate}.

const Disciplina := preload("res://carreira/disciplina.gd")
const Rua := preload("res://carreira/rua.gd")
const Padaria := preload("res://carreira/padaria.gd")
const Bar := preload("res://carreira/bar.gd")
const Aba := preload("res://carreira/aba_carreira.gd")

const DADOS := "res://carreira/dados/carreira.json"
const FUNCOES := ["P3", "P2", "motorista", "encarregado", "rocam"]
const BAIRROS := ["vila_aurora", "centro", "jardim_palmeiras", "vila_operaria"]
const DIA := 1440
const TENENTE := "Ten Castilho"
const LIMITE_HISTORICO := 200

var pontos := 100
var funcao := "P3"
var ocorrencias_atendidas := 0
## 0–100 por bairro: quanto o policial está "marcado" (exposto) ali.
var exposicao := {}
## −100 a 100 por bairro: respeito da comunidade.
var reputacao := {}
## −100 a 100 por pessoa conhecida: "joaquim", "tonhao", "colega_<id>", "amigo_<id>".
var relacoes := {}
## Minuto total até quando não pode trabalhar (detenção ou afastamento). 0 = livre.
var detido_ate := 0
## "", "detido" (no batalhão) ou "afastado" (em casa).
var situacao := ""
var cursos := {"fuzil": false, "rocam": false}
var curso_livre_em := {} ## id -> minuto em que pode tentar de novo
## {quando, tipo: "pontos"|"disciplina"|"funcao"|"curso"|"rua"|"operacao", texto, pontos}
var historico: Array = []

## Conversas que começam sozinhas (sargento, Corregedoria, ameaça, suborno, reconhecido no bar).
## Desligado em teste e foto para não atropelar o menu dos outros; o meu teste liga.
var automatico := true
## Muda a cada partida: quem volta de um await confere com vale(g).
var geracao := 0

var disciplina: Disciplina
var rua: Rua
var padaria: Padaria
var bar: Bar

var _soma_notas := 0.0
var _abordagens_turno := 0
var _ocupado := false


func _ready() -> void:
	disciplina = Disciplina.new()
	rua = Rua.new()
	padaria = Padaria.new()
	bar = Bar.new()
	for n: Node in [disciplina, rua, padaria, bar]:
		add_child(n)
	automatico = not Interface.em_teste
	_zerar()
	Relogio.minuto_passou.connect(_ao_minuto)
	Relogio.hora_passou.connect(_ao_hora)
	Relogio.dia_passou.connect(_ao_dia)
	Eventos.jogo_iniciado.connect(func(_novo: bool) -> void:
		geracao += 1
		_ocupado = false)
	Eventos.ocorrencia_encerrada.connect(_ao_encerrar_ocorrencia)
	Eventos.abordagem_encerrada.connect(_ao_encerrar_abordagem)
	Eventos.operacao_encerrada.connect(_ao_encerrar_operacao)
	Eventos.servico_iniciado.connect(_ao_iniciar_servico)
	Eventos.servico_encerrado.connect(_ao_encerrar_servico)
	Eventos.interior_entrou.connect(_ao_entrar)
	Eventos.interior_saiu.connect(_ao_sair)
	Eventos.veiculo_entrou.connect(_ao_embarcar)
	Interface.registrar_aba_ficha("carreira", "Carreira", func() -> Control: return Aba.new())


func dados() -> Dictionary:
	return Dados.ler(DADOS)


## A partida ainda é a mesma depois de um await?
func vale(g: int) -> bool:
	return g == geracao and Jogo.estado in [Jogo.Estado.JOGANDO, Jogo.Estado.PAUSADO] and is_instance_valid(Jogo.jogador)


# ---------- Pontos ----------

func pontuar(delta: int, motivo: String) -> void:
	if delta == 0:
		return
	pontos = maxi(0, pontos + delta)
	registrar("pontos", motivo, delta)
	Eventos.pontos_mudaram.emit(delta, motivo, pontos)


func registrar(tipo: String, texto: String, valor: int = 0) -> void:
	historico.append({"quando": Relogio.minutos, "tipo": tipo, "texto": texto, "pontos": valor})
	if historico.size() > LIMITE_HISTORICO:
		historico = historico.slice(-LIMITE_HISTORICO)


## gravidade: "leve","media","grave","gravissima". Ex.: punir("grave", "Abuso de autoridade").
## Tira pontos na hora e abre comunicação; o jogador se defende no batalhão, fora do serviço.
func punir(gravidade: String, motivo: String) -> void:
	if not dados().punicoes.has(gravidade):
		push_error("Carreira.punir: gravidade desconhecida: " + gravidade)
		return
	motivo = motivo.strip_edges().trim_suffix(".") # entra no meio de frases do sargento e da ficha
	if disciplina.comunicar(gravidade, motivo):
		pontuar(-int(dados().punicoes[gravidade]), motivo)
		if gravidade != "gravissima":
			Interface.notificar("Comunicação disciplinar: %s." % motivo, "ruim")


# ---------- Funções e cursos ----------

func _posto() -> int:
	return FUNCOES.find(funcao)


func media_notas() -> float:
	return _soma_notas / ocorrencias_atendidas if ocorrencias_atendidas > 0 else 0.0


## Motorista em diante.
func pode_dirigir_viatura() -> bool:
	return _posto() >= 2


func pode_fuzil() -> bool:
	return cursos.fuzil and pontos >= 300


func pode_rocam() -> bool:
	return cursos.rocam and pontos >= 600 and _posto() >= 3


## Bebida: vale para carro próprio e viatura.
func pode_dirigir() -> bool:
	return bar.pode_dirigir()


## {"id", "faltas": [texto]}; {} quando já está no topo. ROCAM é por curso e pedido, não por promoção.
func proxima_funcao() -> Dictionary:
	if _posto() >= 3:
		return {}
	var id: String = FUNCOES[_posto() + 1]
	var r: Dictionary = dados().funcoes[id]
	var faltas: Array[String] = []
	var precisa := ocorrencias_exigidas(id)
	if ocorrencias_atendidas < precisa:
		var n := precisa - ocorrencias_atendidas
		faltas.append("%d ocorrência%s" % [n, "" if n == 1 else "s"])
	if pontos < int(r.pontos):
		faltas.append("%d pontos" % (int(r.pontos) - pontos))
	if float(r.media) > media_notas():
		faltas.append("trabalho melhor nas ocorrências")
	if r.has("dias_limpos") and disciplina.reincidencia(int(r.dias_limpos)) > 0:
		faltas.append("%d dias sem punição" % int(r.dias_limpos))
	if r.get("ficha_limpa", false) and disciplina.comportamento() == "Mau":
		faltas.append("uma ficha disciplinar melhor")
	return {"id": id, "faltas": faltas}


## Motorista: 5 ocorrências para quem trabalha bem, até 10 para quem trabalha mal.
func ocorrencias_exigidas(id: String) -> int:
	var d := dados()
	var r: Dictionary = d.funcoes[id]
	if not r.has("ocorrencias_max"):
		return int(r.ocorrencias)
	var ruim := 1.0 - clampf(inverse_lerp(d.media_ruim, d.media_boa, media_notas()), 0.0, 1.0)
	return roundi(lerpf(r.ocorrencias, r.ocorrencias_max, ruim))


func verificar_promocao() -> bool:
	var p := proxima_funcao()
	if p.is_empty() or not p.faltas.is_empty() or situacao != "":
		return false
	_mudar_funcao(p.id)
	return true


func _mudar_funcao(nova: String) -> void:
	funcao = nova
	var nome: String = dados().funcoes[nova].nome
	registrar("funcao", "Nova função: %s" % nome)
	Audio.tocar("promocao")
	Interface.notificar("Nova função: %s." % nome, "bom")
	Eventos.promovido.emit(nova)


func entrar_na_rocam() -> void:
	if pode_rocam() and funcao != "rocam":
		_mudar_funcao("rocam")


func sair_da_rocam() -> void:
	if funcao == "rocam":
		_mudar_funcao("encarregado")


## "" quando dá para fazer agora; senão, o motivo.
func falta_curso(id: String) -> String:
	var c: Dictionary = dados().cursos[id]
	if cursos[id]:
		return "Já fez."
	if _posto() < FUNCOES.find(c.funcao):
		return "Precisa ser %s." % dados().funcoes[c.funcao].nome.to_lower()
	if pontos < int(c.pontos):
		return "Faltam %d pontos." % (int(c.pontos) - pontos)
	if situacao != "":
		return "Fora do serviço por punição."
	if Relogio.minutos < int(curso_livre_em.get(id, 0)):
		return "Nova turma a partir de %s." % data_em(curso_livre_em[id])
	return ""


## Um dia inteiro no batalhão, de folga, começando de manhã. Devolve se passou.
func fazer_curso(id: String) -> bool:
	var g := geracao
	var c: Dictionary = dados().cursos[id]
	Interface.legenda("", c.abertura, 6.0)
	var certas := 0
	var perguntas: Array = c.perguntas.duplicate()
	perguntas.shuffle()
	perguntas = perguntas.slice(0, 4)
	for q: Dictionary in perguntas:
		var i: int = await Interface.escolher(c.nome, q.p, q.o.map(func(t: String) -> Dictionary: return {"texto": t}))
		if not vale(g):
			return false
		certas += int(i == int(q.c))
	await Interface.transicao(func() -> void: Relogio.avancar(int(c.horas) * 60), "%d horas de instrução" % int(c.horas))
	if not vale(g):
		return false
	Vida.mudar_energia(-20.0)
	Vida.comer("rancho", false)
	if certas < int(c.minimo):
		curso_livre_em[id] = Relogio.minutos + 5 * DIA
		registrar("curso", "%s: reprovação, %d de 4" % [c.nome, certas])
		Interface.notificar("%s: acertou %d de 4. Nova turma em cinco dias." % [c.nome, certas], "ruim")
		return false
	cursos[id] = true
	registrar("curso", "%s: aprovação, %d de 4" % [c.nome, certas])
	pontuar(int(c.pontos_curso), c.nome)
	Audio.tocar("carimbo")
	Interface.notificar("%s: aprovação." % c.nome, "bom")
	return true


## Menu "Cursos e disciplina" na sala do comando (quem chama é o `quartel`).
func abrir_comando() -> void:
	var g := geracao
	var opcoes := []
	var acoes := []
	for id: String in cursos:
		if cursos[id]:
			continue
		var c: Dictionary = dados().cursos[id]
		var trava := falta_curso(id)
		if trava == "" and Quartel.em_servico:
			trava = "Só de folga."
		elif trava == "" and not Relogio.entre(6.0, 13.0):
			trava = "A turma começa de manhã, até as 13h."
		elif trava == "" and int(Quartel.proximo_turno().inicio) < Relogio.minutos + int(c.horas) * 60:
			trava = "Seu turno começa antes de o curso acabar."
		acoes.append(id)
		opcoes.append({"texto": "Fazer o curso: %s" % c.nome, "dica": "O dia inteiro, de folga.", "bloqueada": trava})
	if not disciplina.processos.is_empty():
		acoes.append("defesa")
		opcoes.append({"texto": "Apresentar sua defesa", "dica": disciplina.processos[0].motivo, "bloqueada": "Depois do turno." if Quartel.em_servico else ""})
	if nivel_exposicao() >= 45.0 or rua.tensao > 0:
		acoes.append("protecao")
		opcoes.append({"texto": "Pedir proteção para sua rua", "bloqueada": "Já tem viatura passando lá." if Relogio.minutos < rua.protecao_ate else ""})
	if rua.aceites > 0:
		acoes.append("confessar")
		opcoes.append({"texto": "Pedir para falar com a Corregedoria", "dica": "Sobre o envelope."})
	acoes.append("")
	opcoes.append({"texto": "Voltar"})
	var i: int = await Interface.escolher(TENENTE, "“Curso, papel ou problema?”", opcoes, 0.0, true)
	if i < 0 or not vale(g):
		return
	match acoes[i]:
		"fuzil", "rocam":
			await fazer_curso(acoes[i])
		"defesa":
			await disciplina.ouvir(disciplina.processos[0], g)
		"protecao":
			rua.pedir_protecao()
		"confessar":
			rua.confessar()
			Interface.legenda("", rua.textos().suborno.cobranca.confessar, 7.0)


# ---------- Impedimento ----------

func impedir(qual: String, ate: int) -> void:
	# Detenção vale mais que afastamento: é a que prende no batalhão.
	if situacao != "detido" or qual == "detido":
		situacao = qual
	detido_ate = maxi(detido_ate, ate)


func liberar() -> void:
	situacao = ""
	detido_ate = 0


func pode_trabalhar() -> bool:
	return situacao == ""


# ---------- Relações e bairros ----------

func mudar_relacao(quem: String, delta: float) -> void:
	relacoes[quem] = clampf(relacoes.get(quem, 0.0) + delta, -100.0, 100.0)


func relacao(quem: String) -> float:
	return relacoes.get(quem, 0.0)


func mudar_reputacao(bairro: String, delta: float) -> void:
	if not reputacao.has(bairro):
		return
	reputacao[bairro] = clampf(reputacao[bairro] + delta, -100.0, 100.0)
	Eventos.reputacao_mudou.emit(bairro, reputacao[bairro])


func mudar_exposicao(bairro: String, delta: float) -> void:
	if exposicao.has(bairro):
		exposicao[bairro] = clampf(exposicao[bairro] + delta, 0.0, 100.0)


func mudar_exposicao_geral(delta: float) -> void:
	for b: String in exposicao:
		mudar_exposicao(b, delta)


func nivel_exposicao() -> float:
	return exposicao.values().max()


# ---------- O que acontece no jogo ----------

func _ao_encerrar_ocorrencia(oc: Dictionary, r: Dictionary) -> void:
	if oc.is_empty() or oc.get("tipo", "") == "conducao" or r.get("abandonada", false):
		return
	var nota := clampf(float(r.get("nota", 0)), 0.0, 100.0)
	var bairro: String = oc.get("bairro", "")
	ocorrencias_atendidas += 1
	_soma_notas += nota
	pontuar(pontos_da_nota(nota, r.get("exito", false)), oc.get("natureza", "Ocorrência"))
	mudar_reputacao(bairro, (nota - 50.0) / 15.0 - 2.0 * float(r.get("itens", {}).get("excessos", 0)))
	mudar_exposicao(bairro, 1.0 + 4.0 * mini(int(r.get("detidos", 0)), 3))


static func pontos_da_nota(nota: float, exito: bool) -> int:
	return roundi((nota - 45.0) / 4.5) + (3 if exito else 0)


func _ao_encerrar_abordagem(_alvo: Node3D, r: Dictionary) -> void:
	var bairro: String = r.get("bairro", "")
	var lista: Array = r.get("excessos_lista", [])
	if r.has("tratamento"):
		mudar_reputacao(bairro, (float(r.tratamento) - 50.0) / 40.0 - lista.size())
	if r.get("decisao", "") in ["detido", "luta"] and Ocorrencias.ativa.is_empty():
		mudar_exposicao(bairro, 3.0)
	if r.get("blitz", false) or r.get("a_paisana", false) and lista.is_empty():
		return
	var pior := ""
	var motivo := ""
	for e: Dictionary in lista:
		if e.get("ja_punido", false): # o `combate` já cobrou
			continue
		if pior == "" or disciplina.PESO[e.gravidade] > disciplina.PESO[pior]:
			pior = e.gravidade
			motivo = e.texto
	if pior in ["media", "grave"] or pior == "leve" and (r.get("reclamacao", false) or lista.size() >= 3):
		punir(pior, motivo)
	elif pior == "leve":
		pontuar(-3 * lista.size(), motivo)
	elif not lista.is_empty():
		registrar("disciplina", lista[0].texto)
	elif r.get("avaliacao", "") == "omissa":
		pontuar(-4, "Abordagem com omissão")
	elif r.get("correto", false) and Quartel.em_servico and _abordagens_turno < 4:
		_abordagens_turno += 1
		pontuar(2, "Abordagem bem conduzida")


func _ao_encerrar_operacao(tipo: String, resumo: Dictionary) -> void:
	registrar("operacao", "%s: %d %s" % ["Blitz" if tipo == "blitz" else "ROCAM", int(resumo.get("nota", 0)), "de nota"])


func _ao_iniciar_servico(_turno: Dictionary) -> void:
	_abordagens_turno = 0
	bar.ao_iniciar_servico()


func _ao_encerrar_servico(_resumo: Dictionary) -> void:
	if Copom.has_method("resumo_turno"):
		var r: Dictionary = Copom.call("resumo_turno")
		if int(r.get("contatos", 0)) > 0:
			pontuar(clampi(roundi((float(r.nota) - 60.0) / 6.0), -8, 6), "Comunicação no rádio")
	verificar_promocao()


func _ao_embarcar(v: Node3D) -> void:
	if pode_dirigir():
		return
	await get_tree().process_frame
	var j := Jogo.jogador
	if is_instance_valid(v) and is_instance_valid(j) and j.veiculo == v and j.assento == "motorista":
		v.sair(j)
		Interface.notificar(bar.textos().nao_dirige, "ruim")


func _ao_entrar(id: String) -> void:
	if id == "padaria":
		padaria.ao_entrar()
	elif id == "bar":
		bar.ao_entrar()
	if automatico and not _ocupado:
		_conduzir(func(g: int) -> void: await rua.ao_entrar(id, g))


func _ao_sair(id: String) -> void:
	if id == "padaria":
		padaria.ao_sair()
	if automatico and not _ocupado:
		_conduzir(func(g: int) -> void: await rua.ao_sair(id, g))


func _ao_minuto(_m: int) -> void:
	bar.minuto()
	if Jogo.estado != Jogo.Estado.JOGANDO:
		return
	if situacao == "afastado" and Relogio.minutos >= detido_ate and disciplina.apuracoes.is_empty():
		liberar()
	if automatico and not _ocupado and Jogo.controle_livre() and Ocorrencias.ativa.is_empty():
		_conduzir(tratar)


## Uma conversa por vez. Devolver o controle fica por conta de quem abriu.
func _conduzir(acao: Callable) -> void:
	_ocupado = true
	var g := geracao
	await acao.call(g)
	if g == geracao:
		_ocupado = false


## O que está esperando o jogador, do mais sério para o mais leve.
func tratar(g: int) -> void:
	if situacao == "detido":
		await disciplina.cumprir(g)
		return
	if await disciplina.tratar(g):
		return
	if Quartel.em_servico:
		return
	if await bar.tratar(g):
		return
	await rua.tratar(g)


func _ao_hora(_h: int) -> void:
	if Jogo.estado != Jogo.Estado.JOGANDO:
		return
	disciplina.vencer_prazos()
	if Jogo.estado != Jogo.Estado.JOGANDO:
		return
	padaria.hora()
	if automatico and situacao != "detido":
		rua.hora()


func _ao_dia(_d: int) -> void:
	if Jogo.estado != Jogo.Estado.JOGANDO:
		return
	mudar_exposicao_geral(-float(dados().queda_exposicao_dia))
	for b: String in reputacao:
		reputacao[b] = move_toward(reputacao[b], 0.0, float(dados().queda_reputacao_dia))
	rua.dia()


# ---------- Palavras ----------

## Faixa de texto: lista de [limite, texto]; vale a primeira em que valor < limite.
static func palavra(faixas: Array, valor: float) -> String:
	for f: Array in faixas:
		if valor < float(f[0]):
			return f[1]
	return faixas.back()[1]


## 1234.5 -> "R$ 1.234,50"; valor redondo sai sem centavos.
static func reais(valor: float) -> String:
	var centavos := roundi(absf(valor) * 100.0)
	var inteiro := str(centavos / 100)
	for i in range(inteiro.length() - 3, 0, -3):
		inteiro = inteiro.insert(i, ".")
	return "%sR$ %s%s" % ["-" if valor < 0.0 and centavos > 0 else "", inteiro, ",%02d" % (centavos % 100) if centavos % 100 != 0 else ""]


## O JSON do save devolve todo número como float.
static func com_inteiros(lista: Array, chaves: Array) -> Array:
	for d: Dictionary in lista:
		for c: String in chaves:
			if d.has(c):
				d[c] = int(d[c])
	return lista


static func data_em(minuto: int) -> String:
	var d := Time.get_datetime_dict_from_unix_time(Relogio.INICIO_UNIX + minuto * 60)
	return "%02d/%02d %02d:%02d" % [d.day, d.month, d.hour, d.minute]


# ---------- Partida ----------

func _zerar() -> void:
	geracao += 1
	_ocupado = false
	pontos = 100
	funcao = "P3"
	ocorrencias_atendidas = 0
	exposicao = {}
	reputacao = {}
	for b: String in BAIRROS:
		exposicao[b] = 0.0
		reputacao[b] = 0.0
	relacoes = {}
	detido_ate = 0
	situacao = ""
	cursos = {"fuzil": false, "rocam": false}
	curso_livre_em = {}
	historico = []
	_soma_notas = 0.0
	_abordagens_turno = 0


func novo_jogo() -> void:
	_zerar()
	for n: Node in [disciplina, rua, padaria, bar]:
		n.novo_jogo()


func exportar() -> Dictionary:
	return {"pontos": pontos, "funcao": funcao, "ocorrencias_atendidas": ocorrencias_atendidas, "exposicao": exposicao.duplicate(),
		"reputacao": reputacao.duplicate(), "relacoes": relacoes.duplicate(), "detido_ate": detido_ate, "situacao": situacao,
		"cursos": cursos.duplicate(), "curso_livre_em": curso_livre_em.duplicate(), "historico": historico.duplicate(true),
		"soma_notas": _soma_notas, "abordagens_turno": _abordagens_turno, "disciplina": disciplina.exportar().duplicate(true),
		"rua": rua.exportar(), "padaria": padaria.exportar().duplicate(true), "bar": bar.exportar()}


func importar(d: Dictionary) -> void:
	_zerar()
	pontos = int(d.get("pontos", 100))
	funcao = d.get("funcao", "P3")
	ocorrencias_atendidas = int(d.get("ocorrencias_atendidas", 0))
	exposicao.merge(d.get("exposicao", {}), true)
	reputacao.merge(d.get("reputacao", {}), true)
	relacoes = d.get("relacoes", {}).duplicate()
	detido_ate = int(d.get("detido_ate", 0))
	situacao = d.get("situacao", "")
	cursos.merge(d.get("cursos", {}), true)
	curso_livre_em = {}
	for id: String in d.get("curso_livre_em", {}):
		curso_livre_em[id] = int(d.curso_livre_em[id])
	historico = com_inteiros(d.get("historico", []).duplicate(true), ["quando", "pontos"])
	_soma_notas = float(d.get("soma_notas", 0.0))
	_abordagens_turno = int(d.get("abordagens_turno", 0))
	disciplina.importar(d.get("disciplina", {}).duplicate(true))
	rua.importar(d.get("rua", {}))
	padaria.importar(d.get("padaria", {}).duplicate(true))
	bar.importar(d.get("bar", {}))
