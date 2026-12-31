extends "res://operacoes/controle.gd"
## Uma noite de blitz: montagem, fluxo de carros, escolha de quem para, fiscalização e resumo.
##
## Medidas do ponto: `f` = metros no sentido do trânsito, `l` = metros para a direita. O carro passa em l = 0,
## encosta na baia (l = 2,75) e a calçada começa em l = 4.

const Regras := preload("res://operacoes/regras.gd")
const Casos := preload("res://operacoes/casos.gd")
const Interativo := preload("res://comum/componentes/interativo.gd")
const BAIA := Vector2(3.0, 2.75)
const CONES := [Vector2(-26, 3.4), Vector2(-22, 2.7), Vector2(-18, 2.0), Vector2(-14, 1.6), Vector2(-1, 1.45), Vector2(1.5, 1.45),
	Vector2(4, 1.45), Vector2(6.5, 1.45), Vector2(-26, -2.1), Vector2(-20, -1.9), Vector2(-14, -1.8), Vector2(-8, -1.8), Vector2(-2, -1.8), Vector2(4, -1.8), Vector2(10, -1.9)]
const ZONA_INICIO := -42.0
const ZONA_FIM := -12.0

signal acabou(completa: bool)
signal no_ponto() ## a equipe desce e a montagem vai começar

var ponto := {}
var fase := "deslocamento" ## deslocamento, montagem, fluxo, fim
var fim := 0 ## minuto total em que a blitz termina
var contas := {"paradas": 0, "paradas_justas": 0, "amostras": 0, "checados": 0, "decisoes_certas": 0, "passaram": 0,
	"sinais_ignorados": 0, "excessos": 0, "vista_grossa": 0, "liberados": 0, "autuados": 0, "conduzidos": 0, "recusas": 0,
	"recuperados": 0, "furaram": 0, "montou_no_prazo": false}
var casos_da_noite := []
var prancheta := [] ## placas roubadas entregues na preleção
var ficha_roubado := {}
var carros: Array[Dictionary] = []
var candidato := {} ## carro que dá para mandar encostar agora
var na_baia := {}
var ocupado := false ## fiscalizando ou decidindo

var _base: Vector3
var _d: Vector3
var _lat: Vector3
var _objetos := {"placa": [], "cones": [], "cavaletes": []}
var _faltam := []
var _alvo_condutor: Area3D
var _alvo_cafe: Area3D
var _colegas := []
var _viatura: Node3D
var _proximo := 0
var _longe_desde := -1
var _retornos := [] ## [{"minuto", "texto"}]
var _ultima_fala := 0
var _volta: Node3D ## viatura que traz o jogador de volta ao ponto depois de uma perseguição
var _t_volta := 0.0


func iniciar(id: String, salvo: Dictionary = {}) -> void:
	for b in Dados.mapa().blitz:
		if b.id == id:
			ponto = b
	_base = Dados.vetor(ponto.pos)
	_d = Dados.vetor(ponto.direcao).normalized()
	_lat = _d.cross(Vector3.UP)
	abrir_cena()
	_preparar_objetos()
	Veiculos.interditar("blitz", _base, 45.0)
	Relogio.minuto_passou.connect(_ao_passar_minuto)
	_por_viatura()
	if salvo.is_empty():
		casos_da_noite = Casos.baralho()
		fim = fim_da_noite()
		_montar_prancheta()
		Interface.definir_objetivo("Vá para a blitz: %s" % Mundo.endereco_em(_base), _base + _lat * 5.5)
		Copom.transmitir("COPOM", "Atenção equipe, blitz na %s, até uma da manhã." % Mundo.endereco_em(_base))
	else:
		_retomar(salvo)


## 01h seguinte. Fora do horário, quatro horas a partir de agora.
static func fim_da_noite() -> int:
	var no_dia := Relogio.minutos % Relogio.MINUTOS_DIA
	if no_dia < 60:
		return Relogio.minutos - no_dia + 60
	if no_dia >= 19 * 60:
		return Relogio.minutos - no_dia + Relogio.MINUTOS_DIA + 60
	return Relogio.minutos + 240


func local(f: float, l: float, y: float = 0.0) -> Vector3:
	return _base + _d * f + _lat * l + Vector3.UP * y


func adiante(p: Vector3) -> float:
	return (p - _base).dot(_d)


# ---------- Montagem ----------

func _preparar_objetos() -> void:
	_objeto("placa_blitz", "placa", local(-34, 3.35), -_d, Vector3(1.1, 1.4, 0.6))
	for c in CONES:
		_objeto("cone", "cones", local(c.x, c.y), _d)
	for f in [13.0, 14.6]:
		_objeto("cavalete", "cavaletes", local(f, 2.95), _d, Vector3(1.72, 1.0, 0.5))
	var torre := _objeto("torre_luz", "cavaletes", local(11.0, 3.3), -_d, Vector3(0.6, 2.6, 0.5))
	var luz := SpotLight3D.new()
	luz.position = Vector3(0, 2.55, -0.15)
	luz.rotation_degrees.x = -38.0
	luz.light_color = Color("#FFE9C8")
	luz.light_energy = 7.0
	luz.spot_range = 20.0
	luz.spot_angle = 62.0
	luz.distance_fade_enabled = true
	luz.distance_fade_begin = 90.0
	torre.add_child(luz)
	for g in _objetos:
		for o in _objetos[g]:
			_mostrar(o, false)
	_alvo_condutor = _alvo("Falar com o condutor", local(BAIA.x, BAIA.y, 1.0), 2.6)
	_alvo_condutor.acionado.connect(func(_j: Node3D) -> void: _checar())
	_alvo_condutor.ativo = false
	_alvo_cafe = _alvo("Tomar um café com a equipe (passa 20 min)", local(19.5, 4.6, 1.0), 1.6)
	_alvo_cafe.acionado.connect(func(_j: Node3D) -> void: _cafe())
	_alvo_cafe.ativo = false


