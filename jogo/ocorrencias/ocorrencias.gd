extends Node
## CONTRATO do agente `ocorrencias`: geração por bairro/horário, roteiro de cada tipo, condução ao DP e BO.
##
## oc = {"id": int, "tipo": String, "natureza": String, "pos": Vector3, "endereco": String, "bairro": String,
##       "prioridade": 1..3 (3 = urgente), "criada": min, "prazo": min, "estado": "nova|aceita|no_local|encerrada", "dados": {}}
## resultado = {"exito": bool, "nota": 0..100, "detidos": int, "resumo": String, "explicacao": String,
##       "itens": {"tempo","comunicacao","tecnica","desfecho": 0..100, "excessos": int},
##       "bo": "ok"|"incoerente"|"falso"|"sem_bo", "abandonada": bool}
##
## Caminho: criar() → rádio → aceita → chegada → roteiro (roteiros/<tipo>.gd) → condução (conducao.gd), se houver
## detido → BO (bo.gd, tela_bo.gd) → encerrar(). oc.dados.fase: "caminho", "cena", "conducao", "bo".
##
## Para os outros:
##   criar(tipo, pos, variacao)       oferece pelo rádio assim que puder; tipos em TIPOS
##   presenciar(tipo, pos, variacao, origem)   ocorrência que nasce na rua, já aceita; oc.dados.origem: "radio", "flagrante",
##       "denuncia", "camera" ou "patrulha". Sem despacho, o tempo de resposta não entra na nota.
##   comunicar() ; pode_comunicar()   contar ao COPOM o que se encontrou (vale também para o flagrante à vista)
##   rua                              acontecimentos da patrulha: rua.gd
##   conduzir_ao_dp(npc, natureza, resumo, {"objetos", "procedimento", "placa"})   preso feito fora de ocorrência
##   envolvido(no) ; contexto_de(no)  quem é da cena e com que motivo pode ser abordado
##   fundo_ativas(bairro) ; indice_crime(bairro)
##   caso_no_lugar(id)                a ocorrência em curso é no posto, estacionamento, quadra ou farmácia? As pessoas de lá
##       ficam por conta da cena, que pega emprestado quem já estiver (Populacao.no_lugar) e cria quem faltar.
##   interativos_da_cena() ; assinar_bo(respostas)   para testes: assinar_bo() sem nada preenche certo

const Interativo := preload("res://comum/componentes/interativo.gd")
const Estilo := preload("res://interface/estilo.gd")
const Bo := preload("res://ocorrencias/bo.gd")
const TelaBo := preload("res://ocorrencias/tela_bo.gd")
const Conducao := preload("res://ocorrencias/conducao.gd")
const Rua := preload("res://ocorrencias/rua.gd")
const Lugares := preload("res://ocorrencias/lugares.gd")

## Pesos: horas = [madrugada, manhã, tarde, noite]; fds = multiplicador de sexta à noite a domingo.
## Violência doméstica e atitude suspeita não dependem de bairro: acontecem (e são denunciadas) em todos.
const TIPOS := {
	"perturbacao": {"natureza": "perturbação de sossego", "prioridade": 1, "peso": 1.6, "horas": [2.2, 0.2, 0.5, 2.0], "fds": 1.8,
		"bairros": {"vila_aurora": 1.0, "centro": 0.5, "jardim_palmeiras": 1.2, "vila_operaria": 1.4}},
	"briga_bar": {"natureza": "briga de bar", "prioridade": 2, "peso": 1.0, "horas": [1.5, 0.05, 0.4, 1.8], "fds": 1.8,
		"bairros": {"vila_aurora": 0.7, "centro": 0.9, "jardim_palmeiras": 0.3, "vila_operaria": 1.6}},
	"furto_comercio": {"natureza": "furto em comércio", "prioridade": 2, "peso": 1.3, "horas": [0.0, 1.0, 1.4, 0.7], "fds": 1.0,
		"bairros": {"vila_aurora": 1.0, "centro": 1.6, "jardim_palmeiras": 0.8, "vila_operaria": 0.7}},
	"roubo_comercio": {"natureza": "roubo a comércio", "prioridade": 3, "peso": 0.4, "horas": [0.7, 0.7, 1.0, 1.4], "fds": 1.1,
		"bairros": {"vila_aurora": 1.0, "centro": 1.2}},
	"roubo_pedestre": {"natureza": "roubo a pedestre em andamento", "prioridade": 3, "peso": 0.9, "horas": [0.8, 0.5, 0.8, 1.5], "fds": 1.1,
		"bairros": {"vila_aurora": 0.9, "centro": 1.2, "jardim_palmeiras": 0.7, "vila_operaria": 1.2}},
	"violencia_domestica": {"natureza": "violência doméstica", "prioridade": 3, "peso": 1.1, "horas": [1.0, 0.5, 0.7, 1.5], "fds": 1.4,
		"bairros": {}},
	"furto_veiculo": {"natureza": "furto em estacionamento", "prioridade": 2, "peso": 0.7, "horas": [0.0, 1.0, 1.2, 0.8], "fds": 0.9,
		"bairros": {"centro": 1.3}},
	"veiculo_localizado": {"natureza": "veículo roubado localizado", "prioridade": 2, "peso": 0.8, "horas": [0.7, 1.0, 1.0, 0.9], "fds": 1.0,
		"bairros": {}},
	"atitude_suspeita": {"natureza": "pessoa em atitude suspeita", "prioridade": 1, "peso": 1.2, "horas": [0.8, 1.0, 1.0, 1.1], "fds": 1.0,
		"bairros": {}},
	"acidente_transito": {"natureza": "acidente de trânsito", "prioridade": 2, "peso": 1.1, "horas": [0.4, 1.5, 1.2, 1.1], "fds": 1.1,
		"bairros": {"vila_aurora": 0.9, "centro": 1.5, "jardim_palmeiras": 0.7, "vila_operaria": 1.0}},
	"refem": {"natureza": "roubo com refém", "prioridade": 3, "peso": 0.06, "horas": [0.1, 0.8, 1.2, 0.8], "fds": 1.0,
		"bairros": {"vila_aurora": 1.0, "centro": 1.8, "jardim_palmeiras": 0.6, "vila_operaria": 1.0}},
}
const RESUMO_MAX := 12
const INTERVALO := [120, 240] ## minutos de jogo entre uma oferta e a próxima
const SOCORRIDO := "Você ficou fora de combate e outra equipe assumiu a ocorrência."
const RESPIRO := 60 ## mínimo depois de encerrar
const SEM_DESPACHO_NO_FIM := 40
const MONTA_A := 135.0 ## quem está na ponta da cena, a 50 m do centro, ainda nasce longe dos olhos
const CHEGA_A := 22.0
const LONGE_DA_CENA := 180.0
const DESISTE_LONGE := 20 ## minutos longe da cena até outra equipe assumir

var ativa := {}
var rua := Rua.new()
var roteiro: RefCounted
var conducao: Conducao
## Só para testes: não abre a folha com a nota no fim.
var mostrar_nota := true

