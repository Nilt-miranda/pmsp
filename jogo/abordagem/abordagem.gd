extends Node
## CONTRATO do agente `abordagem`: abordar pessoas e veículos, conversa, busca, algema, decisão.
## Regras da conversa em conversa.gd; o que aparece no mundo e na tela em sessao.gd; motivos e achados em fatos.gd.

const Sessao := preload("res://abordagem/sessao.gd")
## Reabordar a mesma pessoa antes disto, sem fato novo, conta contra.
const LEMBRANCA_MINUTOS := 360

var em_andamento := false
## Pausas entre falas: 1 = normal, 0 = sem pausa (simulações em teste).
var ritmo := 1.0

var _atual: Sessao
## id da pessoa ou placa -> {"minuto": int, "fatos": int}
var _lembradas := {}
## placa -> resultado irregular já ouvido no rádio
var _placas := {}
## id do nó -> true: carros que fugiram de verdade e ainda não pararam
var _fugas := {}


func _ready() -> void:
	Eventos.placa_consultada.connect(_ao_consultar_placa)
	Eventos.jogo_iniciado.connect(func(_novo: bool) -> void: _abandonar())
	Interface.registrar_bloqueio_salvar("abordagem", func() -> String: return "Termine a abordagem antes de salvar." if em_andamento else "")


## Tecla F com alguém/veículo na mira chama isto. alvo: nó de NPC ou de veículo.
## contexto: {"ocorrencia": oc, "motivo": String, "blitz": bool} e, opcionais, "fundada" (há motivo real para busca),
##   "autor" (já apontado como autor), "infracao" ("detido"|"autuado"|""), "condutor" (NPC de um veículo já parado).
## Devolve {"decisao": "liberado"|"detido"|"autuado"|"fugiu"|"luta", "correto": bool, "excessos": int, "achados": []}
##   e mais: excessos_lista [{tipo, texto, gravidade}] (com "ja_punido": true quando o Combate já puniu), avaliacao
##   "correta"|"exagerada"|"omissa", explicacao, reclamacao, tratamento 0..100, motivo, observado, provas, medidas, bairro,
##   a_paisana, blitz, condutor, desembarcou, veiculo.
## "cancelada": true = não houve abordagem (desistiu, só observou, chamou o 190); nesse caso nenhum sinal é emitido.
func abordar(alvo: Node3D, contexto: Dictionary = {}) -> Dictionary:
	if em_andamento or not is_instance_valid(alvo) or not is_instance_valid(Jogo.jogador) or Jogo.estado != Jogo.Estado.JOGANDO:
		return _cancelada()
	if Combate.has_method("em_cena_refem") and Combate.call("em_cena_refem", alvo):
		await Combate.call("negociar")
		return _cancelada()
	var c := _completar(alvo, contexto)
	var s := Sessao.new(alvo, c, self)
	em_andamento = true
	_atual = s
	var r: Dictionary = await s.conduzir()
	if s.morta:
		return _cancelada() # outra partida começou enquanto isto esperava; não toque em mais nada
	Jogo.destravar("abordagem")
	_atual = null
	em_andamento = false
	if s.anunciada:
		var a: Node3D = alvo if is_instance_valid(alvo) else null
		Eventos.abordagem_encerrada.emit(a, r)
		_encaminhar_preso(r, c)
	return r


## Última consulta irregular ouvida para esta placa ({} se não houve).
func consulta_da_placa(placa: String) -> Dictionary:
	return _placas.get(placa.to_upper(), {})


## Já foi abordado há pouco e nada mudou desde então?
func e_reabordagem(chave: String, fatos: int) -> bool:
	var l: Dictionary = _lembradas.get(chave, {})
	return not l.is_empty() and Relogio.minutos - int(l.minuto) < LEMBRANCA_MINUTOS and fatos <= int(l.fatos)


func lembrar(chave: String, fatos: int) -> void:
	for k in _lembradas.keys():
		if Relogio.minutos - int(_lembradas[k].minuto) >= LEMBRANCA_MINUTOS:
			_lembradas.erase(k)
	_lembradas[chave] = {"minuto": Relogio.minutos, "fatos": fatos}


