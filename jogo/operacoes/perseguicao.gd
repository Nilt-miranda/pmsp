extends "res://operacoes/controle.gd"
## Uma perseguição curta, de moto (ROCAM) ou de viatura (furou a blitz).
## Aqui ficam o caminho do fugitivo, o risco para terceiros, o rádio, o cerco e o desfecho.
## Teclas durante a fuga: 1 passa o QTH, 2 pede cerco, 3 aborta.

const Regras := preload("res://operacoes/regras.gd")
const DIST_PERDIDO := 130.0
const TEMPO_PERDIDO := 9.0
const QTH_VALE := 22.0

signal terminou(resultado: Dictionary)

var fugitivo: Node3D
var viatura: Node3D
var condutor: Node3D
var info := {} ## {"motivo", "natureza", "roubado", "condutor"}
var moto := false
var fase := "fuga" ## fuga, captura, fim
var desfecho := "" ## rendicao, queda, fuga, abortada, cancelada
var risco := {"valor": 0.0, "nivel": "baixo", "motivos": []}
var pressao := 0.0 ## 0 a 100: quanto o fugitivo sente que não vai dar
var tempo := 0.0
var contramao := false
var cerco := "" ## "", "pedido", "armado"
var falta_cerco := 0.0
var qth_em := -999.0 ## quando o último QTH foi passado
var tempo_alto := 0.0
var queda_por_contato := false

var _xs := []
var _zs := []
var _meia_x := []
var _meia_z := []
var _nos: Array[Vector2i] = [] ## próximos cruzamentos do fugitivo
var _anterior := Vector2i(-1, -1)
var _contramao_trechos := []
var _perdido := 0.0
var _t_risco := 0.0
var _t_visao := 0.0
var _ve := true
var _no_cerco := Vector2i(-1, -1)
var _avisou_risco := false
var _coragem := randf_range(0.8, 1.25) ## quanto maior, mais demora a se render
var _placa := ""
var _prendendo := false
var _vel := 60.0
var _t_captura := 0.0
var _a_bordo := false
var _seguindo := false
var _espera_sair := 0.0 ## segundos que a viatura já esperou o fugitivo passar por ela
var _travado := 0.0 ## segundos com o fugitivo sem sair do lugar


func iniciar(v: Node3D, da_equipe: Node3D, dados: Dictionary) -> void:
	fugitivo = v
	viatura = da_equipe
	info = dados
	condutor = info.get("condutor")
	_soltos.append(v)
	if is_instance_valid(condutor):
		_pessoas.append(condutor)
	moto = v.ficha.modelo in ["moto", "moto_rocam"]
	_placa = v.ficha.placa
	var ruas: Dictionary = Dados.mapa().ruas
	for r in ruas.norte_sul:
		_xs.append(float(r.x))
		_meia_x.append(r.largura / 2.0)
	for r in ruas.leste_oeste:
		_zs.append(float(r.z))
		_meia_z.append(r.largura / 2.0)
	fugitivo.parar_ia() # a fuga agora é conduzida por aqui
	_embarcar()
	Eventos.colisao_veiculo.connect(_ao_colidir)
	_planejar()
	Copom.transmitir(Jogo.nome_guerra, "COPOM, prioridade. %s em fuga, placa %s, %s." % ["Moto" if moto else "Veículo", Copom.fonetico(_placa), Mundo.endereco_em(v.global_position)])
	qth_em = 0.0
	Interface.definir_objetivo("Acompanhe sem se arriscar")


func _embarcar() -> void:
	var j := Jogo.jogador
	if not is_instance_valid(viatura):
		return
	if j.veiculo != viatura:
		if j.veiculo != null:
			j.veiculo.sair(j)
		var banco := "motorista" if Carreira.pode_dirigir_viatura() else "passageiro"
		if viatura == Quartel.viatura:
			banco = Quartel.assento_do_jogador()
		if not viatura.entrar(j, banco):
			viatura.entrar(j) # banco ocupado por colega: vai no que estiver livre
	_vigiar_viatura(0.0)
	viatura.ligar_giroflex(true)
	if not viatura.sirene:
		Interface.notificar("Sirene: tecla G.")