var _proximo_id := 1
var _proxima := 0 ## minuto da próxima oferta
var _oferecendo := {}
var _fila: Array = [] ## ocorrências criadas por função, à espera do rádio
var _recente := {} ## bairro -> crime recente (0..2)
var _fundo: Array = []
var _historico: Array = [] ## [{"tipo","endereco","data","nota","resumo"}]
var _ultimos: Array = [] ## tipos das últimas ocorrências do jogador
var _campos: Array = []
var _rascunho := {}
var _pendencias: Array = []
var _avisos: Array = []
var _devolvido := false
var _tela: Control
var _alcas_dp: Array = []
var _sobras: Array = [] ## [{"no", "ate"}] carros que saem quando ninguém olha
var _longe_desde := -1
var _espera := 0.0
var _geracao := 0


func _ready() -> void:
	rua.name = "Rua"
	add_child(rua)
	Relogio.minuto_passou.connect(_ao_minuto)
	Relogio.hora_passou.connect(_ao_passar_hora)
	Eventos.jogo_iniciado.connect(_ao_iniciar)
	Eventos.servico_iniciado.connect(_ao_iniciar_servico)
	Eventos.servico_encerrado.connect(_ao_encerrar_servico)
	Eventos.fim_de_jogo.connect(_descartar.unbind(1))
	Eventos.jogador_caiu.connect(_ao_cair_jogador)
	Eventos.abordagem_encerrada.connect(_ao_encerrar_abordagem)
	Eventos.placa_consultada.connect(_ao_consultar_placa)
	Eventos.npc_ferido.connect(_ao_ferir)
	Eventos.npc_morto.connect(_ao_matar)
	Eventos.apoio_chegou.connect(_ao_chegar_apoio)
	Eventos.interior_entrou.connect(_ao_entrar)
	Copom.apoio_negado.connect(_ao_negar_apoio)
	Interface.registrar_app("ocorrencia", "Talão eletrônico", _criar_app)


# --- Criar e oferecer ---------------------------------------------------------

## Cria ocorrência (tipo "" = sorteio ponderado pelo bairro e hora) e a oferece pelo rádio quando o jogador estiver livre.
## Fora de serviço ninguém a oferece: fica para outra equipe.
func criar(tipo: String = "", pos: Variant = null, variacao: String = "") -> Dictionary:
	var oc := _nova(tipo, pos, variacao)
	if oc.is_empty():
		return {}
	Eventos.ocorrencia_criada.emit(oc)
	_fila.append(oc)
	_atender_fila.call_deferred()
	return oc


func _nova(tipo: String, pos: Variant, variacao: String) -> Dictionary:
	var bairro := ""
	if pos is Vector3:
		bairro = Mundo.bairro_em(pos)
	if bairro == "":
		bairro = _sortear_bairro()
	if tipo == "":
		tipo = _sortear_tipo(bairro)
	if not TIPOS.has(tipo):
		push_error("Ocorrencias: tipo desconhecido: " + tipo)
		return {}
	var script: GDScript = _script(tipo)
	if variacao == "":
		variacao = _sortear_variacao(script, bairro, pos)
	var lugar := Lugares.escolher(script, variacao, bairro, pos)
	if lugar != "":
		pos = Lugares.calcada(lugar)
		bairro = Mundo.bairro_em(pos)
	elif not pos is Vector3:
		pos = _sortear_local(tipo, bairro)
		bairro = Mundo.bairro_em(pos)
	var t: Dictionary = TIPOS[tipo]
	var natureza: String = script.get_script_constant_map().get("NATUREZAS", {}).get(variacao, t.natureza)
	var oc := {"id": _proximo_id, "tipo": tipo, "natureza": natureza, "pos": pos, "endereco": Mundo.endereco_em(pos), "bairro": bairro,
		"prioridade": t.prioridade, "criada": Relogio.minutos, "prazo": 0, "estado": "nova",
		"dados": {"variacao": variacao, "semente": randi() % 1000000, "despacho": script.DESPACHOS[variacao], "fase": "caminho", "atraso": -1,
			"origem": "radio", "lugar": lugar}}
	oc.prazo = Relogio.minutos + _prazo(oc)
	_proximo_id += 1
	return oc


## Tempo justo para chegar: deslocamento a uns 35 km/h mais uma folga que encolhe com a urgência.
func _prazo(oc: Dictionary) -> int:
	var dist := 300.0
	if Jogo.jogador and not Mundo.em_interior():
		dist = Jogo.jogador.global_position.distance_to(oc.pos) * 1.4
	return int(dist / 10.0 * Relogio.escala / 60.0) + int({1: 45, 2: 30, 3: 20}[oc.prioridade])


func _script(tipo: String) -> GDScript:
	return load("res://ocorrencias/roteiros/%s.gd" % tipo)


## O caso preso a um lugar só é sorteado quando ninguém escolheu o ponto.
func _sortear_variacao(script: GDScript, bairro: String, pos: Variant) -> String:
	var pesos := Lugares.pesos(script, bairro, true)
	if pos is Vector3:
		for v: String in pesos.keys():
			if not Lugares.da_variacao(script, v).is_empty():
				pesos.erase(v)
	return _sortear(script.VARIACOES if pesos.is_empty() else pesos)


func _sortear(pesos: Dictionary) -> String:
	var total := 0.0
	for k in pesos:
		total += float(pesos[k])
	var r := randf() * total
	for k in pesos:
		r -= float(pesos[k])
		if r <= 0.0:
			return k
	return pesos.keys()[-1]


func _sortear_bairro() -> String:
	var pesos := {}
	for b in Dados.mapa().bairros:
		pesos[b] = 0.4 + indice_crime(b)
	return _sortear(pesos)


func _sortear_tipo(bairro: String) -> String:
	var pesos := pesos_de(bairro)
	for tipo: String in pesos.keys():
		if Lugares.pesos(_script(tipo), bairro, true).is_empty():
			pesos.erase(tipo)
	return _sortear(pesos)


## Peso de cada tipo agora, naquele bairro.
func pesos_de(bairro: String) -> Dictionary:
	var h := Relogio.hora()
	var dia: int = Relogio.data().weekday
	var fds := dia == 6 or (dia == 5 and h >= 18) or dia == 0
	var pesos := {}
	for tipo in TIPOS:
		var t: Dictionary = TIPOS[tipo]
		var p: float = t.peso * t.horas[h / 6] * t.bairros.get(bairro, 1.0)
		if fds:
			p *= t.fds
		if "roubo" in tipo or "furto" in tipo or tipo == "refem":
			p *= 0.6 + 0.4 * indice_crime(bairro)
		if _ultimos.has(tipo):
			p *= 0.3
		if p > 0.0 and Lugares.pesos(_script(tipo), bairro).is_empty():
			p = 0.0
		pesos[tipo] = p
	return pesos


