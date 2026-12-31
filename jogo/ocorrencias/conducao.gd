extends Node
## Leva os detidos da cena até a delegacia: a pé atrás do policial, no compartimento da viatura, ou com outra equipe.
## O que vale é oc.dados.detidos ([{"id","nome","ficha","estado"}]); os nós são só o corpo deles e podem não existir
## (depois de carregar um save, por exemplo).
## estado: comigo, viatura, entregue, outra_equipe, perdido

signal mudou()

const Interativo := preload("res://comum/componentes/interativo.gd")
const ALCANCE_VIATURA := 14.0
const PERDE_A_PE := 45.0
const PERTO_DO_DP := 60.0
const MOTIVO_APOIO := "condução de detido"

var oc: Dictionary
var nos := {} ## id -> NPC
var _alca_viatura: Area3D
var _viatura: Node3D
var _alcas := {} ## id -> alça para pedir outra viatura
var _pediu_apoio := false
var _espera := 0.0


func preparar(a_oc: Dictionary, os_nos: Dictionary) -> void:
	oc = a_oc
	nos = os_nos
	for det in detidos("comigo"):
		_seguir(det)


func _seguir(det: Dictionary) -> void:
	var n: Variant = nos.get(det.id)
	if is_instance_valid(n):
		n.seguir(Jogo.jogador)
		if not _alcas.has(det.id):
			var a := Interativo.new()
			a.raio = 1.1
			a.texto = "Pedir viatura para levar " + det.nome
			a.acionado.connect(_pedir_apoio.unbind(1))
			n.add_child(a)
			a.position = Vector3.UP
			a.ativo = false
			_alcas[det.id] = a


func detidos(estado: String) -> Array:
	return oc.dados.detidos.filter(func(det: Dictionary) -> bool: return det.estado == estado)


func pendentes() -> int:
	return detidos("comigo").size() + detidos("viatura").size()


func _process(delta: float) -> void:
	_espera -= delta
	if _espera > 0.0 or Jogo.jogador == null or Jogo.estado != Jogo.Estado.JOGANDO:
		return
	_espera = 0.25
	_vigiar_a_pe()
	_vigiar_viatura()


func _vigiar_a_pe() -> void:
	if Mundo.em_interior():
		return
	var j := Jogo.jogador
	for det in detidos("comigo"):
		var n: Variant = nos.get(det.id)
		if not is_instance_valid(n):
			_recriar(det)
			continue
		if n.estado == "morto":
			_marcar(det, "perdido")
			continue
		if j.veiculo != null and j.veiculo.ficha.modelo.begins_with("viatura") and n.global_position.distance_to(j.veiculo.global_position) < ALCANCE_VIATURA:
			embarcar(det, j.veiculo)
			continue
		if n.global_position.distance_to(j.global_position) > PERDE_A_PE:
			Interface.notificar("%s ficou para trás e sumiu na rua." % det.nome, "ruim")
			Populacao.liberar(n)
			nos.erase(det.id)
			_marcar(det, "perdido")


## Save carregado no meio da condução: o detido reaparece ao lado do policial.
func _recriar(det: Dictionary) -> void:
	var j := Jogo.jogador
	var f: Dictionary = det.ficha.duplicate(true)
	var n: Node3D = Populacao.criar(f, j.global_position + j.global_basis.z * 1.4, "ocorrencia")
	if n:
		n.algemar()
		nos[det.id] = n
		_seguir(det)


func _vigiar_viatura() -> void:
	var v := viatura_perto(Jogo.jogador.global_position, 60.0)
	var a_pe := detidos("comigo")
	for id in _alcas:
		if is_instance_valid(_alcas[id]):
			_alcas[id].ativo = v == null and not _pediu_apoio
	if v != _viatura or not is_instance_valid(_alca_viatura):
		_viatura = v
		if is_instance_valid(_alca_viatura):
			_alca_viatura.queue_free()
		_alca_viatura = null
		if v:
			_alca_viatura = Interativo.new()
			_alca_viatura.raio = 1.3
			_alca_viatura.acionado.connect(_embarcar_proximo.unbind(1))
			v.add_child(_alca_viatura)
			_alca_viatura.position = Vector3(0, 1.0, 2.6)
	if is_instance_valid(_alca_viatura):
		_alca_viatura.ativo = not a_pe.is_empty()
		if not a_pe.is_empty():
			_alca_viatura.texto = "Colocar %s na viatura" % a_pe[0].nome


