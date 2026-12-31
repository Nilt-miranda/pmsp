extends Node
## CONTRATO do agente `operacoes`: blitz (21h–01h), ROCAM (motos, perseguição).
##
## A blitz começa sozinha às 21h quando o turno tem posto "blitz" (campo opcional "ponto") e acaba às 01h.
## A ROCAM começa com o serviço quando o posto é "rocam". O fim do serviço encerra as duas.
## Resumo em Eventos.operacao_encerrada: {"nota": 0..100, "texto": String, "completa": bool, contadores...}.

const Regras := preload("res://operacoes/regras.gd")
const Controle := preload("res://operacoes/controle.gd")
const Blitz := preload("res://operacoes/blitz.gd")
const Rocam := preload("res://operacoes/rocam.gd")
const Perseguicao := preload("res://operacoes/perseguicao.gd")
const Painel := preload("res://operacoes/painel.gd")
const DIST_RESTO := 65.0

var atual := "" ## "", "blitz", "rocam"

var _controle: Node
var _perseguicao: Node
var _painel: Control
var _restos := [] ## Veículos e pessoas que ficaram na rua depois de uma prisão; somem fora da vista.
var _salvo := {}


func _ready() -> void:
	Eventos.jogo_iniciado.connect(_ao_iniciar_jogo)
	Eventos.servico_iniciado.connect(_ao_iniciar_servico)
	Eventos.servico_encerrado.connect(func(_r: Dictionary) -> void: encerrar())
	Eventos.fim_de_jogo.connect(func(_m: String) -> void: _limpar())
	Relogio.minuto_passou.connect(_ao_passar_minuto)
	Interface.registrar_bloqueio_salvar("operacoes", func() -> String:
		return "Termine o acompanhamento antes de salvar." if _perseguicao else "")


# ---------- Contrato ----------

## Começa já. Sem ponto (ou com id desconhecido), sorteia um dos pontos do mapa.
func iniciar_blitz(ponto: String = "") -> void:
	if not _pode_iniciar():
		return
	var ids: Array = Dados.mapa().blitz.map(func(b: Dictionary) -> String: return b.id)
	atual = "blitz"
	_nova_blitz()
	_controle.iniciar(ponto if ponto in ids else ids.pick_random())


func iniciar_rocam() -> void:
	if not _pode_iniciar():
		return
	if not Carreira.pode_rocam():
		Interface.notificar("A ROCAM ainda não é para você. Falta ponto na carreira.")
		return
	atual = "rocam"
	_controle = _novo(Rocam)
	_controle.acabou.connect(_ao_acabar)
	_controle.iniciar()
	Eventos.operacao_iniciada.emit("rocam")


## Encerra antes da hora (fim de turno). Sem operação em curso, não faz nada.
func encerrar() -> void:
	_fechar(false)


## O jogador (tecla F) pergunta aqui antes de abordar pela mira. true = a operação cuidou da tecla.
func usar_tecla_abordar() -> bool:
	if _perseguicao and _perseguicao.usar_tecla():
		return true
	return _controle != null and _controle.usar_tecla()


func em_perseguicao() -> bool:
	return _perseguicao != null and _perseguicao.fase == "fuga"


## Controlador em curso (blitz ou ROCAM) e perseguição em curso, ou null. Só leitura.
func controle() -> Node:
	return _controle


func perseguicao() -> Node:
	return _perseguicao


func classificar_bafometro(mg_l: float) -> Dictionary:
	return Regras.classificar_bafometro(mg_l)


## Conduz a perseguição até o fim. info: {"motivo", "natureza", "roubado", "condutor": npc ou null}.
## Devolve {"desfecho": "rendicao"|"queda"|"fuga"|"abortada"|"cancelada", "preso", "boa_decisao", "placa", ...}.
func perseguir(fugitivo: Node3D, viatura: Node3D, info: Dictionary) -> Dictionary:
	if _perseguicao or not is_instance_valid(fugitivo):
		return {"desfecho": "cancelada", "preso": false, "boa_decisao": false, "placa": ""}
	var p := _novo(Perseguicao)
	_perseguicao = p
	p.iniciar(fugitivo, viatura, info)
	var r: Dictionary = await p.terminou
	if _perseguicao == p:
		_perseguicao = null
	return r


# ---------- Início e fim ----------

func _pode_iniciar() -> bool:
	return atual == "" and Jogo.jogador != null and Jogo.principal != null and Jogo.principal.exterior != null