## Um lugar que faça sentido para o tipo, nem em cima do jogador nem no colo do batalhão.
func _sortear_local(tipo: String, bairro: String) -> Vector3:
	var comercio := {"furto_comercio": ["mercado", "padaria"], "briga_bar": ["bar"], "refem": ["mercado", "padaria"]}
	var opcoes: Array[Vector3] = []
	for id in comercio.get(tipo, []):
		var porta := Dados.vetor(Dados.lugar(id).porta)
		if Mundo.bairro_em(porta) == bairro:
			opcoes.append(Mundo.calcada_perto(porta + Dados.vetor(Dados.lugar(id).frente) * 2.0))
	for i in 6:
		opcoes.append(Mundo.calcada_aleatoria(bairro))
	var melhor := opcoes[0]
	var melhor_nota := -INF
	for p in opcoes:
		var n := randf() * 60.0
		if opcoes.find(p) < opcoes.size() - 6:
			n += 60.0
		if Jogo.jogador and not Mundo.em_interior():
			var dist: float = Jogo.jogador.global_position.distance_to(p)
			n -= maxf(0.0, 110.0 - dist) * 2.0 + maxf(0.0, dist - 380.0)
		n -= maxf(0.0, 60.0 - p.distance_to(Dados.vetor(Dados.lugar("batalhao").porta))) * 3.0
		if n > melhor_nota:
			melhor_nota = n
			melhor = p
	return melhor


func _livre() -> bool:
	return ativa.is_empty() and _oferecendo.is_empty() and Jogo.jogador != null and Jogo.estado == Jogo.Estado.JOGANDO \
		and Quartel.em_servico and Operacoes.atual == "" and not Abordagem.em_andamento


func _livre_para_radio() -> bool:
	return _livre() and rua.atual().is_empty()


func _atender_fila() -> void:
	if _fila.is_empty() or not _oferecendo.is_empty():
		return
	# Chamado do rádio passa na frente do que o jogador ainda não atendeu na rua.
	if rua.atual().get("fase", "") in ["preparo", "espera", "parado"]:
		rua.encerrar("cancelado")
	if not Quartel.em_servico:
		for oc in _fila:
			_passar_a_outra(oc)
		_fila.clear()
	elif _livre_para_radio():
		_oferecer(_fila.pop_front())


func _oferecer(oc: Dictionary) -> void:
	var g := _geracao
	_oferecendo = oc
	var aceitou: bool = await Copom.despachar(oc)
	if g != _geracao:
		return
	_oferecendo = {}
	if aceitou and ativa.is_empty() and Quartel.em_servico:
		_aceitar(oc)
	else:
		_passar_a_outra(oc)
		_marcar_proxima(randi_range(60, 120))


func _aceitar(oc: Dictionary) -> void:
	ativa = oc
	oc.estado = "aceita"
	# O relógio do atendimento começa no QSL, não no toque do rádio.
	oc.prazo = Relogio.minutos + _prazo(oc)
	oc.dados.fase = "caminho"
	oc.dados.aceita_em = Relogio.minutos
	_marcar_proxima(randi_range(INTERVALO[0], INTERVALO[1]))
	rua.ao_aceitar_ocorrencia()
	Interface.definir_objetivo("%s em %s." % [_maiuscula(oc.natureza), oc.endereco], oc.pos)
	Eventos.ocorrencia_aceita.emit(oc)


# --- O que nasce na rua ---------------------------------------------------------

## Abre a ocorrência já aceita, sem oferta do rádio. {} se já há outra em curso ou fora de serviço.
func presenciar(tipo: String, pos: Vector3, variacao: String = "", origem: String = "flagrante", dados := {}) -> Dictionary:
	if not ativa.is_empty() or Jogo.jogador == null or not Quartel.em_servico:
		return {}
	var oc := preparar(tipo, pos, variacao, origem)
	if oc.is_empty():
		return {}
	oc.dados.merge(dados, true)
	assumir(oc)
	comunicar.call_deferred()
	return oc


## Monta a ocorrência da rua sem abri-la: rua.gd encena o flagrante antes de ele ser do jogador.
func preparar(tipo: String, pos: Vector3, variacao: String, origem: String) -> Dictionary:
	var oc := _nova(tipo, pos, variacao)
	if not oc.is_empty():
		oc.dados.origem = origem
		oc.dados.atraso = 0
		oc.dados.despacho = {"flagrante": "Você viu acontecer durante a patrulha.", "patrulha": "Encontrado por você durante a patrulha.",
			"camera": "Localizado depois do aviso da câmera."}.get(origem, oc.dados.despacho)
		if tipo == "briga_bar" and origem == "flagrante":
			oc.natureza = "briga na rua"
	return oc


func montar_roteiro(oc: Dictionary) -> RefCounted:
	# Variação que é uma história à parte tem arquivo próprio: const ARQUIVOS := {variação: nome do roteiro}.
	var arquivo: String = _script(oc.tipo).get_script_constant_map().get("ARQUIVOS", {}).get(oc.dados.variacao, oc.tipo)
	var r: RefCounted = _script(arquivo).new()
	r.preparar(self, oc)
	r.montar()
	return r


## `cena`: roteiro que já está na rua, com as mesmas pessoas.
func assumir(oc: Dictionary, cena: RefCounted = null) -> void:
	if cena != null:
		roteiro = cena
		oc.dados.chegou = false
	Eventos.ocorrencia_criada.emit(oc)
	_aceitar(oc)


func pode_comunicar() -> bool:
	return Quartel.em_servico and not _por_comunicar().is_empty()


## Conta ao COPOM o que se encontrou. Um flagrante à vista passa a ser do jogador. Não comunicar não custa nada.
## `direto`: o jogador já escolheu comunicar; sem isso, aparece só o convite da tecla Q.
func comunicar(direto := false) -> bool:
	var oc := _por_comunicar()
	if oc.is_empty() or not await Copom.comunicar(oc, direto):
		return false
	oc.dados.comunicada = true
	if rua.flagrante_a_vista().get("id", -1) == oc.id:
		rua.assumir_flagrante()
	return true


func _por_comunicar() -> Dictionary:
	var oc: Dictionary = rua.flagrante_a_vista() if ativa.is_empty() else ativa
	if oc.is_empty() or oc.dados.get("origem", "radio") == "radio" or oc.dados.get("comunicada", false):
		return {}
	return oc


## O jogador soube do caso na rua e passou adiante: outra viatura atende.
func passar_ao_copom(tipo: String, pos: Vector3, variacao: String) -> void:
	var oc := preparar(tipo, pos, variacao, "denuncia")
	oc.dados.repassar = true
	_passar_a_outra(oc)
	Copom.comunicar(oc, true)


func adiar_radio(minutos: int) -> void:
	_marcar_proxima(minutos)


## A rua só começa algo novo com a patrulha livre e tempo de turno pela frente.
func livre_para_rua() -> bool:
	return _pode_gerar(true) and not Mundo.em_interior() and _fila.is_empty() and rua_calma()


## Nada prendendo a atenção do jogador.
func rua_calma() -> bool:
	return _livre() and not Copom.em_conversa() and not Copom.radio_aberto() and not Operacoes.em_perseguicao() \
		and not Combate.jogador_caido() and not Interface.escolhendo() and not Interface.painel_aberto()


