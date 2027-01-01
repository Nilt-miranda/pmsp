extends Node
## CONTRATO do agente `quartel`: escala, turno, farda, armaria, preleção, equipe da viatura.
## Aqui fica o turno do começo ao fim. Calendário em escala.gd, colegas em convivio.gd,
## pontos do interior em batalhao.gd, viatura e rua em patrulha.gd.

const Escala := preload("res://quartel/escala.gd")
const Convivio := preload("res://quartel/convivio.gd")
const Batalhao := preload("res://quartel/batalhao.gd")
const Patrulha := preload("res://quartel/patrulha.gd")
const Calendario := preload("res://quartel/calendario.gd")

const ESCALAS := {"12x36": [12, 36], "12x24": [12, 24], "12x48": [12, 48], "24x48": [24, 48]}
## A partir de quantos minutos antes do início dá para se apresentar.
const JANELA := 120
## Quem já ouviu a preleção tem mais este tempo para sair antes de contar falta.
const SOBRA_PRELECAO := 60
const FOLGA_ATRASO := 10
const VALOR_HORA_EXTRA := 34
const VALOR_BLITZ := 210
## Minutos depois do fim, sem ocorrência: aviso, punição leve e recolhimento à força.
const DEMORA_AVISO := 45
const DEMORA_PUNICAO := 100
const DEMORA_LIMITE := 240

var escala := Escala.new()
var convivio := Convivio.new()
var batalhao: Batalhao
var patrulha: Patrulha

var tipo_escala: String:
	get:
		return escala.tipo_vigente()
	set(v):
		mudar_escala(v)
var em_servico := false
## {"inicio": min totais, "fim": min totais, "posto": "patrulha"|"blitz"|"rocam", "viatura": prefixo,
##  "ponto": id da blitz, "area": bairro, ...}. Vazio fora de serviço.
var turno_atual := {}
## Colegas do turno: [{"id","nome","posto_grad","funcao","temperamento","permuta"}]
var equipe := []
## Apresentação para o próximo turno: {"inicio","chegada","prelecao","placas","atraso"} + {"turno","area"} depois da preleção.
var preparo := {}
var afastado_ate := 0
var sem_extra_ate := 0
var ultimo_resumo := {}
var entregou_na_reserva := false ## a próxima equipe comenta, uma vez
## Nó da viatura (ou moto) do turno; null fora dela.
var viatura: Node3D:
	get:
		return patrulha.viatura if patrulha and is_instance_valid(patrulha.viatura) else null

var _prox := {}
var _prox_chave := []
var _prox_visto := 0
var _ocupado := false
var _objetivo_meu := ""


func _ready() -> void:
	batalhao = Batalhao.new()
	batalhao.name = "Batalhao"
	add_child(batalhao)
	patrulha = Patrulha.new()
	patrulha.name = "Patrulha"
	add_child(patrulha)
	Relogio.minuto_passou.connect(_ao_minuto)
	Relogio.dia_passou.connect(func(_d: int) -> void: convivio.dia_passou())
	Eventos.jogo_iniciado.connect(_ao_iniciar)
	Eventos.interior_entrou.connect(_ao_entrar)
	Eventos.interior_saiu.connect(func(_id: String) -> void: atualizar_objetivo())
	Eventos.ocorrencia_encerrada.connect(_ao_encerrar_ocorrencia)
	Eventos.abordagem_encerrada.connect(_ao_encerrar_abordagem)
	Eventos.operacao_encerrada.connect(_ao_encerrar_operacao)
	Eventos.jogador_caiu.connect(func(_motivo: String) -> void: _baixa())
	Interface.registrar_app("escala", "Escala", func() -> Control: return Calendario.new(true))
	Interface.registrar_app("caderneta", "Caderneta", batalhao.criar_caderneta)


# --- Consultas do contrato --------------------------------------------------

