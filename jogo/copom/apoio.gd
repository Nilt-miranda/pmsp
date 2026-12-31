extends Node
## Apoio de verdade: escolhe a viatura, conta o tempo, traz o carro pela rua e desembarca os PMs.
##
## pedido = {"id", "motivo", "prioridade", "pos", "endereco", "bairro", "qth_certo", "canal": "radio"|"190",
##   "viaturas": [prefixos], "estado", "deslocada": bool, "desde", "chega_em", "no_local_em" (minutos de jogo),
##   "carros": [nós], "pms": [nós]}
## estado: "espera", "a_caminho", "no_local", "perdido" (QTH errado), "negado", "encerrado".

const ESPERA_MAX := 25
const CONFIRMA_MAX := 25
## Minutos no local, sem ocorrência ativa, até a equipe voltar para a patrulha.
const PERMANENCIA := 40
const PM_POR_VIATURA := 2

var pedidos: Array = []
var _proximo_id := 1


func _ready() -> void:
	Relogio.minuto_passou.connect(_ao_passar_minuto)
	Eventos.ocorrencia_encerrada.connect(_ao_encerrar_ocorrencia)


func zerar() -> void:
	pedidos.clear()


## Registra o pedido e já empenha quem houver. qth: {"pos", "endereco", "certo", "atraso"}.
func pedir(motivo: String, prioridade: int, qth: Dictionary, canal: String = "radio") -> Dictionary:
	var p := {"id": _proximo_id, "motivo": motivo, "prioridade": clampi(prioridade, 1, 3), "pos": qth.pos, "endereco": qth.endereco,
		"bairro": Mundo.bairro_em(qth.pos), "qth_certo": qth.certo, "canal": canal, "viaturas": [], "estado": "espera",
		"deslocada": false, "desde": Relogio.minutos, "chega_em": 0, "no_local_em": 0, "carros": [], "pms": []}
	_proximo_id += 1
	Eventos.apoio_solicitado.emit(p)
	if not _empenhar(p, int(qth.get("atraso", 0))):
		if not p.espera:
			p.estado = "negado"
			_avisar_negado.call_deferred(p)
			return p
	pedidos.append(p)
	return p


func _avisar_negado(p: Dictionary) -> void:
	Copom.apoio_negado.emit(p)


func _empenhar(p: Dictionary, atraso: int = 0) -> bool:
	var r: Dictionary = Copom.efetivo.escolher(p.pos, p.prioridade)
	p["espera"] = r.espera
	if r.viaturas.is_empty():
		return false
	p.viaturas = r.viaturas.map(func(v: Dictionary) -> String: return v.prefixo)
	p.deslocada = r.deslocada
	p.estado = "a_caminho"
	p.chega_em = Relogio.minutos + Copom.efetivo.tempo(r.viaturas[0].distancia, p.prioridade) + atraso + (8 if r.deslocada else 0)
	for prefixo in p.viaturas:
		Copom.efetivo.empenhadas[prefixo] = Relogio.minutos + 180
	return true


## Minutos de jogo até a chegada.
func falta(p: Dictionary) -> int:
	return maxi(1, int(p.chega_em) - Relogio.minutos)


## "57214 e 57215"
func nomes(p: Dictionary) -> String:
	return " e ".join(PackedStringArray(p.viaturas.map(Copom.curto)))


func tem_ativo() -> bool:
	return pedidos.any(func(p: Dictionary) -> bool: return p.canal == "radio")


func a_caminho(motivo: String) -> bool:
	return pedidos.any(func(p: Dictionary) -> bool: return p.motivo == motivo and p.estado in ["a_caminho", "espera"])


