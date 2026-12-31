extends "res://testes/quartel_base.gd"
## Patrulha de verdade com a rua viva no ritmo natural: colega ao volante, cartão, trânsito, pedestres e rádio ligados.
## O "jogador" é atento e aceita tudo: manda encostar, atende, procura o carro da câmera e consulta a placa de carro
## parado e vazio que passa rente à janela. Cada ocorrência aceita dura ATENDE minutos e é encerrada sem jogar a cena
## (as cenas têm teste próprio).

const ATENDE := 40
const LE_PLACA := 14.0
const ESTACIONADA := 40 ## minutos com a viatura parada sem motivo: além disso está presa

var diario: Array = [] ## [minuto, tipo, como]
var chamados: Array = [] ## [minuto, tipo] do rádio
var falhas_de_criar := 0
var _aberto := {} ## acontecimento em curso: {"em", "tipo"}
var _lidas := {}
var _parada_desde := 0
var _presa_max := 0
var _presa_onde := ""
var _travada_desde := 0
var _bairros := {}
var _metros := 0.0


func _enter_tree() -> void:
	super()
	Ocorrencias.rua.comecou.connect(_ao_comecar)
	Ocorrencias.rua.terminou.connect(_ao_terminar)
	Eventos.ocorrencia_aceita.connect(_ao_aceitar)


func _exit_tree() -> void:
	Ocorrencias.rua.comecou.disconnect(_ao_comecar)
	Ocorrencias.rua.terminou.disconnect(_ao_terminar)
	Eventos.ocorrencia_aceita.disconnect(_ao_aceitar)
	Ocorrencias.mostrar_nota = true
	super()


func _ao_comecar(ev: Dictionary) -> void:
	_aberto = {"em": Relogio.minutos, "tipo": ev.tipo}
	diario.append([Relogio.minutos, ev.tipo, "?"])


func _ao_terminar(ev: Dictionary, como: String) -> void:
	_aberto = {}
	if como == "cancelado":
		print("       cancelado às %s: %s '%s' fase %s, pessoa %s, interior '%s', ocorrência %s, operação '%s'" % [Relogio.texto_hora(), ev.tipo, ev.motivo, ev.fase,
			ev.npc.estado if is_instance_valid(ev.npc) else "sumiu", Mundo.interior_atual, Ocorrencias.ativa.get("tipo", "nenhuma"), Operacoes.atual])
	for d: Array in diario:
		if d[1] == ev.tipo and d[2] == "?":
			d[2] = como


func _ao_aceitar(oc: Dictionary) -> void:
	if oc.dados.get("origem", "radio") == "radio":
		chamados.append([Relogio.minutos, oc.tipo])


func _escolher(titulo: String, _texto: String, ops: Array) -> int:
	if titulo == "Pessoa que chamou":
		for i in ops.size():
			if ops[i].id == "atender":
				return i
	return 0 if titulo == "Tem gente chamando a viatura" else ops.size() - 1


## Assume o serviço às 7h e, se preciso, começa a patrulha mais tarde. Devolve se está rodando.
func _sair_para_a_rua(minutos_depois := 0) -> bool:
	randomize() # cada rodada é um turno diferente
	await iniciar_partida()
	Relogio.correndo = false
	Mundo.sair_interior()
	await _assumir()
	if not Quartel.em_servico:
		return false
	Interface.responder_teste = _escolher
	Copom.automatico = true
	Ocorrencias.mostrar_nota = false
	conferir(Quartel.viatura.entrar(Jogo.jogador, Quartel.assento_do_jogador()), "embarcou")
	if minutos_depois > 0:
		Ocorrencias.rua.ligada = false
		Ocorrencias._proxima = 1 << 40
		_ate_minuto(Relogio.minutos + minutos_depois)
		Ocorrencias.rua.ligada = true
		# No meio do turno a espera já começou há algum tempo, tanto a do rádio quanto a da rua.
		Ocorrencias._proxima = Relogio.minutos + randi_range(0, 150)
		Ocorrencias.rua._proximo = Relogio.minutos + randi_range(5, 90)
	_parada_desde = Relogio.minutos
	_travada_desde = Relogio.minutos
	return true