## O aviso geral sai quando a equipe chega ao ponto: é aí que os colegas descem da viatura.
func _nova_blitz() -> void:
	_controle = _novo(Blitz)
	_controle.acabou.connect(_ao_acabar)
	_controle.no_ponto.connect(func() -> void: Eventos.operacao_iniciada.emit("blitz"))


func _novo(tipo: GDScript) -> Node:
	var c: Node = tipo.new()
	add_child(c)
	if _painel == null:
		_painel = Painel.new()
		Interface.registrar_hud("operacao", _painel, "inf_esq")
	return c


func _ao_iniciar_servico(turno: Dictionary) -> void:
	if turno.get("posto", "") == "rocam":
		iniciar_rocam()
	_conferir_blitz()


func _ao_passar_minuto(_m: int) -> void:
	_recolher_restos()
	if atual == "" and Quartel.em_servico:
		_conferir_blitz()


## Sexta e sábado, das 21h à 01h. Entrar depois da meia-noite ainda vale, até 00h30.
static func na_hora_da_blitz(minutos: int) -> bool:
	var no_dia := minutos % 1440
	var dia := (minutos / 1440) % 7 # o dia 0 do jogo é uma terça-feira
	if no_dia >= 21 * 60:
		return dia in [3, 4]
	return no_dia < 30 and dia in [4, 5]


func _conferir_blitz() -> void:
	if atual != "" or Quartel.turno_atual.get("posto", "") != "blitz":
		return
	if not na_hora_da_blitz(Relogio.minutos) or Quartel.turno_atual.get("blitz_feita", false):
		return
	if not Ocorrencias.ativa.is_empty() or Mundo.em_interior():
		return
	iniciar_blitz(Quartel.turno_atual.get("ponto", ""))


func _ao_acabar(completa: bool) -> void:
	_fechar(completa)


func _fechar(completa: bool) -> void:
	if atual == "" or _controle == null:
		return
	var qual := atual
	var resumo: Dictionary = _controle.resumo(completa)
	if qual == "blitz":
		Quartel.turno_atual.blitz_feita = true
	_limpar()
	if resumo.nota >= 50:
		Carreira.pontuar(roundi((resumo.nota - 40) / 4.0), "Blitz" if qual == "blitz" else "Patrulha da ROCAM")
	Eventos.operacao_encerrada.emit(qual, resumo)
	if completa and Jogo.estado == Jogo.Estado.JOGANDO:
		Interface.escolher("Fim da blitz: nota %d" % resumo.nota, resumo.texto, [{"texto": "Voltar ao serviço"}])


## Tira tudo da cena sem emitir nada (carregar save, fim de jogo, fim de operação).
func _limpar() -> void:
	atual = ""
	for c in [_perseguicao, _controle]:
		if is_instance_valid(c):
			c.desmontar()
	_perseguicao = null
	_controle = null
	for r in _restos:
		if is_instance_valid(r):
			r.queue_free()
	_restos = []


func guardar_restos(veiculos: Array, pessoas: Array) -> void:
	for n in veiculos + pessoas:
		if is_instance_valid(n):
			_restos.append(n)


func _recolher_restos() -> void:
	if _restos.is_empty() or Jogo.jogador == null or _perseguicao:
		return
	for n in _restos.duplicate():
		if not is_instance_valid(n):
			_restos.erase(n)
		elif Controle.dist_plana(n.global_position, Jogo.jogador.global_position) > DIST_RESTO and Jogo.jogador.get("veiculo") != n:
			_restos.erase(n)
			n.queue_free()


# ---------- Gravação ----------

func novo_jogo() -> void:
	_limpar()
	_salvo = {}


func exportar() -> Dictionary:
	if _controle == null:
		return _salvo if atual != "" else {"atual": ""}
	return {"atual": atual, "controle": _controle.exportar()}


func importar(d: Dictionary) -> void:
	_limpar()
	_salvo = d if d.get("atual", "") != "" else {}


## A cena só existe depois de montada: a operação salva é refeita aqui. Perseguição em curso não é salva.
func _ao_iniciar_jogo(novo: bool) -> void:
	if novo or _salvo.is_empty() or not Quartel.em_servico:
		_salvo = {}
		return
	var s := _salvo
	_salvo = {}
	if not _pode_iniciar():
		return
	atual = s.atual
	if atual == "blitz":
		_nova_blitz()
		_controle.iniciar(s.controle.ponto, s.controle)
	else:
		_controle = _novo(Rocam)
		_controle.acabou.connect(_ao_acabar)
		_controle.iniciar(s.controle)
		Eventos.operacao_iniciada.emit("rocam")