## Próximo turno a partir de agora: {"inicio","fim","posto"} (inclui o já começado em que dá para chegar atrasado).
func proximo_turno() -> Dictionary:
	if preparo.get("prelecao", false) and Relogio.minutos <= preparo.inicio + Escala.TOLERANCIA_FALTA + SOBRA_PRELECAO:
		return preparo.turno.duplicate()
	var livre: int = maxi(afastado_ate, int(Carreira.detido_ate))
	var chave := [escala.versao, escala.ultimo_tratado, livre]
	if _prox.is_empty() or chave != _prox_chave or Relogio.minutos < _prox_visto \
			or Relogio.minutos > _prox.inicio + Escala.TOLERANCIA_FALTA:
		_prox = escala.proximo(Relogio.minutos, livre)
		_prox_chave = chave
	_prox_visto = Relogio.minutos
	var t := _prox.duplicate()
	if t.posto == "patrulha" and Carreira.funcao == "rocam" and Carreira.pode_rocam():
		t.posto = "rocam"
	return t


func esta_de_folga() -> bool:
	return not em_servico


## A patrulha pode receber ocorrência agora?
func disponivel() -> bool:
	return em_servico and turno_atual.get("posto", "") == "patrulha" and Relogio.minutos < turno_atual.fim \
		and Relogio.minutos >= turno_atual.get("pausa_ate", 0) and Operacoes.atual == ""


## Está na hora de se apresentar (até 2 h antes, até a tolerância da falta)?
func na_janela() -> bool:
	return not em_servico and Relogio.minutos >= proximo_turno().inicio - JANELA


## Função que o jogador cumpre na viatura: "P3","P2","motorista","encarregado","rocam".
func funcao_no_turno(posto: String = "patrulha") -> String:
	if posto == "rocam":
		return "rocam"
	var f: String = Carreira.funcao
	if f == "rocam":
		return "encarregado"
	if f == "motorista" and not Carreira.pode_dirigir_viatura():
		return "P2"
	return f


## Assento do jogador na viatura deste turno: "motorista","passageiro","tras_esq","tras_dir".
func assento_do_jogador() -> String:
	# Promoção no meio do turno só vale no próximo: o banco é o de quando a equipe saiu.
	return Patrulha.ASSENTO[turno_atual.get("funcao", funcao_no_turno(turno_atual.get("posto", "patrulha")))]


## NPCs da equipe em condição de agir (sentados na viatura ou a pé). npc.ficha.colega = id.
func corpos_da_equipe() -> Array:
	return patrulha.corpos_validos()


func colegas_perto(raio: float = 15.0) -> Array:
	var j := Jogo.jogador
	if j == null:
		return []
	return corpos_da_equipe().filter(func(n: Node3D) -> bool:
		return n.global_position.distance_to(j.global_position) <= raio)


## 0 = se omitem, 1 = seguram junto. Conta só quem está por perto.
func apoio_da_equipe() -> float:
	var soma := 0.0
	var perto := colegas_perto(25.0)
	for n: Node3D in perto:
		soma += clampf(remap(Convivio.relacao(n.ficha.colega), Convivio.RELACAO_RUIM, 60.0, 0.0, 1.0), 0.0, 1.0)
	return soma / perto.size() if not perto.is_empty() else 0.0


## Algum colega do turno segura a bronca de serviço e horário? (Violência ninguém acoberta.)
func colega_cobre() -> bool:
	var id := Convivio.mais_proximo(equipe)
	if id == "":
		return false
	var r := Convivio.relacao(id)
	return r >= Convivio.RELACAO_BOA or (r > 0.0 and randf() < 0.3)


## Fichas (colegas.json) de quem está de folga agora.
func colegas_de_folga() -> Array:
	return Convivio.todos().filter(func(c: Dictionary) -> bool: return Convivio.turno_de(c, Relogio.minutos) < 0)


## Manda a viatura a um lugar, se um colega estiver dirigindo (ex.: condução ao DP).
func levar_para(pos: Vector3, urgente: bool = false) -> void:
	patrulha.ir(pos, "pedido", urgente)


## Turno de verdade em andamento (com tudo que iniciar_servico preenche).
func _em_turno() -> bool:
	return em_servico and turno_atual.has("metas")


# --- Mudanças pedidas -------------------------------------------------------

## noite: null mantém o horário em que a escala cair; true começa às 19h; false às 7h.
## Devolve {"inicio", "extras_cancelados"} ou {} se não deu.
func mudar_escala(tipo: String, noite: Variant = null) -> Dictionary:
	if preparo.get("prelecao", false):
		return {}
	var r: Dictionary = escala.trocar(tipo, Relogio.minutos, noite)
	if not r.is_empty():
		refazer_preparo()
	return r