func viatura_perto(pos: Vector3, raio: float) -> Node3D:
	var melhor: Node3D = null
	for v in Veiculos.perto(pos, raio):
		if v.ficha.modelo.begins_with("viatura") and (melhor == null
				or v.global_position.distance_to(pos) < melhor.global_position.distance_to(pos)):
			melhor = v
	return melhor


func _embarcar_proximo() -> void:
	var a_pe := detidos("comigo")
	if not a_pe.is_empty() and is_instance_valid(_viatura):
		embarcar(a_pe[0], _viatura)


func embarcar(det: Dictionary, v: Node3D) -> void:
	var n: Variant = nos.get(det.id)
	if is_instance_valid(n):
		n.parar()
		if not v.entrar(n, "preso"):
			# O compartimento leva dois, mas o assento é um só: o segundo vai sem corpo visível.
			n.queue_free()
			nos.erase(det.id)
	_marcar(det, "viatura")


func _marcar(det: Dictionary, estado: String) -> void:
	det.estado = estado
	mudou.emit()


func _pedir_apoio() -> void:
	if _pediu_apoio:
		return
	_pediu_apoio = true
	oc.dados.apoio_ate = Relogio.minutos + 60
	Copom.pedir_apoio(MOTIVO_APOIO, 2)


func apoio_chegou(pedido: Dictionary) -> void:
	if _pediu_apoio and pedido.get("motivo", "") == MOTIVO_APOIO:
		_entregar_a_outra()


func apoio_negado(pedido: Dictionary) -> void:
	if _pediu_apoio and pedido.get("motivo", "") == MOTIVO_APOIO:
		_pediu_apoio = false
		Interface.notificar("Sem viatura agora. Leve a pé ou peça de novo daqui a pouco.", "ruim")


## Rede de segurança: pedido que o rádio perdeu volta a ficar disponível.
func minuto() -> void:
	if _pediu_apoio and Relogio.minutos > int(oc.dados.get("apoio_ate", 0)):
		_pediu_apoio = false


func _entregar_a_outra() -> void:
	_pediu_apoio = false
	Interface.notificar("A outra equipe levou os detidos para o 98º DP.", "bom")
	for det in detidos("comigo"):
		_sumir(det.id)
		det.estado = "outra_equipe"
	mudou.emit()


## Quem está com o policial ou numa viatura parada perto da delegacia pode ser entregue agora.
func pode_entregar(det: Dictionary) -> bool:
	if det.estado == "comigo":
		return true
	if det.estado != "viatura":
		return false
	var n: Variant = nos.get(det.id)
	if not is_instance_valid(n):
		return true
	return n.global_position.distance_to(Dados.vetor(Dados.lugar("delegacia").porta)) < PERTO_DO_DP


## Entrega no balcão de presos. Devolve quantos foram entregues.
func entregar() -> int:
	var quantos := 0
	for det in oc.dados.detidos:
		if pode_entregar(det):
			_sumir(det.id)
			det.estado = "entregue"
			quantos += 1
	if quantos > 0:
		mudou.emit()
	return quantos


func _sumir(id: String) -> void:
	var n: Variant = nos.get(id)
	if is_instance_valid(n):
		for v in Veiculos.perto(n.global_position, 8.0):
			if v.ocupantes.has(n):
				v.sair(n)
		n.queue_free()
	nos.erase(id)
	_alcas.erase(id)


## Fim da ocorrência sem entrega (abandono, fim de partida): os detidos são soltos.
func limpar() -> void:
	if is_instance_valid(_alca_viatura):
		_alca_viatura.queue_free()
	for id in _alcas:
		if is_instance_valid(_alcas[id]):
			_alcas[id].queue_free()
	for id in nos.keys():
		_sumir(id)
	set_process(false)
	queue_free()