## O jogador informou outro QTH: quem estava indo para o lugar errado corrige. Devolve o pedido corrigido ou {}.
func corrigir_qth(qth: Dictionary) -> Dictionary:
	for p in pedidos:
		if p.canal != "radio" or p.estado == "no_local" or p.pos.distance_to(qth.pos) < 40.0:
			continue
		var antes: Vector3 = p.pos
		p.pos = qth.pos
		p.endereco = qth.endereco
		p.qth_certo = qth.certo
		p.bairro = Mundo.bairro_em(qth.pos)
		if p.estado == "espera":
			continue
		var sobra := maxi(0, int(p.chega_em) - Relogio.minutos)
		p.estado = "a_caminho"
		p.chega_em = Relogio.minutos + sobra + Copom.efetivo.tempo(Copom.efetivo.percurso(antes, p.pos), p.prioridade)
		for c in _carros(p):
			c.dirigir_ate(p.pos, {"urgente": p.prioridade >= 3})
		return p
	return {}


## Libera todo o apoio pedido pelo rádio. Devolve os nomes falados.
func dispensar() -> String:
	var quem := PackedStringArray()
	for p in pedidos.duplicate():
		if p.canal == "radio":
			if not p.viaturas.is_empty():
				quem.append(nomes(p))
			_retirar(p)
	return " e ".join(quem) if not quem.is_empty() else "Viatura"


func _ao_passar_minuto(_m: int) -> void:
	if Jogo.jogador == null:
		return
	for p in pedidos.duplicate():
		match p.estado:
			"espera": _tentar_de_novo(p)
			"a_caminho": _acompanhar(p)
			"perdido":
				if Relogio.minutos - int(p.no_local_em) > CONFIRMA_MAX:
					_falar_copom(p, "apoio_cancelado")
					_retirar(p)
					Copom.apoio_negado.emit(p)
			"no_local":
				if Ocorrencias.ativa.is_empty() and Relogio.minutos - int(p.no_local_em) > PERMANENCIA:
					_retirar(p)


func _tentar_de_novo(p: Dictionary) -> void:
	if _empenhar(p):
		_falar_copom(p, "apoio_vai")
	elif Relogio.minutos - int(p.desde) > ESPERA_MAX:
		_falar_copom(p, "apoio_desistiu")
		pedidos.erase(p)
		p.estado = "negado"
		Copom.apoio_negado.emit(p)


func _acompanhar(p: Dictionary) -> void:
	var resta := int(p.chega_em) - Relogio.minutos
	# O carro aparece a uns 110 m, longe da vista, no tempo de percorrer o trecho final.
	if p.carros.is_empty() and resta <= 6:
		_trazer_carros(p)
	if resta > 0:
		return
	var carros := _carros(p)
	var encostou := carros.any(func(c: Node3D) -> bool: return c.global_position.distance_to(p.pos) < 25.0 and c.parado())
	# Sem carro na cena (rua congelada, jogador em interior) vale o relógio; preso no trânsito, a equipe chega a pé.
	if carros.is_empty() or encostou or Mundo.em_interior() or resta < -12:
		_chegar(p)


func _trazer_carros(p: Dictionary) -> void:
	for i in p.viaturas.size():
		var recuo: float = 8.0 + i * 8.0 if Mundo.em_interior() else 110.0 + i * 18.0
		var partida: Transform3D = Veiculos.ponto_de_partida(p.pos, recuo)
		var c: Node3D = Veiculos.criar("viatura_duster" if hash(p.viaturas[i]) % 3 else "viatura_sw4", partida, {"prefixo": p.viaturas[i]})
		if c == null:
			continue
		p.carros.append(c)
		c.ligar_giroflex(p.prioridade >= 2)
		c.dirigir_ate(p.pos, {"urgente": p.prioridade >= 3})


func _chegar(p: Dictionary) -> void:
	p.no_local_em = Relogio.minutos
	var quem: String = Copom.curto(p.viaturas[0])
	for c in _carros(p):
		c.apagar_emergencia()
	if Copom.posicao_jogador().distance_to(p.pos) > 60.0:
		p.estado = "perdido"
		if p.canal == "radio":
			Copom.na_rede(quem, "apoio_perdido")
			_falar_copom(p, "apoio_confirma")
		return
	p.estado = "no_local"
	_desembarcar(p)
	if p.canal == "radio":
		Copom.na_rede(quem, "apoio_chegou")
	Eventos.apoio_chegou.emit(p)