func _objeto(modelo: String, grupo: String, onde: Vector3, frente: Vector3, colisao := Vector3.ZERO) -> Node3D:
	var o: Node3D = load("res://operacoes/modelos/%s.glb" % modelo).instantiate()
	_cena.add_child(o)
	o.global_transform = Transform3D(Basis.looking_at(frente), onde)
	for m in o.find_children("*", "MeshInstance3D", true, false):
		m.visibility_range_end = 120.0
	if colisao != Vector3.ZERO:
		var corpo := StaticBody3D.new()
		var forma := CollisionShape3D.new()
		forma.shape = BoxShape3D.new()
		forma.shape.size = colisao
		forma.position.y = colisao.y / 2.0
		corpo.add_child(forma)
		o.add_child(corpo)
	_objetos[grupo].append(o)
	return o


func _mostrar(o: Node3D, sim: bool) -> void:
	o.visible = sim
	for f in o.find_children("*", "CollisionShape3D", true, false):
		f.set_deferred("disabled", not sim)


func _alvo(texto: String, onde: Vector3, raio: float) -> Area3D:
	var a := Interativo.new()
	a.texto = texto
	a.raio = raio
	_cena.add_child(a)
	a.global_position = onde
	return a


func _comecar_montagem() -> void:
	fase = "montagem"
	_trazer_equipe()
	for t in [["placa", "Armar a placa", local(-34, 3.6, 0.8)], ["cones", "Alinhar os cones", local(-14, 2.6, 0.6)], ["cavaletes", "Fechar a baia com os cavaletes", local(12.4, 3.4, 0.8)]]:
		var a := _alvo(t[1], t[2], 2.2)
		var item := {"grupo": t[0], "texto": t[1], "alvo": a}
		_faltam.append(item)
		a.acionado.connect(func(_j: Node3D) -> void: _montar(item))
	_objetivo_montagem()


func _chegou() -> bool:
	var j := Jogo.jogador
	return j != null and dist_plana(j.global_position, _base) < 34.0 and (j.veiculo == null or j.veiculo.parado())


func _objetivo_montagem() -> void:
	if _faltam.is_empty():
		return
	Interface.definir_objetivo("%s (faltam %d)" % [_faltam[0].texto, _faltam.size()], _faltam[0].alvo.global_position)


func _montar(item: Dictionary, na_hora := false) -> void:
	if not _faltam.has(item) and not na_hora:
		return
	_faltam.erase(item)
	if is_instance_valid(item.get("alvo")):
		item.alvo.queue_free()
	var i := 0
	for o: Node3D in _objetos[item.grupo]:
		_mostrar(o, true)
		if not na_hora:
			var y := o.position.y
			o.position.y = y + 0.5
			o.visible = false
			var t := o.create_tween()
			t.tween_interval(i * 0.12)
			t.tween_callback(func() -> void: o.visible = true)
			t.tween_property(o, "position:y", y, 0.16).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		i += 1
	if not na_hora and _faltam.is_empty():
		contas.montou_no_prazo = Relogio.minutos <= fim - 205
		_comecar_fluxo()
	else:
		_objetivo_montagem()


func _montar_tudo() -> void:
	for item in _faltam.duplicate():
		_montar(item, true)
	for g in _objetos:
		_montar({"grupo": g}, true)


## A viatura de apoio já está no ponto antes de o jogador chegar.
func _por_viatura() -> void:
	if is_instance_valid(_viatura):
		return
	_viatura = criar_veiculo("viatura_duster", Transform3D(Basis.looking_at(_d), local(20.0, 2.75, 0.1)))
	if _viatura:
		_viatura.ligar_giroflex(true)


## Quem veio na viatura do jogador trabalha com ele; o que faltar é gente do apoio, já no lugar.
func _trazer_equipe() -> void:
	no_ponto.emit()
	_por_viatura()
	var corpos: Array = Quartel.corpos_da_equipe().filter(func(n: Node3D) -> bool:
		return n.veiculo == null and dist_plana(n.global_position, _base) < 70.0)
	var postos := [local(-13.0, 3.3), local(8.5, 4.7, 0.15)]
	for i in 2:
		var n: Node3D = corpos[i] if i < corpos.size() else null
		if n != null:
			n.ir_para(postos[i])
		else:
			n = criar_pessoa(Populacao.nova_ficha("policial"), postos[i])
			if n:
				n.olhar_para(local(-60.0, 0.0))
		if n != null:
			_colegas.append(n)
	_dar_bastao()


## O colega da frente sinaliza com o bastão luminoso.
func _dar_bastao() -> void:
	if _colegas.is_empty():
		return
	var mao: Node3D = _colegas[0].ponto_mao()
	if mao == null:
		return
	var b: Node3D = load("res://operacoes/modelos/bastao.glb").instantiate()
	b.name = "BastaoBlitz"
	mao.add_child(b)


func _falar_colega(tipo: String) -> void:
	var vivos := _colegas.filter(func(n: Variant) -> bool: return is_instance_valid(n))
	if vivos.is_empty() or Relogio.minutos - _ultima_fala < 6:
		return
	_ultima_fala = Relogio.minutos
	vivos.back().falar(Casos.dados().colegas[tipo].pick_random())


# ---------- Fluxo ----------

func _comecar_fluxo() -> void:
	fase = "fluxo"
	_alvo_cafe.ativo = true
	_proximo = Relogio.minutos + 1
	_objetivo_fluxo()


func _objetivo_fluxo() -> void:
	if fase != "fluxo":
		return
	if is_instance_valid(_volta):
		Interface.definir_objetivo("Volte para a blitz", local(-9.5, 3.2))
	else:
		Interface.definir_objetivo("Escolha quem parar", local(-9.5, 3.2))