## A viatura só persegue com o jogador dentro. Se ele desce ela para em silêncio; se volta, retoma.
func _vigiar_viatura(delta: float) -> void:
	if not is_instance_valid(viatura):
		return
	var dentro: bool = Jogo.jogador.veiculo == viatura
	if _a_bordo and not dentro:
		viatura.ligar_sirene(false)
		viatura.parar_ia()
	if dentro != _a_bordo:
		_a_bordo = dentro
		_seguindo = false
		_espera_sair = 0.0
	if not dentro or _seguindo or Jogo.jogador.assento == "motorista":
		return
	# Saindo antes de ele passar, a viatura daria a volta no quarteirão e cruzaria na frente dele; com ele ao lado, daria ré.
	_espera_sair += delta
	if viatura.to_local(fugitivo.global_position).z < -12.0 or _espera_sair > 6.0:
		_seguindo = true
		viatura.seguir_veiculo(fugitivo, 11.0)


func centro(n: Vector2i) -> Vector3:
	return Vector3(_xs[n.x], 0, _zs[n.y])


# ---------- Caminho do fugitivo ----------

## Escolhe os próximos cruzamentos fugindo de quem persegue.
func _planejar() -> void:
	var p := fugitivo.global_position
	if _nos.is_empty():
		_nos.append(_no_a_frente(p))
		_anterior = _mais_perto(p) if _mais_perto(p) != _nos[0] else _vizinho_atras(p)
		_contramao_trechos = [false]
	while _nos.size() < 3:
		var de: Vector2i = _nos[-2] if _nos.size() > 1 else _anterior
		_nos.append(_escolher_saida(_nos[-1], de))
		_contramao_trechos.append(randf() < 0.08 + pressao / 500.0)
	contramao = _contramao_trechos[0]
	_vel = (58.0 if not moto else 64.0) + pressao * 0.12 + randf_range(-6.0, 8.0)
	fugitivo.seguir_rota(_pontos(), _vel, {"ignorar_semaforo": true, "desviar": true, "urgente": true})


func _mais_perto(p: Vector3) -> Vector2i:
	var m := Vector2i.ZERO
	for i in _xs.size():
		if absf(_xs[i] - p.x) < absf(_xs[m.x] - p.x):
			m.x = i
	for i in _zs.size():
		if absf(_zs[i] - p.z) < absf(_zs[m.y] - p.z):
			m.y = i
	return m


## Cruzamento à frente no rumo em que o veículo aponta.
func _no_a_frente(p: Vector3) -> Vector2i:
	var d := -fugitivo.global_basis.z
	var n := _mais_perto(p)
	var ao_longo_x := absf(_zs[n.y] - p.z) < absf(_xs[n.x] - p.x)
	if absf(_zs[n.y] - p.z) < 6.0 and absf(_xs[n.x] - p.x) < 6.0:
		ao_longo_x = absf(d.x) > absf(d.z)
	var passo := Vector2i(int(signf(d.x)), 0) if ao_longo_x else Vector2i(0, int(signf(d.z)))
	var falta := (centro(n) - p).dot(Vector3(passo.x, 0, passo.y))
	if falta < 12.0:
		n += passo
	return _dentro(n)


func _vizinho_atras(p: Vector3) -> Vector2i:
	var d := (centro(_nos[0]) - p)
	var passo := Vector2i(int(signf(d.x)), 0) if absf(d.x) > absf(d.z) else Vector2i(0, int(signf(d.z)))
	return _nos[0] - passo


func _dentro(n: Vector2i) -> Vector2i:
	return Vector2i(clampi(n.x, 0, _xs.size() - 1), clampi(n.y, 0, _zs.size() - 1))


func _escolher_saida(em: Vector2i, de: Vector2i) -> Vector2i:
	var melhor := de
	var nota := -INF
	var perseguidor: Vector3 = viatura.global_position if is_instance_valid(viatura) else Jogo.jogador.global_position
	for passo in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.UP, Vector2i.DOWN]:
		var n: Vector2i = em + passo
		if n == de or _dentro(n) != n:
			continue
		var valor := centro(n).distance_to(perseguidor) / 120.0 + randf() * 1.6
		if valor > nota:
			nota = valor
			melhor = n
	return melhor