## O que já começou na rua continua valendo?
func pode_seguir_na_rua(tipo: String) -> bool:
	return Quartel.em_servico and ativa.is_empty() and Operacoes.atual == "" and not Mundo.em_interior() and not Combate.jogador_caido() \
		and (tipo == "camera" or not Operacoes.em_perseguicao())


func geracao() -> int:
	return _geracao


## Preso feito fora de ocorrência (abordagem comum, blitz, ROCAM): abre a apresentação no DP. false se já há uma em curso.
func conduzir_ao_dp(npc: Node3D, natureza: String, resumo: String, opcoes := {}) -> bool:
	if not ativa.is_empty() or not is_instance_valid(npc) or Jogo.jogador == null:
		return false
	var pos: Vector3 = Mundo.calcada_perto(Jogo.jogador.global_position)
	var historico := resumo if resumo != "" else "%s detido em patrulhamento." % npc.ficha.nome
	ativa = {"id": _proximo_id, "tipo": "conducao", "natureza": natureza.to_lower(), "pos": pos, "endereco": Mundo.endereco_em(pos),
		"bairro": Mundo.bairro_em(pos), "prioridade": 1, "criada": Relogio.minutos, "prazo": Relogio.minutos, "estado": "no_local",
		"dados": {"variacao": "", "semente": randi() % 1000000, "atraso": 0, "fase": "conducao", "marcas": [], "excessos": 0,
			"origem": "camera" if rua.veio_da_camera(str(opcoes.get("placa", ""))) else "patrulha",
			"desfecho": 85, "texto_desfecho": historico, "detidos": [{"id": "preso", "nome": npc.ficha.nome, "ficha": npc.ficha, "estado": "comigo"}],
			"fatos": {"forca": "algemas", "objetos": Array(opcoes.get("objetos", [])), "iscas": ["faca"], "natureza": natureza.to_lower(),
				"alternativas": ["desobediência", "averiguação de pessoa"], "chegada": "controlada", "providencia": "conduzido",
				"historico": historico, "exagero": "Autor atacou a equipe e foi contido com força física.",
				"envolvidos": [{"nome": npc.ficha.nome, "papeis": ["Autor"]}]}}}
	if opcoes.has("placa"):
		ativa.dados.placa = opcoes.placa
		_recolher_roubado(opcoes.placa)
	_proximo_id += 1
	if not npc.algemado:
		npc.algemar()
	_iniciar_conducao({"preso": npc})
	return true


## Preso no carro roubado: baixa na queixa, e o guincho leva o carro quando a equipe sair dali.
func _recolher_roubado(placa: String) -> void:
	Veiculos.marcar_recuperado(placa)
	guardar_carros([Veiculos.por_placa(placa)])


# --- Consultas dos outros sistemas ---------------------------------------------

func envolvido(no: Node) -> bool:
	return roteiro != null and not roteiro.acabou and roteiro.id_do_no(no) != "" or rua.no_flagrante(no)


func contexto_de(no: Node) -> Dictionary:
	if not envolvido(no):
		return {}
	# Quem age no flagrante assume a ocorrência.
	if roteiro == null:
		rua.assumir_flagrante()
	return roteiro.contexto(roteiro.id_do_no(no))


## A cena em curso é neste lugar do mapa? Enquanto for, as pessoas de lá são por conta do roteiro.
func caso_no_lugar(id: String) -> bool:
	return id != "" and _fase() in ["caminho", "cena"] and str(ativa.dados.get("lugar", "")) == id


## Índice de crime recente do bairro (0–3); o COPOM usa para distribuir efetivo.
func indice_crime(bairro: String) -> float:
	var base: float = Dados.mapa().bairros.get(bairro, {}).get("crime", 1.0)
	return clampf(base + float(_recente.get(bairro, 0.0)), 0.0, 3.0)


## Ocorrências que outras equipes estão atendendo agora; cada uma ocupa uma viatura.
func fundo_ativas(bairro: String = "") -> Array:
	return _fundo.filter(func(f: Dictionary) -> bool: return bairro == "" or f.bairro == bairro)


func interativos_da_cena() -> Array:
	var r: Array = []
	if roteiro != null and not roteiro.acabou:
		for id in roteiro.atores:
			var a: Variant = roteiro.atores[id].alca
			if is_instance_valid(a) and roteiro.existe(id) and a.ativo:
				r.append(a)
	return r


## "" sem ocorrência conduzida por aqui.
func _fase() -> String:
	return ativa.get("dados", {}).get("fase", "")


# --- Relógio ---------------------------------------------------------------------

func _marcar_proxima(daqui_a: int) -> void:
	_proxima = maxi(_proxima, Relogio.minutos + daqui_a)


func _ao_minuto(_m: int) -> void:
	_fundo = _fundo.filter(func(f: Dictionary) -> bool: return int(f.fim) > Relogio.minutos)
	if Jogo.jogador == null or not Jogo.jogador.is_inside_tree():
		return
	rua.minuto()
	if ativa.is_empty():
		_atender_fila()
		if _fila.is_empty() and _oferecendo.is_empty() and Relogio.minutos >= _proxima and _pode_gerar():
			criar()
		return
	var d: Dictionary = ativa.get("dados", {})
	match _fase():
		"caminho":
			if Relogio.minutos > int(ativa.prazo) + 90:
				_abandonar("A viatura não chegou e outra equipe assumiu.", _do_radio(d))
			elif roteiro != null and d.get("origem", "") == "flagrante" and Relogio.minutos - int(d.aceita_em) > int(Rua.PRAZO.flagrante):
				roteiro.fim_do_flagrante()
		"cena":
			if roteiro:
				roteiro.bater(Relogio.minutos - int(d.chegada))
			_vigiar_distancia()
		"conducao":
			if conducao:
				conducao.minuto()
		"bo":
			var ha: int = Relogio.minutos - int(d.get("bo_desde", Relogio.minutos))
			if ha == 90:
				Copom.transmitir("COPOM", "Viatura, o BO da ocorrência em %s ainda está em aberto." % ativa.endereco)
			elif ha >= 240:
				_fechar({"situacao": "sem_bo", "erros": [], "avisos": ["O BO nunca foi entregue."]})


func _pode_gerar(para_a_rua := false) -> bool:
	if not (_livre() if para_a_rua else _livre_para_radio()) or Mundo.interior_atual in ["batalhao", "delegacia"]:
		return false
	if not Quartel.disponivel():
		return false
	var fim: int = int(Quartel.turno_atual.get("fim", 0))
	return Relogio.minutos < fim - SEM_DESPACHO_NO_FIM


## De hora em hora: o crime recente esfria e a cidade produz ocorrências que outras equipes atendem.
func _ao_passar_hora(_h: int) -> void:
	for b in Dados.mapa().bairros:
		_recente[b] = float(_recente.get(b, 0.0)) * 0.955
		var pesos := pesos_de(b)
		var total := 0.0
		for t in pesos:
			total += pesos[t]
		if randf() < clampf(total / 9.0 * 0.32 * (0.5 + 0.5 * indice_crime(b)), 0.02, 0.7):
			var tipo := _sortear(pesos)
			_registrar_fundo(tipo, b, Mundo.endereco_em(Mundo.calcada_aleatoria(b)))