func _montar_prancheta() -> void:
	ficha_roubado = Veiculos.nova_ficha(["hatch", "sedan", "suv"].pick_random())
	ficha_roubado.situacao = "roubado"
	Veiculos.registro[ficha_roubado.placa] = ficha_roubado
	var outras := Veiculos.registro.values().filter(func(f: Dictionary) -> bool:
		return f.situacao in ["roubado", "furtado"] and f.placa != ficha_roubado.placa)
	outras.shuffle()
	prancheta = [_linha_placa(ficha_roubado)]
	for f in outras.slice(0, 3):
		prancheta.append(_linha_placa(f))
	prancheta.shuffle()


func _linha_placa(f: Dictionary) -> String:
	return "%s  %s" % [f.placa, Casos.descrever(f)]


func _ao_passar_minuto(m: int) -> void:
	if morto:
		return
	for r in _retornos.duplicate():
		if m >= r.minuto:
			_retornos.erase(r)
			Copom.transmitir("COPOM", r.texto)
	if m >= fim:
		if not ocupado and fase != "fim":
			fase = "fim"
			acabou.emit(true)
		return
	var dist := dist_plana(Jogo.jogador.global_position, _base) if Jogo.jogador else 999.0
	match fase:
		"deslocamento":
			if _chegou():
				_comecar_montagem()
			elif fim - m < 215:
				_atrasou()
		"montagem":
			if fim - m < 205:
				_atrasou()
		"fluxo":
			_vigiar_abandono(m, dist)
			if m >= _proximo and dist < 130.0 and not Mundo.em_interior() and carros.size() < 5:
				_chegar_carro()
				_proximo = m + Casos.intervalo(Relogio.hora())


## Passou da hora: a equipe monta sem o jogador e a nota sente.
func _atrasou() -> void:
	if _colegas.is_empty():
		_trazer_equipe()
	_montar_tudo()
	Interface.notificar("A equipe montou a blitz sem você.", "ruim")
	_comecar_fluxo()


func _vigiar_abandono(m: int, dist: float) -> void:
	if dist < 90.0 or ocupado or (is_instance_valid(_volta) and Jogo.jogador.veiculo == _volta):
		_longe_desde = -1
	elif _longe_desde < 0:
		_longe_desde = m
		Interface.notificar("Você saiu do ponto da blitz. Volte logo.", "ruim")
	elif m - _longe_desde >= 25:
		fase = "fim"
		acabou.emit(false)


func _chegar_carro() -> void:
	var livre := na_baia.is_empty() and not ocupado
	var tipo := "comum" if randf() < 0.8 else "tolerancia"
	if livre and not casos_da_noite.is_empty() and randf() < 0.6:
		tipo = casos_da_noite.pop_back()
	var c := Casos.criar(tipo)
	if not livre:
		c.sinais = []
	criar_carro(c)


## Coloca na rua transversal um carro com o caso dado, já rodando para a blitz.
func criar_carro(caso: Dictionary) -> Dictionary:
	var ficha: Dictionary
	if caso.situacao == "roubado":
		ficha = ficha_roubado
		if randf() < 0.35:
			caso.conduta = "fura"
	else:
		ficha = Veiculos.nova_ficha(caso.modelo)
		ficha.situacao = caso.situacao
		Veiculos.registro[ficha.placa] = ficha
	var rota := _rota_chegada("zigue" in caso.sinais)
	var v := criar_veiculo(ficha.modelo, Transform3D(Basis.looking_at(rota[1] - rota[0]), rota[0] + Vector3.UP * 0.1), ficha)
	if v == null:
		return {}
	var carro := {"v": v, "caso": caso, "estado": "vindo", "passo": 0, "t": 0.0, "npc": null}
	carros.append(carro)
	v.ligar_farol(not "farol" in caso.sinais)
	v.seguir_rota(rota, 38.0)
	return carro


func _rota_chegada(zigue: bool) -> PackedVector3Array:
	var lado := 1.0 if randf() < 0.5 else -1.0
	var rumo := -_lat * lado
	var direita := rumo.cross(Vector3.UP) * 2.5
	var esquina := local(-60, 0) + _d * direita.dot(_d)
	var r := PackedVector3Array([local(-60, 34.0 * lado) + direita, esquina - rumo * 9.0])
	var a := r[1]
	var b := local(-50, 0)
	for i in range(1, 8):
		var t := i / 7.0
		r.append(a.lerp(esquina, t).lerp(esquina.lerp(b, t), t))
	r.append_array(_rota_faixa(-46.0, zigue))
	return r


func _rota_faixa(de: float, zigue := false) -> PackedVector3Array:
	var r := PackedVector3Array()
	var f := de
	var i := 0
	while f < 150.0:
		var desvio := 0.0
		if zigue and f < -14.0:
			desvio = 0.75 * (1.0 if i % 2 == 0 else -1.0)
		r.append(local(f, desvio))
		f += 6.0
		i += 1
	return r


func _process(delta: float) -> void:
	if Jogo.estado != Jogo.Estado.JOGANDO or Jogo.jogador == null:
		return
	if fase == "deslocamento" and _chegou():
		_comecar_montagem()
	_trazer_de_volta(delta)
	candidato = {}
	for c in carros.duplicate():
		if not is_instance_valid(c.v):
			carros.erase(c)
			if na_baia == c:
				na_baia = {}
			continue
		_mover(c, delta)