func _pontos() -> PackedVector3Array:
	var r := PackedVector3Array()
	var de := _anterior
	var p := fugitivo.global_position
	for i in _nos.size():
		var para := _nos[i]
		var d := (centro(para) - centro(de)).normalized()
		var meia: float = _meia_z[para.y] if absf(d.x) > 0.5 else _meia_x[para.x]
		var lado := d.cross(Vector3.UP) * meia * (-0.5 if _contramao_trechos[i] else 0.5)
		var ini := centro(de) + d * 13.0 + lado
		var fim_t := centro(para) - d * 13.0 + lado
		if i == 0:
			ini = p + d * 8.0
			var falta := (fim_t - p).dot(d)
			if falta > 26.0:
				r.append(p + d * 6.0)
				r.append(p + d * 22.0 + lado * 0.0 + (centro(de) + lado - p).slide(d) * Vector3(1, 0, 1))
			if falta > 4.0:
				r.append(fim_t)
		else:
			# Curva suave entre o fim do trecho anterior e o começo deste.
			var a := r[-1] if not r.is_empty() else p
			var canto := centro(de)
			for k in range(1, 5):
				var t := k / 5.0
				r.append(a.lerp(canto, t).lerp(canto.lerp(ini, t), t))
			r.append(ini)
			r.append(fim_t)
		de = para
	for i in r.size():
		r[i].y = 0.0
	return r


# ---------- Laço ----------

func _physics_process(delta: float) -> void:
	if morto or Jogo.jogador == null:
		return
	if fase == "captura":
		_vigiar_captura(delta)
		return
	if fase != "fuga":
		return
	if not is_instance_valid(fugitivo):
		_concluir("fuga")
		return
	tempo += delta
	var p := fugitivo.global_position
	var eu: Vector3 = Jogo.jogador.global_position
	var dist := dist_plana(p, eu)
	_vigiar_viatura(delta)
	_vigiar_visao(delta, dist)
	if fase != "fuga":
		return
	_vigiar_travado(delta, dist)
	if fase != "fuga":
		return
	_vigiar_cruzamento(p, dist)
	if fase != "fuga":
		return
	_medir_risco(delta, p, eu)
	_vigiar_cerco(delta)
	if fase != "fuga":
		return
	# Colado e com a fuga lenta o fugitivo cansa; longe, respira.
	if dist < 22.0:
		pressao += delta * (4.2 if dist > 6.0 else 5.5) / _coragem
	else:
		pressao -= delta * 0.8
	pressao = clampf(pressao, 0.0, 100.0)
	if pressao >= 100.0:
		_concluir("rendicao")
		return
	_ler_teclas()


func _vigiar_visao(delta: float, dist: float) -> void:
	_t_visao -= delta
	if _t_visao <= 0.0:
		_t_visao = 0.3
		_ve = dist < DIST_PERDIDO and (dist < 35.0 or _linha_livre())
	_perdido = 0.0 if _ve else _perdido + delta
	if _perdido > TEMPO_PERDIDO:
		_concluir("fuga")


## Fechado no trânsito: com a polícia perto acabou a fuga; longe, procura outro caminho.
func _vigiar_travado(delta: float, dist: float) -> void:
	if fugitivo.velocidade_kmh() > 6.0:
		_travado = 0.0
		return
	_travado += delta
	if _travado > 4.5 and dist < 35.0:
		Interface.notificar("Ficou sem saída no trânsito.")
		_concluir("rendicao")
	elif _travado > 8.0:
		_travado = 0.0
		_nos.clear()
		_planejar()