func _desembarcar(p: Dictionary) -> void:
	var carros := _carros(p)
	for i in p.viaturas.size() * PM_POR_VIATURA:
		var lado := 1.7 if i % 2 == 0 else -1.7
		var onde: Vector3
		if Mundo.em_interior():
			onde = Jogo.jogador.global_position + Jogo.jogador.global_basis * Vector3(lado * 0.5, 0.05, 1.2 + i * 0.5)
		elif i / PM_POR_VIATURA < carros.size():
			onde = carros[i / PM_POR_VIATURA].global_transform * Vector3(lado, 0.2, -0.4)
		else:
			onde = Mundo.calcada_perto(p.pos + Vector3(8.0 + i, 0, 0))
		var pm: Node3D = Populacao.criar({"papel": "policial", "temperamento": "calmo", "idade": randi_range(24, 46)}, onde, "copom")
		if pm:
			p.pms.append(pm)
			pm.distancia_seguir = 4.0 + i * 0.7
			pm.lado_seguir = signf(lado)
			pm.seguir(Jogo.jogador)


## Equipe volta para o carro e vai embora; o prefixo fica livre logo depois.
func _retirar(p: Dictionary) -> void:
	if p.estado == "encerrado":
		return
	p.estado = "encerrado"
	pedidos.erase(p)
	for prefixo in p.viaturas:
		Copom.efetivo.empenhadas[prefixo] = Relogio.minutos + 5
	var carros := _carros(p)
	var pms: Array = p.pms.filter(func(n: Variant) -> bool: return is_instance_valid(n))
	for i in pms.size():
		if not carros.is_empty():
			pms[i].ir_para(carros[mini(i / PM_POR_VIATURA, carros.size() - 1)].global_position)
	if not pms.is_empty():
		await get_tree().create_timer(6.0, false).timeout
	for pm in pms:
		if not is_instance_valid(pm):
			continue
		Populacao.liberar(pm)
		if not carros.is_empty():
			pm.queue_free()
	for c in carros:
		if is_instance_valid(c):
			Veiculos.dispensar(c)


func _ao_encerrar_ocorrencia(_oc: Dictionary, _resultado: Dictionary) -> void:
	for p in pedidos.duplicate():
		if p.canal == "radio" and p.estado != "no_local":
			_retirar(p)
		elif p.estado == "no_local":
			# Fica mais uns minutos no local antes de voltar para a patrulha.
			p.no_local_em = mini(p.no_local_em, Relogio.minutos - PERMANENCIA + 6)


func _falar_copom(p: Dictionary, chave: String) -> void:
	if p.canal == "radio" and Quartel.em_servico:
		Copom.na_rede("COPOM", chave, {"viaturas": nomes(p), "endereco": p.endereco, "eta": falta(p)})


func _carros(p: Dictionary) -> Array:
	return p.carros.filter(func(c: Variant) -> bool: return is_instance_valid(c))


## No save vão só os pedidos em aberto; carros e PMs em cena não.
func exportar() -> Dictionary:
	var lista := []
	for p in pedidos:
		if p.estado == "no_local":
			continue
		var c: Dictionary = p.duplicate()
		c.erase("carros")
		c.erase("pms")
		c.pos = [p.pos.x, p.pos.y, p.pos.z]
		lista.append(c)
	return {"pedidos": lista}


func importar(d: Dictionary) -> void:
	pedidos.clear()
	for c in d.get("pedidos", []):
		var p: Dictionary = c.duplicate()
		p.pos = Dados.vetor(c.pos)
		p.carros = []
		p.pms = []
		for k in ["id", "prioridade", "desde", "chega_em", "no_local_em"]:
			p[k] = int(c[k])
		pedidos.append(p)
		_proximo_id = maxi(_proximo_id, p.id + 1)