func _mover(c: Dictionary, delta: float) -> void:
	var f := adiante(c.v.global_position)
	c.t += delta
	match c.estado:
		"vindo":
			if c.passo == 0 and f > ZONA_INICIO:
				c.passo = 1
				c.v.seguir_rota(_rota_faixa(f + 3.0, "zigue" in c.caso.sinais), 17.0)
			elif c.passo == 1 and f > -35.0:
				c.passo = 2
				if "freou" in c.caso.sinais:
					c.t = 0.0
					c.passo = 10
					c.v.parar_ia()
					_cantar_pneu(c.v)
			elif c.passo == 10 and c.t > 1.4:
				c.passo = 2
				c.v.seguir_rota(_rota_faixa(f + 3.0), 13.0)
			if f > ZONA_INICIO and f < ZONA_FIM and absf((c.v.global_position - _base).dot(_lat)) < 3.0:
				if candidato.is_empty() or adiante(candidato.v.global_position) < f:
					candidato = c
			elif f >= ZONA_FIM:
				_passou(c)
		"encostando":
			c.quieto = c.get("quieto", 0.0) + delta if c.v.parado() else 0.0
			if f > BAIA.x - 2.5 and (c.v.parado() or f > BAIA.x + 1.0) or c.t > 30.0:
				_parou_na_baia(c)
			elif c.quieto > 1.0:
				# Um carro passando fechou a entrada e o motorista parou antes da baia: termina a manobra.
				c.quieto = 0.0
				c.v.seguir_rota(_rota_baia(f), 14.0)
		"saindo":
			if f > 70.0 and dist_plana(c.v.global_position, Jogo.jogador.global_position) > 60.0 or c.t > 45.0:
				carros.erase(c)
				soltar_pessoa(c.npc)
				soltar_veiculo(c.v)


## O alvo da conversa fica onde o carro parou de fato, mesmo que não tenha chegado ao meio da baia.
func _parou_na_baia(c: Dictionary) -> void:
	c.v.parar_ia()
	c.estado = "baia"
	var onde: Vector3 = c.v.global_position
	_alvo_condutor.global_position = Vector3(onde.x, _base.y + 1.0, onde.z)
	_alvo_condutor.ativo = true
	Interface.definir_objetivo("Fale com o condutor", _alvo_condutor.global_position)


## Da posição `f` na faixa até o meio da baia.
func _rota_baia(f: float) -> PackedVector3Array:
	var r := PackedVector3Array()
	while f + 5.0 < -11.0:
		f += 5.0
		r.append(local(f, 0.0))
	for p: Vector2 in [Vector2(-9.0, 0.4), Vector2(-5.5, 1.5), Vector2(-2.5, 2.4), Vector2(0.0, BAIA.y), BAIA]:
		if p.x > f + 1.0:
			r.append(local(p.x, p.y))
	if r.size() < 2:
		r.append(local(BAIA.x + 1.0, BAIA.y))
	return r


func _cantar_pneu(v: Node3D) -> void:
	Audio.tocar("freada", v.global_position)
	get_tree().create_timer(0.9, false).timeout.connect(Audio.parar.bind("freada"))


## O carro cruzou a linha sem ser parado.
func _passou(c: Dictionary) -> void:
	c.estado = "saindo"
	c.t = 0.0
	contas.passaram += 1
	c.v.seguir_rota(_rota_faixa(adiante(c.v.global_position) + 3.0), 38.0)
	if na_baia.is_empty() and not ocupado and not c.caso.sinais.is_empty() and c.caso.tipo != "hospital":
		contas.sinais_ignorados += 1
		_falar_colega("errado")


## Tecla F. Devolve true se a blitz usou a tecla.
func usar_tecla() -> bool:
	if fase != "fluxo" or ocupado or Jogo.jogador == null:
		return false
	var p: Vector3 = Jogo.jogador.global_position
	if not na_baia.is_empty():
		if na_baia.estado == "baia" and dist_plana(p, na_baia.v.global_position) < 5.0:
			_checar()
			return true
		if not candidato.is_empty() and dist_plana(p, _base) < 30.0:
			Interface.notificar("A baia está ocupada.")
			return true
		return false
	if candidato.is_empty() or dist_plana(p, _base) > 30.0:
		return false
	mandar_encostar(candidato)
	return true


func mandar_encostar(c: Dictionary) -> void:
	contas.paradas += 1
	Audio.tocar("apito", Jogo.jogador.global_position)
	if c.caso.conduta == "fura":
		_furou(c)
		return
	na_baia = c
	c.estado = "encostando"
	c.t = 0.0
	_criar_condutor(c)
	c.v.seguir_rota(_rota_baia(adiante(c.v.global_position)), 14.0)


func _criar_condutor(c: Dictionary) -> void:
	var f: Dictionary = Populacao.nova_ficha("civil")
	if c.caso.genero != "" and f.genero != c.caso.genero:
		f = _ficha_do_genero(c.caso.genero)
	f.embriaguez = c.caso.mg
	f.conhece_jogador = c.caso.conhece
	f.itens = f.itens.filter(func(i: String) -> bool: return i != "porcao_consumo")
	f.procurado = false
	f.motivo_procurado = ""
	if f.documento == "":
		f.documento = Populacao.nova_ficha("comerciante").documento
	f.idade = clampi(int(f.idade), 19, 72)
	if c.caso.situacao == "regular":
		c.v.ficha.proprietario = f.nome
	var n := criar_pessoa(f, c.v.global_position)
	if n:
		c.npc = n
		c.v.entrar(n, "motorista")


func _ficha_do_genero(g: String) -> Dictionary:
	for i in 40:
		var f: Dictionary = Populacao.nova_ficha("civil")
		if f.genero == g:
			return f
	return Populacao.nova_ficha("civil")


# ---------- Fiscalização ----------

func _dizer(c: Dictionary, texto: String) -> void:
	texto = _com_nome(texto)
	if is_instance_valid(c.npc):
		c.npc.falar(texto) # já sai na legenda com o nome
	else:
		Interface.legenda("Condutor", texto)