## O próximo turno mudou: a apresentação feita para o antigo não vale mais.
func refazer_preparo() -> void:
	preparo = {}
	if not em_servico:
		equipe = []
		if Mundo.interior_atual == "batalhao":
			marcar_chegada()
	atualizar_objetivo()


## Afasta da escala sem contar falta (hospital, apuração). O turno em curso acaba ali.
func afastar(dias: int, motivo: String) -> void:
	_baixa()
	afastado_ate = maxi(afastado_ate, Relogio.minutos + dias * Relogio.MINUTOS_DIA)
	refazer_preparo()
	Interface.notificar("Afastado do serviço por %d dia%s: %s." % [dias, "" if dias == 1 else "s", motivo], "ruim")


# --- Turno ------------------------------------------------------------------

func iniciar_servico() -> void:
	if em_servico:
		return
	var agora: int = Relogio.minutos
	var t := proximo_turno()
	if t.inicio - agora > JANELA:
		# Chamado fora da escala (convocação): vale até 12 h ou até o próximo turno.
		t = {"inicio": agora, "fim": mini(agora + 720, t.inicio), "posto": "patrulha", "ponto": "", "motivo": "convocacao"}
	var pronto: bool = preparo.get("inicio", -1) == t.inicio
	if equipe.is_empty() or not pronto:
		equipe = Convivio.montar_equipe(t, funcao_no_turno(t.posto))
	t.merge({"viatura": "M-57204", "atraso": 0, "area": "", "placas": [], "metas": [], "meta": 0, "refeicoes": 0,
		"pausa_ate": 0, "funcao": funcao_no_turno(t.posto), "saiu": false, "devolvida": false, "extra_min": 0, "ocioso_min": 0, "ultima_oc": -1,
		"queixas_antes": _queixas(), "ocorrencias": 0, "exitos": 0, "detidos": 0, "abordagens": 0, "excessos": 0, "metas_feitas": 0,
		"pontos_antes": int(Carreira.pontos), "avisadas": [], "operacao": ""})
	t.erase("dispensado")
	if pronto:
		t.placas = preparo.placas
		t.atraso = preparo.atraso
		t.area = preparo.get("area", "")
	if t.area == "":
		t.area = batalhao.area_do_dia(t)
	if viatura != null:
		t.viatura = String(viatura.ficha.prefixo)
		t.saiu = true
	t.metas = patrulha.criar_metas(t)
	turno_atual = t
	em_servico = true
	preparo = {}
	escala.ultimo_tratado = maxi(escala.ultimo_tratado, t.inicio)
	Eventos.servico_iniciado.emit(turno_atual)
	atualizar_objetivo()


## situacao: "cumprido", "abandono" (largou antes da hora) ou "baixa" (hospital, afastamento).
func encerrar_servico(situacao: String = "cumprido") -> void:
	if not em_servico:
		return
	if not _em_turno():
		em_servico = false
		turno_atual = {}
		Eventos.servico_encerrado.emit({})
		return
	var t := turno_atual
	# O serviço que acaba com a operação ainda aberta também conta como dela.
	if Operacoes.atual != "":
		t.operacao = Operacoes.atual
	patrulha.recolher()
	# A sanção só sai depois da ouvida; o que conta para o turno é ter havido comunicação ou apuração nova.
	var queixas := maxi(0, _queixas() - int(t.queixas_antes))
	var valor := 0
	if situacao == "cumprido":
		valor = roundi(t.extra_min * VALOR_HORA_EXTRA / 60.0)
		if valor > 0:
			Vida.receber(valor, "Hora extra")
		if t.motivo == "voluntario":
			valor += VALOR_BLITZ
			Vida.receber(VALOR_BLITZ, "Serviço extra na blitz")
		if t.atraso <= FOLGA_ATRASO and queixas == 0:
			Carreira.pontuar(4, "Turno sem alteração")
			Vida.mudar_atributo("disciplina", 0.5)
		for m: Dictionary in equipe:
			Convivio.mudar(m.id, 1.0)
		if t.has("colega"):
			Convivio.mudar(t.colega, 4.0)
	elif situacao == "abandono":
		Carreira.punir("media", "Largou o serviço antes da hora")
		for m: Dictionary in equipe:
			Convivio.mudar(m.id, -6.0)
	escala.registrar(t, "dispensado" if situacao == "baixa" else situacao, t.atraso, t.extra_min)
	ultimo_resumo = {"inicio": t.inicio, "fim": t.fim, "encerrado": Relogio.minutos, "posto": t.posto, "situacao": situacao,
		"atraso": t.atraso, "extra_min": t.extra_min, "valor_extra": valor, "ocorrencias": t.ocorrencias,
		"exitos": t.exitos, "detidos": t.detidos, "abordagens": t.abordagens, "excessos": t.excessos,
		"metas_feitas": t.metas_feitas, "metas_total": t.metas.size(), "punicoes": queixas, "operacao": t.operacao,
		"pontos": int(Carreira.pontos) - int(t.pontos_antes),
		"equipe": equipe.map(func(m: Dictionary) -> String: return m.nome), "radio": Copom.resumo_turno()}
	em_servico = false
	turno_atual = {}
	equipe = []
	Eventos.servico_encerrado.emit(ultimo_resumo)
	atualizar_objetivo()