func _passar_a_outra(oc: Dictionary) -> void:
	oc.estado = "encerrada"
	_registrar_fundo(oc.tipo, oc.bairro, oc.endereco)


func _registrar_fundo(tipo: String, bairro: String, endereco: String) -> void:
	_fundo.append({"tipo": tipo, "natureza": TIPOS[tipo].natureza, "bairro": bairro, "endereco": endereco,
		"inicio": Relogio.minutos, "fim": Relogio.minutos + randi_range(35, 110)})
	_somar_crime(bairro, _gravidade(tipo))


func _gravidade(tipo: String) -> float:
	return {"perturbacao": 0.02, "atitude_suspeita": 0.02, "acidente_transito": 0.0, "briga_bar": 0.08, "furto_comercio": 0.14, "furto_veiculo": 0.12,
		"violencia_domestica": 0.1, "veiculo_localizado": 0.08, "roubo_pedestre": 0.22, "roubo_comercio": 0.25, "refem": 0.4}.get(tipo, 0.0)


func _somar_crime(bairro: String, quanto: float) -> void:
	_recente[bairro] = clampf(float(_recente.get(bairro, 0.0)) + quanto, -0.5, 2.0)


# --- Cena --------------------------------------------------------------------------

func _process(delta: float) -> void:
	_espera -= delta
	if _espera > 0.0:
		return
	_espera = 0.25
	if Jogo.jogador == null:
		if not ativa.is_empty() and Jogo.estado == Jogo.Estado.MENU:
			_descartar()
		return
	_recolher_sobras()
	if _fase() == "" or Jogo.estado != Jogo.Estado.JOGANDO or Mundo.em_interior() or not Jogo.jogador.is_inside_tree():
		return
	var d: Dictionary = ativa.dados
	var dist: float = _distancia_da_cena()
	if d.fase in ["caminho", "cena"] and roteiro == null and dist < MONTA_A:
		_montar_cena()
	if d.fase == "caminho" and roteiro != null and dist < CHEGA_A:
		_chegar()
	elif d.fase == "cena" and roteiro != null and not d.get("chegou", false) and dist < CHEGA_A:
		_apresentar_cena()
	if roteiro != null and d.fase == "cena":
		roteiro.vigiar()


func _montar_cena() -> void:
	var d: Dictionary = ativa.dados
	if int(d.atraso) < 0:
		var passou: int = Relogio.minutos - int(ativa.prazo)
		d.atraso = 0 if passou <= 0 else 1 if passou <= 25 else 2
	d.chegou = false
	roteiro = montar_roteiro(ativa)


## No flagrante as pessoas andam enquanto o jogador chega: vale a mais próxima.
func _distancia_da_cena() -> float:
	var j: Vector3 = Jogo.jogador.global_position
	var dist := j.distance_to(ativa.pos)
	if roteiro != null and ativa.dados.get("origem", "") == "flagrante":
		for id: String in roteiro.atores:
			if roteiro.existe(id):
				dist = minf(dist, j.distance_to(roteiro.onde_esta(id)))
	return dist


func _chegar() -> void:
	var d: Dictionary = ativa.dados
	ativa.estado = "no_local"
	d.fase = "cena"
	d.chegada = Relogio.minutos
	Eventos.ocorrencia_chegada.emit(ativa)
	if int(d.atraso) > 0:
		roteiro.marcar("tempo", 0, "Chegou atrasado")
	_apresentar_cena()


func _apresentar_cena() -> void:
	ativa.dados.chegou = true
	_longe_desde = -1
	roteiro.ao_chegar()


func _vigiar_distancia() -> void:
	if Mundo.em_interior() or Jogo.jogador.global_position.distance_to(ativa.pos) < LONGE_DA_CENA:
		_longe_desde = -1
	elif _longe_desde < 0:
		_longe_desde = Relogio.minutos
		Interface.notificar("Você está saindo da ocorrência sem encerrar.", "ruim")
	elif Relogio.minutos - _longe_desde > DESISTE_LONGE:
		_abandonar("A equipe deixou o local sem encerrar a ocorrência.")


## O roteiro chegou a um desfecho. Chamado por roteiros/base.gd.
func cena_concluida() -> void:
	var presos: Dictionary = roteiro.limpar(true)
	guardar_carros(roteiro.carros)
	roteiro = null
	if ativa.dados.detidos.is_empty():
		_ir_para_bo()
	else:
		_iniciar_conducao(presos)


## Carros da cena que terminou: saem quando ninguém estiver perto.
func guardar_carros(carros: Array) -> void:
	for c in carros:
		if is_instance_valid(c):
			_sobras.append({"no": c, "ate": Relogio.minutos + 60})


func _recolher_sobras(tudo := false) -> void:
	for s in _sobras.duplicate():
		if not is_instance_valid(s.no):
			_sobras.erase(s)
		elif tudo or Relogio.minutos > s.ate or Jogo.jogador.global_position.distance_to(s.no.global_position) > 70.0:
			_sobras.erase(s)
			if Jogo.jogador != null and Jogo.jogador.veiculo == s.no:
				continue
			Veiculos.remover(s.no)


# --- Condução ------------------------------------------------------------------------

func _iniciar_conducao(nos: Dictionary) -> void:
	ativa.dados.fase = "conducao"
	conducao = Conducao.new()
	conducao.preparar(ativa, nos)
	conducao.mudou.connect(_atualizar_conducao)
	add_child(conducao)
	_atualizar_conducao()
	if Mundo.interior_atual == "delegacia":
		_preparar_dp()


func _atualizar_conducao() -> void:
	if conducao == null or _fase() != "conducao":
		return
	if conducao.pendentes() == 0:
		_conducao_terminou()
		return
	var a_pe: Array = conducao.detidos("comigo")
	var porta := Dados.vetor(Dados.lugar("delegacia").porta)
	if a_pe.is_empty():
		Interface.definir_objetivo("Leve o detido ao 98º DP.", porta)
	else:
		Interface.definir_objetivo("Coloque %s na viatura e siga para o 98º DP." % a_pe[0].nome, porta)
	_atualizar_alcas_dp()


func _conducao_terminou() -> void:
	var entregues: int = conducao.detidos("entregue").size()
	var perdidos: int = conducao.detidos("perdido").size()
	conducao.limpar()
	conducao = null
	if perdidos > 0:
		_marca("tecnica", -25, "Perdeu o detido durante a condução")
		ativa.dados.desfecho = int(int(ativa.dados.desfecho) * 0.4)
	_ir_para_bo(entregues > 0)


func _marca(item: String, delta: int, texto: String) -> void:
	ativa.dados.marcas.append({"item": item, "delta": delta, "texto": texto})


func _ao_entrar(id: String) -> void:
	_alcas_dp.clear()
	if id == "delegacia" and _fase() in ["conducao", "bo"]:
		_preparar_dp()