func _checar() -> void:
	if ocupado or na_baia.is_empty() or na_baia.estado != "baia":
		return
	ocupado = true
	var c := na_baia
	c.estado = "checando"
	_alvo_condutor.ativo = false
	Interface.definir_objetivo("")
	var inicio := Relogio.minutos
	_dizer(c, c.caso.falas[0])
	var motivo := await _perguntar_motivo(c)
	if morto or not is_instance_valid(c.v):
		return
	await _fiscalizar(c, motivo, inicio)


func _perguntar_motivo(c: Dictionary) -> String:
	var opcoes := [{"texto": "Amostragem", "dica": "Um a cada tantos carros, sem escolher rosto."}]
	var chaves := ["amostragem"]
	var sinais: Dictionary = Casos.dados().sinais
	for s in sinais:
		opcoes.append({"texto": sinais[s].motivo})
		chaves.append(s)
	opcoes.append({"texto": "Não fui com a cara"})
	chaves.append("cara")
	var i := await perguntar("Motivo da parada", "%s, placa %s. O que você anota no talão?" % [_descrever(c), c.v.ficha.placa], opcoes)
	if morto:
		return ""
	var chave: String = chaves[clampi(i, 0, chaves.size() - 1)]
	if chave == "amostragem":
		contas.amostras += 1
	if Regras.motivo_justo(chave, c.caso.sinais, contas.amostras, contas.passaram):
		contas.paradas_justas += 1
	elif chave == "cara":
		contas.excessos += 1
		Interface.notificar("Aparência não é motivo. Isso pesa na nota.", "ruim")
	elif chave == "amostragem":
		Interface.notificar("Amostragem demais trava a avenida.", "ruim")
	else:
		Interface.notificar("O motivo anotado não aconteceu.", "ruim")
	return opcoes[clampi(i, 0, chaves.size() - 1)].texto


## Folha da fiscalização. O que for apurado fica escrito até a decisão.
func _fiscalizar(c: Dictionary, motivo: String, inicio: int) -> void:
	var caso: Dictionary = c.caso
	var fatos := {"bafometro": "", "roubado": false, "documento": false, "procurado": false}
	var feito := {}
	var apurado: Array[String] = []
	if "farol" in caso.sinais:
		apurado.append("Farol apagado: cabe multa.")
	var texto := "“%s”\n%s" % [_com_nome(caso.falas[0]), caso.observado]
	var decisao := ""
	while decisao == "":
		var multa: bool = fatos.documento or fatos.bafometro in ["infracao", "recusou"] or "farol" in caso.sinais
		var preso: bool = fatos.roubado or fatos.procurado or fatos.bafometro == "crime"
		var opcoes := [
			{"id": "papeis", "texto": "Pedir CNH e documento do carro", "bloqueada": "Já conferidos." if feito.has("papeis") else ""},
			{"id": "bafo", "texto": "Convidar para o bafômetro", "bloqueada": "" if fatos.bafometro == "" else "Já feito."},
			{"id": "placa", "texto": "Consultar a placa no rádio", "bloqueada": "Já consultada." if feito.has("placa") else ""},
			{"id": "conversa", "texto": "Conversar mais um pouco", "bloqueada": "Já conversaram." if feito.has("conversa") else ""},
			{"id": "abordagem", "texto": "Abordagem completa", "dica": "Descer, nome no rádio, busca. Precisa de motivo além da blitz.",
				"bloqueada": "Já feita." if feito.has("abordagem") else ""},
			{"id": "liberar", "texto": "Liberar"},
			{"id": "autuar", "texto": "Autuar", "bloqueada": "" if multa else "Nada para autuar até agora."},
			{"id": "conduzir", "texto": "Conduzir ao DP", "bloqueada": "" if preso else "Sem crime constatado."}]
		if fatos.bafometro == "infracao" and not feito.has("repetir"):
			opcoes.insert(2, {"id": "repetir", "texto": "Esperar 15 min e medir de novo", "dica": "Bombom ou enxaguante somem da boca. Bebida não."})
		var folha := texto if apurado.is_empty() else texto + "\n\nNo talão:\n" + "\n".join(apurado)
		var i := await perguntar("Fiscalização", folha, opcoes)
		if morto or i < 0:
			if morto:
				return
			continue
		var escolha: String = opcoes[i].id
		feito[escolha] = true
		match escolha:
			"papeis":
				texto = "CNH e documento do carro na mão."
				if caso.situacao == "licenciamento_vencido":
					fatos.documento = true
					apurado.append("Licenciamento vencido.")
				elif caso.tipo == "fura":
					fatos.documento = true
					apurado.append("Condutor sem CNH.")
				elif caso.situacao == "roubado":
					texto = "O documento do carro não aparece. “Ficou com meu primo.”"
				else:
					apurado.append("Documentos em ordem.")
			"bafo":
				var b := await _bafometro(c)
				if morto:
					return
				fatos.bafometro = b.classe
				apurado.append(b.texto)
				texto = "O condutor espera a sua decisão."
			"repetir":
				Relogio.avancar(15)
				if morto:
					return
				var b := Regras.classificar_bafometro(maxf(caso.mg - 0.02, 0.0))
				fatos.bafometro = b.classe
				apurado = apurado.filter(func(l: String) -> bool: return not l.begins_with("Bafômetro"))
				apurado.append("Segundo sopro: %s mg/L. %s" % [b.leitura, b.texto])
				texto = "Quinze minutos depois, o segundo sopro."
			"conversa":
				_dizer(c, caso.falas.back())
				texto = "“%s”\n%s" % [_com_nome(caso.falas.back()), caso.observado]
			"placa":
				var p := await consultar_placa(c.v.ficha.placa)
				if morto:
					return
				if p.is_empty():
					feito.erase("placa")
					texto = "A consulta não foi concluída."
					continue
				var s: String = p.get("situacao", "regular")
				fatos.roubado = fatos.roubado or s in ["roubado", "furtado"]
				fatos.documento = fatos.documento or s == "licenciamento_vencido"
				var linha: String = {"regular": "Placa sem novidade.", "licenciamento_vencido": "Licenciamento vencido."}.get(s, "Veículo com queixa de roubo ou furto.")
				if not linha in apurado:
					apurado.append(linha)
				texto = "O COPOM respondeu à consulta."
			"abordagem":
				var r := await abordar(c.v, {"blitz": true, "motivo": motivo, "condutor": c.npc})
				if morto:
					return
				decisao = _depois_da_abordagem(c, r, fatos, apurado)
				texto = "De volta à folha da blitz."
			"liberar", "autuar", "conduzir":
				decisao = escolha
	if decisao != "encerrada":
		await _aplicar(c, fatos, decisao, inicio)