## Hospital ou afastamento no meio do turno: armas e viatura voltam para a carga, sem punição.
func _baixa() -> void:
	if not Combate.armas_cauteladas.is_empty():
		Combate.devolver_armas()
	encerrar_servico("baixa")


## Comunicações disciplinares e apurações abertas contra o jogador.
func _queixas() -> int:
	return Carreira.disciplina.processos.size() + Carreira.disciplina.apuracoes.size()


## Marca a chegada ao batalhão para o turno da vez.
func marcar_chegada() -> void:
	if not na_janela():
		return
	var t := proximo_turno()
	if preparo.get("inicio", -1) != t.inicio:
		preparo = {"inicio": t.inicio, "chegada": Relogio.minutos, "prelecao": false, "placas": [], "atraso": 0}
		equipe = Convivio.montar_equipe(t, funcao_no_turno(t.posto))


## Atraso em minutos: conta a chegada; quem chegou na hora ainda tem 45 min para estar pronto.
func calcular_atraso() -> int:
	return maxi(0, maxi(preparo.chegada - preparo.inicio, Relogio.minutos - preparo.inicio - 45))


## Aplica a consequência do atraso. Devolve o que o sargento diz ("" = chegou na hora).
func cobrar_atraso(atraso: int) -> String:
	if atraso <= 0:
		return ""
	if atraso <= FOLGA_ATRASO:
		return "“Chegou em cima. Hoje passa.”"
	var colega := Convivio.mais_proximo(equipe)
	if atraso <= 30 and colega != "" and Convivio.relacao(colega) >= Convivio.RELACAO_BOA:
		Convivio.mudar(colega, -4.0)
		Interface.legenda(Convivio.chamado(colega), convivio.fala("cobriu", colega))
		preparo.atraso = FOLGA_ATRASO
		return "“Me avisaram que você já estava no batalhão. Entra em forma.”"
	var reincide := escala.contar_atrasos(Relogio.minutos, 30) >= 2
	Vida.mudar_atributo("disciplina", -0.5)
	Carreira.punir("media" if atraso > 60 or reincide else "leve", "Atraso de %d minutos" % atraso)
	return "“%d minutos de atraso. Vai para o livro.”" % atraso


func _faltar(t: Dictionary) -> void:
	escala.registrar(t, "falta")
	preparo = {}
	equipe = []
	Vida.mudar_atributo("disciplina", -2.0)
	if t.motivo == "voluntario":
		sem_extra_ate = Relogio.minutos + 30 * Relogio.MINUTOS_DIA
		Carreira.punir("media", "Faltou ao serviço extra que pediu")
	else:
		var muitas: bool = escala.contar("falta", Relogio.minutos, 60) >= 3
		Carreira.punir("gravissima" if muitas else "grave", "Falta ao serviço")
	if t.has("colega"):
		Convivio.mudar(t.colega, -25.0)
	Interface.notificar("Você faltou ao serviço das %s." % hora_texto(t.inicio), "ruim")
	Eventos.falta_no_servico.emit(t)
	atualizar_objetivo()