func _preparar_dp() -> void:
	for a in _alcas_dp:
		if is_instance_valid(a):
			a.queue_free()
	_alcas_dp.clear()
	_alca_dp("entrega_preso", _entregar_presos)
	_alca_dp("balcao", abrir_bo)
	_atualizar_alcas_dp()


func _alca_dp(ponto: String, acao: Callable) -> void:
	var cena: Node = Jogo.principal.interior.get_child(-1)
	var marca: Node3D = cena.get_node_or_null("Pontos/" + ponto)
	if marca == null:
		push_error("Ocorrencias: a delegacia não tem o ponto " + ponto)
		return
	var a := Interativo.new()
	a.raio = 1.1
	a.position = Vector3(0, 1.0, -0.5)
	a.acionado.connect(acao.unbind(1))
	a.set_meta("ponto", ponto)
	marca.add_child(a)
	_alcas_dp.append(a)


func _atualizar_alcas_dp() -> void:
	var fase := _fase()
	for a in _alcas_dp:
		if not is_instance_valid(a):
			continue
		if a.get_meta("ponto") == "entrega_preso":
			a.ativo = fase == "conducao"
			a.texto = "Apresentar o detido"
		else:
			a.ativo = fase == "bo"
			a.texto = "Registrar o BO"


func _entregar_presos() -> void:
	if conducao == null:
		return
	if conducao.entregar() == 0:
		Interface.notificar("O detido ficou na viatura, longe daqui. Traga a viatura para a porta.", "ruim")
	elif conducao != null:
		Interface.notificar("Ainda falta trazer outro detido.")


# --- BO ------------------------------------------------------------------------------

func _ir_para_bo(no_balcao := false) -> void:
	var d: Dictionary = ativa.dados
	d.fase = "bo"
	d.no_balcao = no_balcao
	d.bo_desde = Relogio.minutos
	if d.fatos.providencia == "conduzido" and not d.detidos.any(func(x: Dictionary) -> bool: return x.estado != "perdido"):
		d.fatos.providencia = "orientado"
	_campos = []
	_rascunho = {}
	_pendencias = []
	_devolvido = false
	_objetivo_bo()
	if no_balcao:
		_atualizar_alcas_dp()
		return
	# Deixa a última fala terminar antes de a folha subir.
	var g := _geracao
	var id: int = ativa.id
	await get_tree().create_timer(1.5, false).timeout
	if g == _geracao and _fase() == "bo" and ativa.id == id and _tela == null \
			and Jogo.controle_livre() and not Interface.painel_aberto():
		abrir_bo()


func _objetivo_bo() -> void:
	if ativa.dados.no_balcao:
		Interface.definir_objetivo("Registre o BO no balcão da delegacia.", Dados.vetor(Dados.lugar("delegacia").porta))
	else:
		Interface.definir_objetivo("Preencha o BO no talão eletrônico do celular.")


func _garantir_campos() -> void:
	if _campos.is_empty():
		_campos = Bo.montar(ativa, _disparos())
		if _rascunho.is_empty():
			_rascunho = Bo.rascunho(_campos)


func _disparos() -> int:
	return Combate.disparos_da_ocorrencia().size()


func abrir_bo() -> void:
	if _fase() != "bo" or is_instance_valid(_tela):
		return
	_garantir_campos()
	_tela = TelaBo.new(_campos, {"numero": "%06d" % (4100 + int(ativa.id)), "local": ativa.endereco,
		"quando": "%s %s" % [Relogio.texto_data(), Relogio.texto_hora()], "viatura": str(Quartel.turno_atual.get("viatura", "a pé")),
		"pendencias": _pendencias, "avisos": _avisos, "respostas": _rascunho,
		"caderneta": Bo.caderneta(ativa, _disparos()), "falas": ativa.dados.get("caderneta", [])})
	_tela.assinado.connect(_ao_assinar)
	_tela.guardado.connect(_ao_guardar)
	_tela.tree_exiting.connect(_ao_fechar_tela.bind(_tela))
	Interface.abrir_painel(_tela)


func _ao_guardar(respostas: Dictionary) -> void:
	_rascunho = respostas
	Interface.fechar_painel()


## Esc também guarda o rascunho.
func _ao_fechar_tela(tela: Control) -> void:
	if tela == _tela:
		_rascunho = tela.respostas()
		_tela = null
		if _fase() == "bo":
			_objetivo_bo()


func _ao_assinar(respostas: Dictionary) -> void:
	_rascunho = respostas
	_tela = null
	Interface.fechar_painel()
	Audio.tocar("carimbo")
	_conferir_bo(respostas)


## Assina sem tela. Sem respostas, preenche conforme os fatos.
func assinar_bo(respostas: Dictionary = {}) -> void:
	if _fase() != "bo":
		return
	_garantir_campos()
	if is_instance_valid(_tela):
		_tela = null
		Interface.fechar_painel()
	_conferir_bo(respostas if not respostas.is_empty() else Bo.respostas_certas(_campos))


func _conferir_bo(respostas: Dictionary) -> void:
	var r := Bo.avaliar(_campos, respostas)
	# Na primeira vez tudo volta com o que não bate assinalado, sem custo. Insistir é que pesa.
	if r.situacao != "ok" and not _devolvido:
		_devolvido = true
		_pendencias = r.erros
		_avisos = r.avisos
		Interface.notificar("O BO voltou para conferir. O que não bate está em vermelho.", "ruim")
		if not ativa.dados.no_balcao:
			_reabrir_bo.call_deferred()
		return
	_fechar(r)


func _reabrir_bo() -> void:
	if not Interface.painel_aberto():
		abrir_bo()


# --- Nota e encerramento ----------------------------------------------------------------

func _fechar(bo: Dictionary) -> void:
	var d: Dictionary = ativa.dados
	var presos: int = d.detidos.filter(func(x: Dictionary) -> bool: return x.estado in ["entregue", "outra_equipe"]).size()
	if presos > 0 and (bo.situacao == "falso" or (bo.situacao == "incoerente" and bo.erros.size() >= 2)):
		# BO que não se sustenta derruba o flagrante.
		d.desfecho = int(int(d.desfecho) * 0.55)
		_marca("desfecho", -30, "O flagrante foi relaxado por causa do BO")
		_somar_crime(ativa.bairro, 0.15)
	if d.get("comunicada", false) and not _do_radio(d):
		_marca("tecnica", 6, "Avisou o COPOM do que encontrou")
	var r := avaliar(d, bo)
	r.detidos = presos
	var oc := ativa
	if bo.situacao == "falso":
		Carreira.punir("media", "BO em desacordo com os fatos: %s" % bo.avisos[0])
	elif bo.situacao == "sem_bo":
		Carreira.punir("leve", "Ocorrência encerrada sem BO")
	encerrar(r)
	_apresentar_nota(oc, r)


static func _do_radio(d: Dictionary) -> bool:
	return d.get("origem", "radio") == "radio"