## Junta à folha o que a abordagem completa revelou. Devolve a decisão, se ela já resolveu tudo.
func _depois_da_abordagem(c: Dictionary, r: Dictionary, fatos: Dictionary, apurado: Array[String]) -> String:
	contas.excessos += int(r.get("excessos", 0))
	if not is_instance_valid(c.v):
		_liberar_baia(c)
		return "encerrada"
	if is_instance_valid(r.get("condutor")):
		c.npc = r.condutor
	c.desembarcou = r.get("desembarcou", false) or c.get("desembarcou", false)
	if r.get("decisao", "") == "fugiu":
		if c.desembarcou:
			contas.furaram += 1
			Copom.transmitir("COPOM", "QSL. Condutor correu a pé, características anotadas. Veículo recolhido.")
			_encerrar_checagem(c, true)
		else:
			_liberar_baia(c)
			_furou(c)
		return "encerrada"
	var visto: Array = r.get("observado", [])
	if "roubado" in visto or "adulterado" in visto:
		fatos.roubado = true
		apurado.append("Veículo com queixa ou sinal adulterado.")
	if "documento_vencido" in visto or "sem_cnh" in visto or r.get("decisao", "") == "autuado":
		fatos.documento = true
		apurado.append("Infração anotada na abordagem.")
	if is_instance_valid(c.npc) and c.npc.algemado or r.get("decisao", "") == "detido":
		fatos.detido = true
		return "conduzir"
	return ""


func _descrever(c: Dictionary) -> String:
	var d := Casos.descrever(c.v.ficha)
	return d.left(1).to_upper() + d.substr(1)


static func _com_nome(texto: String) -> String:
	return texto.replace("{guerra}", Jogo.nome_guerra.capitalize())


## Devolve {"classe": "liberado"|"infracao"|"crime"|"recusou", "texto"}.
func _bafometro(c: Dictionary) -> Dictionary:
	var caso: Dictionary = c.caso
	var recusa := 0.04 if caso.mg <= 0.04 else (0.35 if caso.mg < 0.34 else 0.45)
	if caso.pedido:
		recusa += 0.2
	recusa -= Vida.atributo("comunicacao") / 400.0
	if randf() < recusa:
		_dizer(c, "Não vou soprar. É meu direito.")
		var i := await perguntar("O condutor recusou", "Recusar é direito, mas a lei trata a recusa como infração: multa e CNH retida, igual a quem sopra e dá positivo.",
			[{"texto": "Explicar com calma e oferecer de novo"}, {"texto": "Registrar a recusa"}])
		if morto:
			return {}
		if i != 0 or randf() > 0.3 + Vida.atributo("comunicacao") / 150.0:
			contas.recusas += 1
			return {"classe": "recusou", "texto": "Recusa registrada. Multa, CNH retida e o carro só sai com condutor apto."}
		Vida.mudar_atributo("comunicacao", 0.2)
	_mostrar_aparelho()
	Audio.tocar("etilometro", Jogo.jogador.global_position)
	await pausa(2.0)
	if morto:
		return {}
	var r := Regras.classificar_bafometro(maxf(caso.mg, caso.residual))
	r.texto = "Bafômetro: %s mg/L. %s" % [r.leitura, r.texto]
	return r


## O aparelho aparece na mão do policial enquanto o condutor sopra.
func _mostrar_aparelho() -> void:
	var mao: Node3D = Jogo.jogador.ponto_mao()
	if mao == null or mao == Jogo.jogador:
		return
	var a: Node3D = load("res://operacoes/modelos/bafometro.glb").instantiate()
	mao.add_child(a)
	# Preso ao aparelho: se ele sumir antes (carregar partida, fim), a contagem some junto.
	a.create_tween().tween_callback(a.queue_free).set_delay(3.0)


## Confere a decisão, aplica as consequências e tira o carro da baia.
func _aplicar(c: Dictionary, fatos: Dictionary, decisao: String, inicio: int) -> void:
	var caso: Dictionary = c.caso
	var esperada := Regras.medida_esperada(fatos)
	var certa := decisao == esperada or (decisao == "autuar" and esperada == "liberar") or fatos.has("detido")
	var deixou_passar: bool = decisao == "liberar" and fatos.bafometro == "" and caso.mg > 0.04
	if decisao == "liberar" and esperada != "liberar":
		contas.vista_grossa += 1
		if randf() < 0.4:
			Carreira.punir("media", "Liberou condutor irregular na blitz")
		else:
			Carreira.pontuar(-15, "Fez vista grossa na blitz")
	elif deixou_passar:
		certa = false
		Interface.notificar("Tinha hálito de álcool e ninguém ofereceu o bafômetro.", "ruim")
	if caso.urgente:
		var demorou := Relogio.minutos - inicio > 40
		certa = decisao == "liberar" and not demorou
		Carreira.mudar_reputacao(Mundo.bairro_em(_base), -2.0 if demorou else 2.0)
		_dizer(c, "Deus lhe pague, moço." if certa else "Minha filha podia ter piorado aqui.")
	contas.checados += 1
	contas.decisoes_certas += int(certa)
	var recolhido := false
	match decisao:
		"liberar":
			contas.liberados += 1
			if caso.tipo == "enfermeira":
				Interface.legenda(Jogo.nome_guerra.capitalize(), "Encosta e descansa um pouco antes de seguir, senhora.")
		"autuar":
			contas.autuados += 1
			if caso.conhece:
				Carreira.mudar_relacao("tonhao", -4.0)
			if fatos.bafometro in ["infracao", "recusou"]:
				recolhido = await _destino_do_carro(caso)
				if morto:
					return
				c.trocou_condutor = true
		"conduzir":
			contas.conduzidos += 1
			contas.recuperados += int(fatos.roubado)
			recolhido = true
			if is_instance_valid(c.npc):
				if not c.npc.algemado:
					c.npc.algemar()
				Eventos.npc_detido.emit(c.npc)
			Interface.notificar("Um colega leva o preso ao 98º DP e faz a apresentação.", "bom")
	_falar_colega("certo" if certa else "errado")
	_encerrar_checagem(c, recolhido)