## Roda `minutos` de jogo na velocidade normal do relógio.
func _patrulhar(minutos: int) -> void:
	var ate_quando := Relogio.minutos + minutos
	var inicio := Relogio.minutos
	var antes: Vector3 = Quartel.viatura.global_position
	var visto := Relogio.minutos
	Relogio.correndo = true
	while Relogio.minutos < ate_quando and Quartel.em_servico and Jogo.estado == Jogo.Estado.JOGANDO:
		await get_tree().physics_frame
		if Relogio.minutos == visto:
			continue
		visto = Relogio.minutos
		var v: Node3D = Quartel.viatura
		Vida.fome = 80.0
		Vida.energia = 90.0
		Vida.estresse = 15.0
		_metros += v.global_position.distance_to(antes)
		if v.global_position.distance_to(antes) > 3.0:
			_parada_desde = visto
			_bairros[Mundo.bairro_em(v.global_position)] = true
		antes = v.global_position
		if Ocorrencias.ativa.is_empty() and visto - _parada_desde > _presa_max:
			_presa_max = visto - _parada_desde
			_presa_onde = "%s, rumo %s, ia '%s'" % [v.global_position.round(), Quartel.patrulha.rumo, v.ia.modo if v.ia else ""]
			# Só parada de cartão (15 min) e ocorrência seguram a viatura; além disso, diz o que está na frente.
			if _presa_max in [18, 25, 35]:
				print("       parada há %d min às %s: %s%s" % [_presa_max, Relogio.texto_hora(), _presa_onde, _o_que_segura(v)])
		if Jogo.controle_livre():
			_travada_desde = visto
		elif visto - _travada_desde == 15:
			erros.append("controle preso há 15 min: %s" % [Jogo._travas.keys()])
		if not Ocorrencias.ativa.is_empty() and visto - int(Ocorrencias.ativa.dados.get("aceita_em", visto)) >= ATENDE:
			Ocorrencias.encerrar({"exito": true, "nota": 80, "detidos": 0, "resumo": "teste"})
			_parada_desde = visto
		if not _aberto.is_empty() and visto - int(_aberto.em) > 100:
			erros.append("%s aberto há 100 min" % _aberto.tipo)
			_aberto = {}
		_ler_placas(v)
	Relogio.correndo = false
	print("       %d min, %.1f km, bairros %s, maior parada %d min (%s)" % [Relogio.minutos - inicio, _metros / 1000.0, _bairros.keys(), _presa_max, _presa_onde])


func _ler_placas(v: Node3D) -> void:
	if not Ocorrencias.rua_calma():
		return
	for c: Node3D in Veiculos.perto(v.global_position, LE_PLACA):
		var placa: String = c.ficha.get("placa", "")
		if c == v or placa == "" or _lidas.has(placa) or not c.ocupantes.is_empty() or c.tem_condutor or not c.parado():
			continue
		_lidas[placa] = Relogio.minutos
		Copom.consultar_placa(placa)


func _contar() -> Dictionary:
	var r := {"denuncia": 0, "flagrante": 0, "camera": 0, "roubado_parado": 0}
	for d: Array in diario:
		r[d[1]] += 1
	return r


## Intervalos entre acontecimentos. O roubado parado não segue o ritmo: depende de ler a placa.
func _intervalos() -> Array:
	var r := []
	var antes := -1
	for d: Array in diario:
		if d[1] == "roubado_parado":
			continue
		if antes >= 0:
			r.append(d[0] - antes)
		antes = d[0]
	return r