# --- Relógio ----------------------------------------------------------------

func _ao_minuto(m: int) -> void:
	if em_servico:
		if _em_turno():
			_minuto_de_servico(m)
		return
	var t := proximo_turno()
	var falta: int = t.inicio - m
	if falta > JANELA:
		return
	var chegou: bool = preparo.get("inicio", -1) == t.inicio
	if falta == JANELA:
		if Mundo.interior_atual == "batalhao":
			marcar_chegada()
		atualizar_objetivo()
	elif falta == 25 and not chegou:
		_avisar_atraso(t)
	elif falta == -15 and not chegou:
		Interface.notificar("Mensagem do Sgt Moraes: “A preleção começou sem você.”", "ruim")
	elif falta <= -Escala.TOLERANCIA_FALTA - (SOBRA_PRELECAO if preparo.get("prelecao", false) else 0):
		_faltar(t)


func _avisar_atraso(t: Dictionary) -> void:
	var id := Convivio.mais_proximo(Convivio.montar_equipe(t, funcao_no_turno(t.posto)))
	if id != "" and Convivio.relacao(id) >= 15.0:
		Interface.notificar("Mensagem de %s: “%s”" % [Convivio.chamado(id), convivio.fala("aviso_atraso", id)])


func _minuto_de_servico(m: int) -> void:
	var t := turno_atual
	if t.has("blitz_em") and t.posto == "patrulha" and m >= t.blitz_em - 10 and m < t.blitz_em + 60 \
			and Ocorrencias.ativa.is_empty() and t.operacao == "":
		t.posto = "blitz"
		Interface.notificar("Blitz às %s. Siga para o ponto." % hora_texto(t.blitz_em), "radio")
		patrulha.replanejar()
		atualizar_objetivo()
	patrulha.minuto(m)
	if m == t.fim:
		patrulha.avisar_fim()
	if m <= t.fim:
		return
	# Ocorrência em curso, ou acabada há menos de uma hora (BO e volta), é hora extra.
	if not Ocorrencias.ativa.is_empty() or (t.ultima_oc >= t.fim and m - t.ultima_oc <= 60):
		t.extra_min += 1
		return
	t.ocioso_min += 1
	if t.ocioso_min == DEMORA_AVISO:
		Interface.notificar("O turno acabou. O batalhão está esperando arma e viatura.", "radio")
	elif t.ocioso_min == DEMORA_PUNICAO:
		Carreira.punir("leve", "Demorou para devolver arma e viatura")
	elif t.ocioso_min == DEMORA_LIMITE:
		Carreira.punir("grave", "Não devolveu arma e viatura no fim do turno")
		Combate.devolver_armas()
		encerrar_servico()
		Interface.notificar("O sargento mandou buscar a arma e a viatura.", "ruim")


# --- Reações ----------------------------------------------------------------

func _ao_iniciar(novo: bool) -> void:
	_ocupado = false
	_objetivo_meu = ""
	if novo:
		atualizar_objetivo()
	else:
		# Depois que os outros sistemas ouvirem o mesmo sinal: `veiculos` recria a viatura nele.
		_retomar.call_deferred()


func _retomar() -> void:
	patrulha.recriar()
	atualizar_objetivo()


func _ao_entrar(id: String) -> void:
	if id == "batalhao":
		marcar_chegada()
		if _em_turno():
			patrulha.conferir_patio()
		batalhao.ligar()
	atualizar_objetivo()


func _ao_encerrar_ocorrencia(_oc: Dictionary, r: Dictionary) -> void:
	if not _em_turno():
		return
	turno_atual.ultima_oc = Relogio.minutos
	turno_atual.ocorrencias += 1
	turno_atual.exitos += int(r.get("exito", false))
	turno_atual.detidos += int(r.get("detidos", 0))
	patrulha.depois_da_ocorrencia(r)
	# Quem emite pode limpar `ativa` só depois do sinal.
	atualizar_objetivo.call_deferred()


func _ao_encerrar_abordagem(_alvo: Node3D, r: Dictionary) -> void:
	if not _em_turno():
		return
	turno_atual.abordagens += 1
	var excessos := int(r.get("excessos", 0))
	if excessos > 0:
		turno_atual.excessos += excessos
		patrulha.reagir_a_excesso()