## Devolve true se o carro vai para o pátio.
func _destino_do_carro(caso: Dictionary) -> bool:
	var i := await perguntar("Quem tira o carro daqui?", "Quem foi autuado não sai dirigindo.",
		[{"texto": "Passageiro habilitado, bafômetro 0,00" if caso.apto else "Um parente habilitado vem buscar",
			"dica": "Condutor apto pode retirar o carro."}, {"texto": "Recolher ao pátio"}])
	return i == 1


func _encerrar_checagem(c: Dictionary, recolhido: bool) -> void:
	if is_instance_valid(c.npc) and (recolhido or c.get("trocou_condutor", false) or c.get("desembarcou", false)):
		var preso: bool = c.npc.algemado
		if c.npc.get("veiculo") == c.v:
			c.v.sair(c.npc)
		if preso:
			c.npc.seguir(_colegas.back() if not _colegas.is_empty() and is_instance_valid(_colegas.back()) else Jogo.jogador)
			_levar_preso(c.npc)
		elif c.get("trocou_condutor", false) or recolhido:
			c.npc.soltar()
			c.npc.ir_para(local(10.0, 5.4, 0.15))
		else:
			c.v.entrar(c.npc, "motorista")
	_liberar_baia(c)
	c.estado = "saindo"
	c.t = 0.0
	var r := PackedVector3Array([local(5.5, 2.3), local(8.0, 1.2), local(10.5, 0.3)])
	r.append_array(_rota_faixa(14.0))
	c.v.ligar_farol(true)
	c.v.seguir_rota(r, 30.0)


func _levar_preso(n: Node3D) -> void:
	n.ir_para(local(18.0, 4.4, 0.15))
	await pausa(9.0)
	if not morto:
		soltar_pessoa(n)
		if is_instance_valid(n):
			n.queue_free()


func _liberar_baia(c: Dictionary) -> void:
	if na_baia == c:
		na_baia = {}
	ocupado = false
	_alvo_condutor.ativo = false
	_objetivo_fluxo()


# ---------- Quem fura ----------

func _furou(c: Dictionary) -> void:
	ocupado = true
	contas.furaram += 1
	c.estado = "furou"
	c.v.seguir_rota(_rota_faixa(adiante(c.v.global_position) + 3.0), 75.0)
	_cantar_pneu(c.v)
	var placa: String = c.v.ficha.placa
	var descricao := Casos.descrever(c.v.ficha)
	var viatura := viatura_para_perseguir()
	var i := await perguntar("Furou a blitz!", "%s, placa %s." % [_descrever(c), placa], [
		{"texto": "Transmitir a placa pelo rádio", "dica": "Outra equipe fecha o caminho."},
		{"texto": "Perseguir com a viatura", "bloqueada": "" if viatura else "Nenhuma viatura por perto."},
		{"texto": "Deixar ir"}], 7.0)
	if morto:
		return
	match i:
		0: await _transmitir_placa(c, placa, descricao)
		1:
			if is_instance_valid(c.v) and is_instance_valid(viatura):
				await _perseguir(c, viatura)
		_:
			contas.sinais_ignorados += 1
			Interface.notificar("O carro sumiu na avenida.", "ruim")
	if morto:
		return
	if is_instance_valid(c.v) and c.estado == "furou":
		c.estado = "saindo"
		c.t = 0.0
	ocupado = false
	_objetivo_fluxo()


func viatura_para_perseguir() -> Node3D:
	var v: Variant = Quartel.get("viatura")
	for x in [v, _viatura]:
		if is_instance_valid(x) and x is Node3D and dist_plana(x.global_position, Jogo.jogador.global_position) < 60.0:
			return x
	return null


## A placa ficou na memória: quem não olhou, erra.
func _transmitir_placa(c: Dictionary, placa: String, descricao: String) -> void:
	var opcoes := [placa, _embaralhar(placa, 1), _embaralhar(placa, 2)]
	opcoes.shuffle()
	var i := await perguntar("COPOM na escuta", "Qual é a placa?", opcoes.map(func(p: String) -> Dictionary: return {"texto": p}), 9.0)
	if morto:
		return
	if i < 0:
		contas.sinais_ignorados += 1
		return
	var dita: String = opcoes[i]
	Copom.transmitir(Jogo.nome_guerra, "COPOM, veículo furou a blitz, %s, placa %s, sentido %s." % [descricao, Copom.fonetico(dita), Mundo.endereco_em(local(60, 0))])
	var quando := Relogio.minutos + randi_range(12, 28)
	if dita == placa and randf() < 0.75:
		contas.checados += 1
		contas.decisoes_certas += 1
		contas.conduzidos += 1
		contas.recuperados += int(c.caso.situacao == "roubado")
		_retornos.append({"minuto": quando, "texto": "Veículo placa %s abordado por outra equipe. Condutor conduzido ao DP. TKS pela informação." % placa})
	elif dita == placa:
		contas.checados += 1
		contas.decisoes_certas += 1
		_retornos.append({"minuto": quando, "texto": "Veículo placa %s não localizado. Fica o alerta para as próximas equipes." % placa})
	else:
		contas.checados += 1
		_retornos.append({"minuto": quando, "texto": "Placa %s não bate com o veículo informado. Confirme a próxima vez." % dita})