## Nota a partir do que ficou anotado: tempo 15%, comunicação 20%, técnica 25%, desfecho 40%, menos os excessos e o BO.
## Sem despacho não há tempo de resposta: os outros três dividem o peso dele.
func avaliar(d: Dictionary, bo: Dictionary) -> Dictionary:
	var itens := {"tempo": [100, 65, 30][clampi(int(d.atraso), 0, 2)], "comunicacao": 60, "tecnica": 55, "desfecho": int(d.desfecho)}
	var melhor := {"delta": 0, "texto": ""}
	var pior := {"delta": 0, "texto": ""}
	for m in d.marcas:
		if m.item in ["comunicacao", "tecnica"]:
			itens[m.item] = clampi(int(itens[m.item]) + int(m.delta), 0, 100)
		if int(m.delta) > int(melhor.delta):
			melhor = m
		if int(m.delta) < int(pior.delta):
			pior = m
	if d.has("nota_radio"):
		itens.comunicacao = roundi(itens.comunicacao * 0.7 + float(d.nota_radio) * 0.3)
	itens.excessos = int(d.excessos)
	var nota: float = itens.comunicacao * 0.2 + itens.tecnica * 0.25 + itens.desfecho * 0.4
	nota = nota + itens.tempo * 0.15 if _do_radio(d) else nota / 0.85
	nota -= itens.excessos * 12.0
	nota -= {"ok": 0.0, "incoerente": 3.0 * bo.erros.size(), "falso": 30.0, "sem_bo": 20.0}[bo.situacao]
	var frases: Array[String] = [d.texto_desfecho]
	if melhor.texto != "":
		frases.append("Bom: %s." % _minuscula(melhor.texto))
	if pior.texto != "":
		frases.append("Pesou contra: %s." % _minuscula(pior.texto))
	elif int(d.atraso) > 0 and _do_radio(d):
		frases.append("Pesou contra: a demora para chegar.")
	if bo.situacao != "ok" and not bo.avisos.is_empty():
		frases.append("BO: " + bo.avisos[0])
	return {"exito": int(d.desfecho) >= 50 and itens.excessos < 3 and bo.situacao != "falso", "nota": clampi(roundi(nota), 0, 100),
		"detidos": 0, "resumo": d.texto_desfecho, "explicacao": " ".join(frases), "itens": itens, "bo": bo.situacao, "abandonada": false}


## Fecha a ocorrência ativa e limpa tudo. Quem encerra de fora pode mandar só {"exito","nota","detidos","resumo"}.
func encerrar(resultado: Dictionary) -> void:
	if ativa.is_empty():
		return
	var oc := ativa
	oc.estado = "encerrada"
	_limpar_cena()
	ativa = {}
	_geracao += 1
	_marcar_proxima(RESPIRO)
	rua.ao_encerrar_ocorrencia()
	if oc.tipo != "conducao":
		_ultimos.append(oc.tipo)
		if _ultimos.size() > 2:
			_ultimos.pop_front()
		_somar_crime(oc.bairro, _gravidade(oc.tipo) * (-0.5 if resultado.get("exito", false) else 1.0))
	_historico.push_front({"natureza": oc.natureza, "endereco": oc.endereco, "data": "%s, %s" % [Relogio.texto_data(), Relogio.texto_hora()],
		"nota": int(resultado.get("nota", 0)), "resumo": resultado.get("explicacao", resultado.get("resumo", ""))})
	_historico = _historico.slice(0, RESUMO_MAX)
	Interface.definir_objetivo("")
	Eventos.ocorrencia_encerrada.emit(oc, resultado)


## Larga a ocorrência aceita. Também é o botão do talão eletrônico.
func abandonar() -> void:
	_abandonar("A equipe deixou a ocorrência para outra viatura.")


func _abandonar(motivo: String, punir := true) -> void:
	if ativa.is_empty():
		return
	var r := {"exito": false, "nota": 10 if punir else 40, "detidos": 0, "resumo": motivo, "explicacao": motivo,
		"itens": {"tempo": 0, "comunicacao": 0, "tecnica": 0, "desfecho": 0, "excessos": int(ativa.get("dados", {}).get("excessos", 0))},
		"bo": "sem_bo", "abandonada": punir}
	if punir:
		Carreira.punir("leve", motivo)
	encerrar(r)
	Interface.notificar(motivo, "ruim")


func _limpar_cena() -> void:
	if roteiro != null:
		if roteiro.ocupado:
			Interface.cancelar_escolha()
		roteiro.limpar(false)
		guardar_carros(roteiro.carros)
		roteiro = null
	if conducao != null:
		conducao.limpar()
		conducao = null
	if is_instance_valid(_tela):
		_tela = null
		Interface.fechar_painel()
	for a in _alcas_dp:
		if is_instance_valid(a):
			a.queue_free()
	_alcas_dp.clear()
	_campos = []
	_rascunho = {}
	_pendencias = []
	_devolvido = false
	_longe_desde = -1


func _apresentar_nota(oc: Dictionary, r: Dictionary) -> void:
	Interface.notificar("Ocorrência encerrada. Nota %d." % r.nota, "bom" if r.exito else "ruim")
	if not mostrar_nota:
		return
	var f: Control = Interface.folha("Ocorrência encerrada", "%s · %s" % [_maiuscula(oc.natureza), oc.endereco], 880.0, 560.0)
	var topo := Estilo.fileira(24)
	topo.add_child(Estilo.campo("Nota", str(r.nota), true))
	for par in [["Tempo", "tempo"], ["Comunicação", "comunicacao"], ["Técnica", "tecnica"], ["Desfecho", "desfecho"], ["Excessos", "excessos"]]:
		if par[1] != "tempo" or _do_radio(oc.dados):
			topo.add_child(Estilo.campo(par[0], str(r.itens[par[1]]), true))
	f.corpo.add_child(topo)
	f.corpo.add_child(Estilo.texto(r.explicacao, "", true))
	if r.detidos > 0:
		f.corpo.add_child(Estilo.texto("Apresentados no distrito: %d." % r.detidos, "Forte", true))
	f.rodape.add_child(Estilo.botao("Voltar à patrulha", Interface.fechar_painel))
	Interface.abrir_painel(f)


# --- Sinais dos outros sistemas ------------------------------------------------------------

func _ao_encerrar_abordagem(alvo: Node3D, r: Dictionary) -> void:
	if envolvido(alvo):
		roteiro.receber_abordagem(roteiro.id_do_no(alvo), r)


func _ao_consultar_placa(placa: String, r: Dictionary) -> void:
	if roteiro != null and roteiro.has_method("placa_consultada"):
		roteiro.placa_consultada(placa, r)
	elif ativa.is_empty() and r.get("situacao", "") in ["roubado", "furtado"]:
		rua.placa_confirmada(placa)


func _ao_ferir(npc: Node3D, autor: Node, ctx: Dictionary) -> void:
	if autor != null and autor == Jogo.jogador and rua.no_flagrante(npc):
		rua.assumir_flagrante()
	if roteiro != null:
		roteiro.pessoa_ferida(npc, autor, ctx)
	elif conducao != null and conducao.nos.values().has(npc) and autor != null and autor == Jogo.jogador:
		ativa.dados.excessos = int(ativa.dados.excessos) + 1
		_marca("tecnica", -20, "Agrediu quem já estava detido")
		if Bo.ORDEM_FORCA.find(ativa.dados.fatos.forca) < 2:
			ativa.dados.fatos.forca = "fisica"