func _linha_livre() -> bool:
	var de: Vector3 = Jogo.jogador.global_position + Vector3.UP * 1.5
	var q := PhysicsRayQueryParameters3D.create(de, fugitivo.global_position + Vector3.UP, 1)
	return Jogo.jogador.get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _vigiar_cruzamento(p: Vector3, dist: float) -> void:
	if dist_plana(p, centro(_nos[0])) > 11.0:
		return
	if _nos[0] == _no_cerco and cerco == "armado":
		_chegou_no_cerco()
		if fase != "fuga":
			return
	var virou := (_nos[1] - _nos[0]) != (_nos[0] - _anterior)
	if virou and moto and randf() < chance_queda(fugitivo.velocidade_kmh(), dist):
		_concluir("queda")
		return
	_anterior = _nos.pop_front()
	_contramao_trechos.pop_front()
	_planejar()


## Curva fechada derruba moto: quanto mais rápido e mais apertado por quem persegue, pior.
static func chance_queda(vel_kmh: float, dist: float) -> float:
	return clampf((vel_kmh - 30.0) / 60.0, 0.0, 1.0) * 0.3 + (0.2 if dist < 8.0 else 0.0)


func _medir_risco(delta: float, p: Vector3, eu: Vector3) -> void:
	_t_risco -= delta
	if _t_risco <= 0.0:
		_t_risco = 0.4
		var minha := 0.0
		if is_instance_valid(viatura):
			minha = viatura.velocidade_kmh()
		var gente := {}
		for n in Populacao.perto(p, 22.0) + Populacao.perto(eu, 16.0):
			if n != condutor and n.ficha.papel != "policial":
				gente[n] = true
		risco = Regras.avaliar_risco({"vel_kmh": maxf(minha, fugitivo.velocidade_kmh()), "pedestres": gente.size(),
			"contramao": contramao, "hora": Relogio.hora()})
	if risco.nivel == "alto" and dist_plana(p, eu) < 70.0:
		tempo_alto += delta
		if not _avisou_risco:
			_avisou_risco = true
			Copom.transmitir("COPOM", "Avalie o risco para terceiros. Se não der com segurança, interrompa. A placa já está no ar.")


func _ao_colidir(v: Node3D, com: Node, forca: float) -> void:
	if fase != "fuga" or forca < 3.0:
		return
	if v == fugitivo or com == fugitivo:
		# Só responde pelo contato quem está ao volante.
		queda_por_contato = (v == viatura or com == viatura) and Jogo.jogador.veiculo == viatura and Jogo.jogador.assento == "motorista"
		if moto:
			_concluir("queda")
		elif forca > 7.0:
			_concluir("rendicao")


# ---------- Rádio e cerco ----------

func _ler_teclas() -> void:
	if not Jogo.controle_livre():
		return
	if Input.is_action_just_pressed("arma_1"):
		passar_qth()
	elif Input.is_action_just_pressed("arma_2"):
		pedir_cerco()
	elif Input.is_action_just_pressed("guardar_arma"):
		abortar()


func passar_qth() -> void:
	if fase != "fuga" or (tempo - qth_em < 3.0 and qth_em > 0.0):
		return
	qth_em = tempo
	var d := -fugitivo.global_basis.z
	var rumo := ("leste" if d.x > 0.0 else "oeste") if absf(d.x) > absf(d.z) else ("sul" if d.z > 0.0 else "norte")
	Copom.transmitir(Jogo.nome_guerra, "QTH %s, sentido %s." % [Mundo.endereco_em(fugitivo.global_position), rumo])


func pedir_cerco() -> void:
	if fase != "fuga" or cerco != "":
		return
	if tempo - qth_em > QTH_VALE:
		Copom.transmitir("COPOM", "Informe o QTH atual para mandar o apoio.")
		return
	cerco = "pedido"
	falta_cerco = demora_cerco(Relogio.hora())
	Copom.transmitir(Jogo.nome_guerra, "Solicito cerco. Mantendo distância e visual.")
	Copom.transmitir("COPOM", "QSL. Apoio se posicionando. Continue passando o QTH.")


## Segundos reais até o apoio fechar um cruzamento. De noite há menos viaturas.
static func demora_cerco(hora: int) -> float:
	return randf_range(12.0, 18.0) if hora >= 6 and hora < 20 else randf_range(18.0, 27.0)