static func _embaralhar(placa: String, qual: int) -> String:
	var p := placa
	if qual == 1:
		var n := int(p[3])
		p[3] = str((n + 3) % 10)
	else:
		p[5] = str((int(p[5]) + 4) % 10)
		p[0] = char(65 + (p.unicode_at(0) - 65 + 5) % 26)
	return p


func _perseguir(c: Dictionary, viatura: Node3D) -> void:
	carros.erase(c)
	_soltos.erase(c.v)
	if c.npc == null:
		_criar_condutor(c)
	_pessoas.erase(c.npc)
	_esperas += 1
	var res: Dictionary = await Operacoes.perseguir(c.v, viatura, {"motivo": "Furou a blitz", "natureza": "Receptação" if c.caso.situacao == "roubado" else "Desobediência",
		"roubado": c.caso.situacao == "roubado", "condutor": c.npc})
	_fim_espera()
	if morto:
		return
	contas.checados += 1
	contas.decisoes_certas += int(res.get("boa_decisao", false))
	if res.get("desfecho", "") in ["rendicao", "queda"]:
		contas.conduzidos += 1
		contas.recuperados += int(c.caso.situacao == "roubado")
	_longe_desde = -1
	if is_instance_valid(viatura) and dist_plana(Jogo.jogador.global_position, _base) > 60.0:
		_volta = viatura
		_t_volta = 0.0


## Quem foi de carona na perseguição volta de carona: a viatura leva o jogador até antes da placa da blitz.
func _trazer_de_volta(delta: float) -> void:
	if _volta == null:
		return
	var j := Jogo.jogador
	if not is_instance_valid(_volta) or dist_plana(j.global_position, _base) < 60.0:
		_volta = null
		_objetivo_fluxo()
		return
	_t_volta -= delta
	if j.veiculo != _volta:
		_t_volta = 0.0
	elif j.assento != "motorista" and _t_volta <= 0.0 and _volta.parado():
		_t_volta = 6.0
		_volta.dirigir_ate(local(-44.0, 0.0))


# ---------- Trecho fraco ----------

func _cafe() -> void:
	if ocupado or not na_baia.is_empty() or fase != "fluxo":
		Interface.notificar("Agora não dá.")
		return
	ocupado = true
	_esperas += 1
	await Interface.transicao(_avancar_trecho, "20 minutos depois")
	_fim_espera()
	if morto:
		return
	ocupado = false
	_falar_colega("vazio")
	if Relogio.minutos >= fim:
		_ao_passar_minuto(Relogio.minutos)


func _avancar_trecho() -> void:
	for c in carros.duplicate():
		carros.erase(c)
		soltar_pessoa(c.npc)
		soltar_veiculo(c.v)
	candidato = {}
	var minutos := clampi(fim - Relogio.minutos, 0, 20)
	_proximo = Relogio.minutos + minutos + 1
	Relogio.avancar(minutos)
	contas.passaram += randi_range(1, 3)
	Vida.mudar_estresse(-2.0)
	Vida.mudar_energia(2.0)


# ---------- Fim e gravação ----------

func resumo(completa: bool = true) -> Dictionary:
	var r := contas.duplicate()
	r.merge(Regras.nota_blitz(contas))
	if not completa:
		r.nota = r.nota / 2
	r.completa = completa
	r.texto = "Passaram %d, parados %d\nLiberados %d, autuados %d, conduzidos %d\nRecusas ao bafômetro %d, veículos recuperados %d\n\nEscolha de quem parar: %d de 30\nMedida certa: %d de 40\nOlho na pista: %d de 20\nMontagem: %d de 10" % [
		contas.passaram + contas.paradas, contas.paradas, contas.liberados, contas.autuados, contas.conduzidos, contas.recusas,
		contas.recuperados, r.selecao, r.decisao, r.fluxo, r.montagem]
	if r.desconto > 0:
		r.texto += "\nDesconto por excesso ou vista grossa: %d" % r.desconto
	return r


func exportar() -> Dictionary:
	return {"ponto": ponto.id, "fase": fase, "fim": fim, "contas": contas, "casos": casos_da_noite, "prancheta": prancheta,
		"roubado": ficha_roubado, "retornos": _retornos}


func _retomar(s: Dictionary) -> void:
	fase = s.fase
	fim = int(s.fim)
	for k in s.contas:
		contas[k] = s.contas[k] if s.contas[k] is bool else int(s.contas[k])
	casos_da_noite = s.casos
	prancheta = s.prancheta
	ficha_roubado = s.roubado
	Veiculos.registro[ficha_roubado.placa] = ficha_roubado
	_retornos = s.retornos
	if fase == "deslocamento":
		Interface.definir_objetivo("Vá para a blitz: %s" % Mundo.endereco_em(_base), _base + _lat * 5.5)
	elif fase == "montagem":
		_comecar_montagem()
	else:
		_trazer_equipe()
		_montar_tudo()
		_comecar_fluxo()


func desmontar() -> void:
	if morto:
		return
	Veiculos.liberar_trecho("blitz")
	Interface.definir_objetivo("")
	for n in _colegas:
		if is_instance_valid(n):
			var b: Node = n.ponto_mao().get_node_or_null("BastaoBlitz")
			if b:
				b.queue_free()
	super()