func _ao_matar(npc: Node3D, autor: Node, ctx: Dictionary) -> void:
	if autor != null and autor == Jogo.jogador and rua.no_flagrante(npc):
		rua.assumir_flagrante()
	if roteiro != null:
		roteiro.pessoa_morta(npc, autor, ctx)


func _ao_chegar_apoio(pedido: Dictionary) -> void:
	if roteiro != null and not roteiro.apoio:
		roteiro.apoio = true
		roteiro.marcar("tecnica", 6, "Trabalhou com apoio no local")
	if conducao != null:
		conducao.apoio_chegou(pedido)


func _ao_negar_apoio(pedido: Dictionary) -> void:
	if conducao != null:
		conducao.apoio_negado(pedido)


func _ao_cair_jogador(_motivo: String) -> void:
	rua.encerrar("cancelado")
	_abandonar(SOCORRIDO, false)


func _ao_iniciar_servico(_turno: Dictionary) -> void:
	_proxima = Relogio.minutos + randi_range(35, 90)
	rua.ao_iniciar_servico()


func _ao_encerrar_servico(resumo: Dictionary) -> void:
	rua.encerrar("cancelado")
	for oc in _fila:
		_passar_a_outra(oc)
	_fila.clear()
	if resumo.get("situacao", "") == "baixa":
		# Ferido ou afastado no meio do atendimento: não é abandono.
		_abandonar(SOCORRIDO, false)
	else:
		_abandonar("O turno acabou com a ocorrência em aberto.")
	_oferecendo = {}
	_geracao += 1


# --- Celular ----------------------------------------------------------------------------------

func _criar_app() -> Control:
	var v := Estilo.coluna(14)
	if ativa.is_empty():
		v.add_child(Estilo.texto("Nenhuma ocorrência em aberto.", "", true))
	else:
		v.add_child(Estilo.texto(_maiuscula(ativa.natureza), "Forte", true))
		v.add_child(Estilo.texto(ativa.endereco, "", true))
		if ativa.dados.fase == "bo":
			if ativa.dados.no_balcao:
				v.add_child(Estilo.texto("O BO desta é no balcão do 98º DP.", "Nota", true))
			else:
				v.add_child(Estilo.botao("Preencher o BO", _abrir_bo_do_app, "BotaoLinha"))
		else:
			v.add_child(Estilo.texto(ativa.dados.get("despacho", ativa.dados.get("texto_desfecho", "")), "", true))
			if pode_comunicar():
				v.add_child(Estilo.botao("Avisar o COPOM", _comunicar_do_app, "BotaoLinha"))
			v.add_child(Estilo.botao("Passar para outra equipe", _confirmar_abandono, "BotaoLinha"))
	if not _historico.is_empty():
		v.add_child(Estilo.linha())
		v.add_child(Estilo.texto("Últimas", "Forte"))
		for h in _historico.slice(0, 5):
			v.add_child(Estilo.texto("%s · nota %d" % [_maiuscula(h.natureza), int(h.nota)], "", true))
			v.add_child(Estilo.texto(h.resumo, "Nota", true))
	return v


func _abrir_bo_do_app() -> void:
	Interface.fechar_painel()
	abrir_bo()


func _comunicar_do_app() -> void:
	Interface.fechar_painel()
	comunicar(true)


func _confirmar_abandono() -> void:
	Interface.fechar_painel()
	var g := _geracao
	var i: int = await Interface.escolher("Passar para outra equipe", "Largar uma ocorrência aceita vai para a sua ficha.",
		[{"texto": "Continuar na ocorrência"}, {"texto": "Passar para outra equipe"}], 0.0, true)
	if i == 1 and g == _geracao and not ativa.is_empty():
		abandonar()


static func _maiuscula(t: String) -> String:
	return t.left(1).to_upper() + t.substr(1)


static func _minuscula(t: String) -> String:
	return t.left(1).to_lower() + t.substr(1)


# --- Partida ------------------------------------------------------------------------------------

## Some com tudo sem contar como abandono (fim de jogo, volta ao menu, antes de carregar).
func _descartar() -> void:
	_geracao += 1
	rua.descartar()
	_limpar_cena()
	ativa = {}
	_oferecendo = {}
	_fila.clear()
	for s in _sobras:
		if is_instance_valid(s.no):
			s.no.queue_free()
	_sobras.clear()


func novo_jogo() -> void:
	_descartar()
	rua.novo_jogo()
	_proximo_id = 1
	_proxima = 0
	_recente = {}
	_fundo = []
	_historico = []
	_ultimos = []


## O que estava na rua volta assim: a caminho continua a caminho; na cena, ela recomeça da chegada, igual e com o mesmo atraso;
## detidos voltam ao lado do policial (ou já na viatura); BO em aberto continua em aberto.
func exportar() -> Dictionary:
	var a := ativa.duplicate(true)
	if a.has("pos"):
		a.pos = [a.pos.x, a.pos.y, a.pos.z]
	return {"ativa": a, "proximo_id": _proximo_id, "proxima": _proxima, "recente": _recente, "fundo": _fundo,
		"historico": _historico, "ultimos": _ultimos, "rascunho": _rascunho, "rua": rua.exportar()}


func importar(d: Dictionary) -> void:
	novo_jogo()
	_proximo_id = int(d.get("proximo_id", 1))
	_proxima = int(d.get("proxima", 0))
	_recente = d.get("recente", {})
	_historico = d.get("historico", [])
	rua.importar(d.get("rua", {}))
	_ultimos = d.get("ultimos", [])
	for f in d.get("fundo", []):
		f.inicio = int(f.inicio)
		f.fim = int(f.fim)
		_fundo.append(f)
	var a: Dictionary = d.get("ativa", {})
	if a.is_empty():
		return
	a.pos = Dados.vetor(a.pos)
	for k in ["id", "prioridade", "criada", "prazo"]:
		a[k] = int(a[k])
	for k in ["semente", "atraso", "chegada", "desfecho", "excessos", "bo_desde", "aceita_em"]:
		if a.dados.has(k):
			a.dados[k] = int(a.dados[k])
	ativa = a
	_rascunho = d.get("rascunho", {})


func _ao_iniciar(novo: bool) -> void:
	if novo:
		return
	match _fase():
		"caminho", "cena":
			ativa.dados.chegou = false
			Interface.definir_objetivo("%s em %s." % [_maiuscula(ativa.natureza), ativa.endereco], ativa.pos)
		"conducao":
			# Os corpos não vão para o save: Conducao recria quem estava a pé.
			_iniciar_conducao({})
		"bo":
			var rascunho := _rascunho
			_objetivo_bo()
			_rascunho = rascunho
			if Mundo.interior_atual == "delegacia":
				_preparar_dp()