func _vigiar_cerco(delta: float) -> void:
	if cerco != "pedido":
		return
	falta_cerco -= delta
	if falta_cerco > 0.0:
		return
	if tempo - qth_em > QTH_VALE:
		falta_cerco = 6.0
		Copom.transmitir("COPOM", "Apoio sem referência. Qual o QTH?")
		return
	_armar_cerco()


## Duas viaturas atravessadas no segundo cruzamento à frente.
func _armar_cerco() -> void:
	cerco = "armado"
	_no_cerco = _nos[1]
	var c := centro(_no_cerco)
	var d := (c - centro(_nos[0])).normalized()
	var lado := d.cross(Vector3.UP)
	for s in [-1.0, 1.0]:
		var v := criar_veiculo("viatura_duster", Transform3D(Basis.looking_at(lado * s), c + d * 5.0 + lado * s * 3.2 + Vector3.UP * 0.1))
		if v:
			v.ligar_giroflex(true)
	Copom.transmitir("COPOM", "Cerco montado na %s." % Mundo.endereco_em(c))


func _chegou_no_cerco() -> void:
	resolver_cerco(randf())


## sorte de 0 a 1. Parar é o mais comum; moto rápida pode cair; poucos passam pelo vão.
func resolver_cerco(sorte: float) -> void:
	cerco = "furado"
	if sorte < 0.68 + pressao / 400.0:
		_concluir("rendicao")
	elif moto and sorte < 0.88:
		_concluir("queda")
	else:
		pressao += 25.0
		Copom.transmitir("COPOM", "Passou pelo cerco. Equipes no encalço.")
		cerco = ""


func abortar() -> void:
	if fase == "fuga":
		_concluir("abortada")


# ---------- Desfecho ----------

func _concluir(qual: String) -> void:
	if fase != "fuga":
		return
	desfecho = qual
	fase = "fim"
	if is_instance_valid(viatura):
		viatura.apagar_emergencia()
		if Jogo.jogador.assento != "motorista":
			viatura.parar_ia()
	match qual:
		"rendicao", "queda":
			_comecar_captura()
		"abortada":
			var a := Regras.avaliar_aborto(risco.nivel, qth_em > 0.0 or tempo < QTH_VALE)
			Copom.transmitir(Jogo.nome_guerra, "COPOM, interrompo o acompanhamento. Risco para terceiros. Placa %s." % Copom.fonetico(_placa))
			Copom.transmitir("COPOM", "QSL. Decisão registrada. Equipes seguem com a placa.")
			if a.correto:
				Carreira.pontuar(a.pontos, "Interrompeu a perseguição na hora certa")
			_sumir()
			_finalizar({"boa_decisao": a.correto})
		"fuga":
			Copom.transmitir(Jogo.nome_guerra, "COPOM, perdi o visual na %s." % Mundo.endereco_em(Jogo.jogador.global_position))
			_sumir()
			_finalizar({"boa_decisao": tempo_alto < 12.0})


func _sumir() -> void:
	if is_instance_valid(fugitivo):
		fugitivo.circular(50.0) # some no trânsito em vez de parar no fim da rota


func _comecar_captura() -> void:
	fase = "captura"
	fugitivo.parar_ia()
	if is_instance_valid(condutor) and condutor.get("veiculo") == fugitivo:
		fugitivo.sair(condutor)
	elif not is_instance_valid(condutor):
		condutor = fugitivo.fazer_descer()
		if condutor:
			_pessoas.append(condutor)
	if not is_instance_valid(condutor):
		_finalizar({"boa_decisao": true})
		return
	if desfecho == "queda":
		if moto:
			fugitivo.tombar()
		Audio.tocar("batida", fugitivo.global_position)
		condutor.render()
		condutor.animar("caido")
		Copom.transmitir(Jogo.nome_guerra, "COPOM, condutor caiu na %s. Solicito Resgate." % Mundo.endereco_em(fugitivo.global_position))
		if queda_por_contato:
			Interface.notificar("Houve contato da viatura com a moto. Vai ter apuração.", "ruim")
		else:
			Interface.notificar("Ele caiu sozinho na curva.")
	else:
		condutor.render()
		Copom.transmitir(Jogo.nome_guerra, "COPOM, veículo parado na %s. Condutor se entregou." % Mundo.endereco_em(fugitivo.global_position))
	Interface.definir_objetivo("Desça e aborde o condutor", condutor.global_position)