func _relatar(nome: String) -> void:
	print("       %s: %s | intervalos %s | rádio %s | placas lidas %d" % [nome,
		diario.map(func(d: Array) -> String: return "%s %s (%s)" % [Quartel.hora_texto(d[0]), d[1], d[2]]), _intervalos(),
		chamados.map(func(c: Array) -> String: return "%s %s" % [Quartel.hora_texto(c[0]), c[1]]), _lidas.size()])


## Encerra tudo e confere que a rua ficou como antes: ninguém da cena, nenhum carro que o trânsito não recolha.
func _conferir_sobras() -> void:
	if not Ocorrencias.ativa.is_empty():
		Ocorrencias.encerrar({"exito": true, "nota": 80, "detidos": 0, "resumo": "teste"})
	Quartel.viatura.sair(Jogo.jogador)
	Quartel.encerrar_servico()
	igual(Ocorrencias.rua.atual(), {}, "nada em curso depois do turno")
	# Carro de cena sai em até 60 min, quando ninguém olha.
	Mundo.entrar_interior("casa")
	await quadros(5)
	Relogio.avancar(61)
	await quadros(60)
	var gente := get_tree().get_nodes_in_group("npc").filter(func(n: Node) -> bool:
		return n.dono in ["rua", "ocorrencia", "quartel"] and not n.is_queued_for_deletion())
	igual(gente.map(func(n: Node) -> String: return "%s:%s" % [n.dono, n.estado]), [], "gente que sobrou")
	var carros := Veiculos.lista().filter(func(v: Variant) -> bool:
		return is_instance_valid(v) and not v.is_queued_for_deletion() and not v.reciclavel and not v.ficha.has("patio") \
			and not v.ficha.get("do_jogador", false) and not Veiculos.parados.tem(v.ficha.get("placa", "")))
	igual(carros.map(func(v: Node3D) -> String: return "%s %s em %s" % [v.tipo, v.ficha.get("placa", ""), v.global_position.round()]), [], "carros que sobraram")
	igual(Jogo._travas.keys(), [], "travas")
	print("       sobras: %d pessoas, %d carros" % [gente.size(), carros.size()])


## Um pedaço do turno: roda, relata e confere a limpeza.
func _pedaco(nome: String, minutos_depois: int) -> void:
	if not await _sair_para_a_rua(minutos_depois):
		return
	await _patrulhar(120)
	_relatar(nome)
	conferir(_bairros.size() >= 1 and _metros > 400.0, "a viatura rodou só %.0f m" % _metros)
	conferir(_presa_max <= ESTACIONADA, "viatura parada %d min em %s" % [_presa_max, _presa_onde])
	for i: int in _intervalos():
		conferir(i >= 30, "acontecimentos a %d min um do outro" % i)
	await _conferir_sobras()


## Por que a viatura não anda: gás, freio, quem embarca e o que o motorista enxerga à frente.
func _o_que_segura(v: Node3D) -> String:
	var frente: Dictionary = v.ia._obstaculo(0.0, 15.0) if v.ia and v.ia.modo != "" else {}
	var no: Variant = frente.get("no")
	if is_instance_valid(no):
		frente = {"folga": frente.get("folga"), "o_que": no.ficha.get("papel", no.ficha.get("modelo", "?")) if "ficha" in no else String(no.name),
			"em": no.global_position.round(), "dono": no.get("dono"), "estado": no.get("estado")}
	return " | embarcando %s, gás %.1f, freio %.1f, freio de mão %s, tentativas %s, à frente %s, meta %s, perto %s" % [Quartel.patrulha._embarcando,
		v.gas, v.freio, v.freio_mao, v.ia._tentativas if v.ia else "-", frente, Quartel.patrulha.meta_atual(),
		Veiculos.perto(v.global_position, 10.0).filter(func(o: Node3D) -> bool: return o != v).map(func(o: Node3D) -> Array:
			return [o.tipo, v.to_local(o.global_position).round(), "%.0f km/h" % o.velocidade_kmh(), o.ia.modo if o.ia else "sem ia"])]