func _ao_encerrar_operacao(tipo: String, _resumo: Dictionary) -> void:
	if not _em_turno():
		return
	turno_atual.operacao = tipo
	if tipo == "blitz" and turno_atual.motivo != "voluntario":
		turno_atual.posto = "patrulha"
	patrulha.depois_da_operacao.call_deferred()
	atualizar_objetivo.call_deferred()


# --- Próximo passo na tela --------------------------------------------------

func atualizar_objetivo() -> void:
	if Jogo.jogador == null or not Ocorrencias.ativa.is_empty() or Operacoes.atual != "":
		return
	var o := _proximo_passo()
	if o.is_empty():
		if _objetivo_meu != "":
			Interface.definir_objetivo("")
		_objetivo_meu = ""
		return
	_objetivo_meu = o.texto
	Interface.definir_objetivo(o.texto, o.get("pos"))


func _proximo_passo() -> Dictionary:
	if em_servico:
		return patrulha.objetivo()
	var dentro := Mundo.interior_atual == "batalhao"
	var armado: bool = not Combate.armas_cauteladas.is_empty()
	if not na_janela():
		if not dentro:
			return {}
		if armado:
			return batalhao.passo("Devolva a arma", "armaria")
		return batalhao.passo("Troque de roupa", "vestiario") if Jogo.jogador.fardado else {}
	var t := proximo_turno()
	if not dentro:
		return {"texto": "Serviço às %s no batalhão" % hora_texto(t.inicio), "pos": Dados.vetor(Dados.lugar("batalhao").porta)}
	if not Jogo.jogador.fardado:
		return batalhao.passo("Vista a farda", "vestiario")
	if not armado:
		return batalhao.passo("Retire a arma", "armaria")
	if not preparo.get("prelecao", false):
		return batalhao.passo("Vá à preleção", "prelecao")
	return batalhao.passo("Saia pelo pátio", "saida_patio")


static func hora_texto(minuto: int) -> String:
	return "%02d:%02d" % [posmod(minuto, 1440) / 60, posmod(minuto, 60)]


## Uma ação do quartel por vez, com o controle do jogador preso enquanto dura.
func fazer(acao: Callable) -> void:
	if _ocupado or Jogo.estado != Jogo.Estado.JOGANDO:
		return
	_ocupado = true
	Jogo.travar("quartel")
	await acao.call()
	Jogo.destravar("quartel")
	_ocupado = false
	atualizar_objetivo()


# --- Partida ----------------------------------------------------------------

func novo_jogo() -> void:
	escala.zerar()
	convivio.zerar()
	patrulha.zerar()
	em_servico = false
	turno_atual = {}
	equipe = []
	preparo = {}
	afastado_ate = 0
	sem_extra_ate = 0
	ultimo_resumo = {}
	entregou_na_reserva = false
	_prox = {}


func exportar() -> Dictionary:
	return {"em_servico": em_servico, "turno_atual": turno_atual, "equipe": equipe, "preparo": preparo,
		"afastado_ate": afastado_ate, "sem_extra_ate": sem_extra_ate, "escala": escala.exportar(),
		"convivio": convivio.exportar(), "entregou_na_reserva": entregou_na_reserva, "patrulha": patrulha.exportar()}.duplicate(true)


func importar(d: Dictionary) -> void:
	novo_jogo()
	if not d.has("patrulha"):
		return
	d = inteiros(d)
	em_servico = d.em_servico
	turno_atual = d.turno_atual
	equipe = d.equipe
	preparo = d.preparo
	afastado_ate = d.afastado_ate
	sem_extra_ate = d.sem_extra_ate
	entregou_na_reserva = d.get("entregou_na_reserva", false)
	escala.importar(d.escala)
	convivio.importar(d.convivio)
	patrulha.importar(d.patrulha)


## O JSON devolve todo número como float; o estado daqui só tem inteiros. Copia também o que veio em memória.
static func inteiros(v: Variant) -> Variant:
	if v is float:
		return roundi(v)
	if v is Array:
		return v.map(func(x: Variant) -> Variant: return inteiros(x))
	if v is Dictionary:
		var r := {}
		for k: Variant in v:
			r[k] = inteiros(v[k])
		return r
	return v