## Se o jogador some ou demora demais, a equipe de apoio faz a prisão.
func _vigiar_captura(delta: float) -> void:
	if _prendendo:
		return
	_t_captura += delta
	if not is_instance_valid(condutor):
		_finalizar({"boa_decisao": true, "preso": false})
	elif _t_captura > 75.0:
		Interface.notificar("O apoio chegou antes e fez a prisão.")
		condutor.algemar()
		_finalizar({"boa_decisao": true, "preso": true})


func usar_tecla() -> bool:
	if fase == "fuga":
		return true
	if fase != "captura" or _prendendo or not is_instance_valid(condutor):
		return false
	if Jogo.jogador.veiculo != null or dist_plana(Jogo.jogador.global_position, condutor.global_position) > 8.0:
		return false
	_prender()
	return true


func _prender() -> void:
	_prendendo = true
	if desfecho == "queda":
		var i := await perguntar("Condutor no chão", "Está consciente, reclama do braço. A moto ficou de lado.", [
			{"texto": "Isolar o local e esperar o Resgate com ele", "dica": "Primeiro o socorro."}, {"texto": "Levantar e algemar já"}])
		if morto:
			return
		if i == 0:
			Relogio.avancar(12)
			if morto:
				return
			Copom.transmitir("COPOM", "Resgate no local. Condutor socorrido sob escolta ao pronto-socorro.")
			_finalizar({"boa_decisao": true, "preso": true, "socorreu": true})
			return
		Carreira.pontuar(-8, "Não aguardou o Resgate para o ferido")
		condutor.levantar()
	# Com "ocorrencia" preenchida a abordagem não manda o jogador ao DP: quem conduz é o apoio.
	var r := await abordar(condutor, {"motivo": info.motivo, "fundada": true, "autor": true, "ocorrencia": {"tipo": "perseguicao", "natureza": info.natureza}})
	if morto:
		return
	var preso: bool = r.get("decisao", "") == "detido" or (is_instance_valid(condutor) and condutor.algemado)
	_finalizar({"boa_decisao": preso and desfecho != "queda" or preso and not queda_por_contato, "preso": preso, "excessos": r.get("excessos", 0)})


func _finalizar(extra: Dictionary) -> void:
	if fase == "acabou":
		return
	fase = "acabou"
	Interface.definir_objetivo("")
	var r := {"desfecho": desfecho, "tempo": tempo, "tempo_risco_alto": tempo_alto, "contato": queda_por_contato, "placa": _placa,
		"preso": false, "boa_decisao": false}
	r.merge(extra, true)
	if tempo_alto > 15.0 and desfecho != "abortada":
		r.boa_decisao = false
		Carreira.pontuar(-10, "Manteve a perseguição com risco alto para terceiros")
	if queda_por_contato:
		r.boa_decisao = false
		Carreira.punir("media", "Contato da viatura com o veículo em fuga")
	elif r.preso and r.boa_decisao:
		Carreira.pontuar(15, "Prisão após acompanhamento seguro")
	if r.preso and info.get("roubado", false) and is_instance_valid(fugitivo):
		Veiculos.registro[_placa].situacao = "regular"
	if is_instance_valid(condutor) and r.preso and not condutor.algemado:
		condutor.algemar()
	# Quem chamou decide quando a cena some; ver Operacoes.
	Operacoes.guardar_restos(_soltos, _pessoas)
	_soltos = []
	_pessoas = []
	terminou.emit(r)
	desmontar()


func desmontar() -> void:
	if morto:
		return
	if fase != "acabou":
		fase = "acabou"
		desfecho = "cancelada"
		if is_instance_valid(viatura):
			viatura.apagar_emergencia()
			if Jogo.jogador and Jogo.jogador.veiculo == viatura and Jogo.jogador.assento != "motorista":
				viatura.parar_ia()
		terminou.emit({"desfecho": "cancelada", "boa_decisao": false, "preso": false, "placa": _placa})
	super()