## Carro que acabou de fugir. Devolve false se essa fuga já era conhecida. avisar: diz ao jogador quando ela terminar.
func acompanhar_fuga(v: Node3D, avisar: bool) -> bool:
	var id := v.get_instance_id()
	if _fugas.has(id):
		return false
	if v.has_signal("fuga_encerrada"):
		_fugas[id] = true
		v.connect("fuga_encerrada", _ao_terminar_fuga.bind(v, avisar), CONNECT_ONE_SHOT)
	return true


func _ao_terminar_fuga(como: String, v: Node3D, avisar: bool) -> void:
	_fugas.erase(v.get_instance_id())
	if not avisar or em_andamento: # com abordagem aberta, quem fala é ela
		return
	if como == "escapou":
		Interface.notificar("O carro placa %s escapou." % v.ficha.get("placa", ""), "ruim")
	else:
		Interface.notificar("O carro que fugia parou: %s. Vá até a janela do motorista." % Mundo.endereco_em(v.global_position), "bom")


func _cancelada() -> Dictionary:
	return {"decisao": "liberado", "correto": true, "excessos": 0, "achados": [], "cancelada": true}


func _completar(alvo: Node3D, contexto: Dictionary) -> Dictionary:
	var c := contexto.duplicate()
	if c.is_empty() and Ocorrencias.has_method("envolvido") and Ocorrencias.call("envolvido", alvo):
		c = Ocorrencias.call("contexto_de", alvo).duplicate()
	return c


## Fora de ocorrência e de blitz ninguém está esperando o preso: Ocorrencias assume a condução.
func _encaminhar_preso(r: Dictionary, contexto: Dictionary) -> void:
	if r.decisao != "detido" or contexto.get("blitz", false) or not contexto.get("ocorrencia", {}).is_empty():
		return
	var preso: Variant = r.get("condutor")
	if not is_instance_valid(preso) or not Ocorrencias.has_method("conduzir_ao_dp"):
		return
	var opcoes := {}
	if r.provas.has("veículo produto de crime"):
		opcoes.placa = r.veiculo.get("placa", "")
	var objetos: Array = r.achados.filter(func(a: Dictionary) -> bool: return a.ilicito).map(func(a: Dictionary) -> String: return a.nome)
	opcoes.objetos = objetos
	Ocorrencias.call_deferred("conduzir_ao_dp", preso, _natureza(r), "%s Motivo da abordagem: %s." % [r.explicacao, r.motivo.to_lower()], opcoes)


## Nome do crime para o BO, do mais grave para o mais leve.
func _natureza(r: Dictionary) -> String:
	var ids: Array = r.achados.map(func(a: Dictionary) -> String: return a.id)
	if r.provas.has("mandado de prisão"):
		return "captura de procurado"
	if ids.has("revolver") or ids.has("pistola"):
		return "porte ilegal de arma"
	if ids.has("porcoes_venda"):
		return "tráfico de drogas"
	if r.provas.has("veículo produto de crime") or ids.has("celular_roubado") or ids.has("objeto_furtado"):
		return "receptação"
	if r.provas.has("identificação adulterada"):
		return "adulteração de veículo"
	if ids.has("documento_falso"):
		return "uso de documento falso"
	if r.provas.has("resistência"):
		return "resistência"
	return "averiguação de pessoa" if r.provas.is_empty() else str(r.provas[0])


func _ao_consultar_placa(placa: String, resultado: Dictionary) -> void:
	var p := str(resultado.get("placa", placa)).to_upper()
	if str(resultado.get("situacao", "regular")) == "regular":
		_placas.erase(p)
	else:
		_placas[p] = resultado.duplicate()


func _abandonar() -> void:
	if _atual:
		_atual.morta = true
	_atual = null
	em_andamento = false


func novo_jogo() -> void:
	_abandonar()
	_lembradas.clear()
	_placas.clear()
	_fugas.clear()


func exportar() -> Dictionary:
	return {"lembradas": _lembradas.duplicate(true), "placas": _placas.duplicate(true)}


func importar(d: Dictionary) -> void:
	_abandonar()
	_lembradas = d.get("lembradas", {}).duplicate(true)
	_placas = d.get("placas", {}).duplicate(true)
