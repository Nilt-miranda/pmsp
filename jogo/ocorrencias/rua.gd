extends Node
## A rua viva: o que acontece na patrulha sem o rádio chamar. Um acontecimento por vez, com prazo, e tudo o que ele criou
## vai embora no fim. Regras em docs/TAREFAS_03.md.
##
## evento = {"id": int, "tipo": String, "fase": String, "pos": Vector3, "npc": Node3D|null, "veiculo": Node3D|null,
##   "placa": String, "motivo": String, "crime": bool, "visto": bool, "ate": minuto}
## `comecou` sai quando o jogador pode perceber: aceno, crime à vista, busca aceita, placa confirmada.
## `terminou` só sai de quem começou. como: "ocorrencia" (virou Ocorrencias.ativa, já posta quando o sinal sai), "resolvido",
##   "copom", "ignorado", "abandonado" (flagrante visto de perto e largado), "recusado", "achado", "perdido", "cancelado".

signal comecou(evento: Dictionary)
signal terminou(evento: Dictionary, como: String)

const Denuncias := preload("res://ocorrencias/denuncias.gd")
const Lugares := preload("res://ocorrencias/lugares.gd")
const Interativo := preload("res://comum/componentes/interativo.gd")
const TIPOS := ["denuncia", "roubado_parado", "flagrante", "camera"]
## O roubado parado não entra no sorteio: ele já está na rua, à espera de quem ler a placa.
const PESOS := {"denuncia": 5.0, "flagrante": 3.5, "camera": 2.0}
const INTERVALO := [60, 120] ## minutos de jogo entre um acontecimento e o próximo
const DEPOIS_DE_OCORRENCIA := 30
const TENTA_DE_NOVO := 6 ## não achou lugar ou gente agora
const TENTATIVAS := 3 ## quantas vezes o tipo sorteado insiste, se ninguém chegou a vê-lo, antes de outro sorteio
const VISTO_ATE := 78.0
const ENTRA_NA_CENA := 22.0
const PERTO_DEMAIS := 40.0 ## flagrante largado a menos que isso rende fala do colega
const JANELA := 10.0 ## conversa pela janela da viatura parada, mesmo com a pessoa na calçada do outro lado
const LONGE := 110.0
const LUGAR_DE := 140.0 ## denúncia de um lugar do mapa: a cena nasce longe dos olhos
const LUGAR_ATE := 420.0 ## e perto o bastante para alguém ter visto e vir contar
const PRAZO := {"denuncia": 40, "roubado_parado": 90, "preparo": 25, "flagrante": 22, "camera": 60}

var ligada := true

var _ev := {}
var _comecou := false
var _proximo := 1 << 40 ## minuto do próximo; a patrulha marca ao sair
var _proximo_id := 1
var _crimes_seguidos := 0
var _ultimo_motivo := ""
var _ultimo_tipo := ""
var _vez := "" ## tipo sorteado que ainda não aconteceu
var _tentou := 0
var _ensaio: RefCounted ## roteiro montado do flagrante, antes de virar ocorrência
var _alca: Node3D
var _parado_ha := 0.0
var _espera := 0.0
var _geracao := 0
var _placa_camera := ""
var _rng := RandomNumberGenerator.new()


# --- Contrato ---------------------------------------------------------------------

## O acontecimento em curso ({} = nada).
func atual() -> Dictionary:
	return _ev


## Começa agora, sem esperar o ritmo. false se o momento não permite ou não há lugar. dados, opcionais:
## "motivo" (denúncia), "ocorrencia", "variacao" e "pos" (flagrante), "ficha" (câmera e roubado parado),
## "ja": true (o flagrante começa sem esperar ser visto).
func forcar(tipo: String, dados := {}) -> bool:
	if not tipo in TIPOS:
		push_error("Rua: acontecimento desconhecido: " + tipo)
		return false
	if not _ev.is_empty() or not Ocorrencias.livre_para_rua():
		return false
	_ev = _novo_evento(tipo)
	_comecou = false
	_parado_ha = 0.0
	var deu := false
	match tipo:
		"denuncia":
			deu = _abrir_denuncia(dados)
		"roubado_parado":
			deu = _abrir_roubado(dados)
		"flagrante":
			deu = _abrir_flagrante(dados)
		"camera":
			deu = _abrir_camera(dados)
	if not deu:
		_ev = {}
	return deu


## Acaba com o que estiver acontecendo e limpa a cena.
func encerrar(motivo: String = "cancelado") -> void:
	if _ev.is_empty():
		return
	var ev := _ev
	var avisar := _comecou
	_geracao += 1
	_ev = {}
	_comecou = false
	if avisar:
		_ultimo_tipo = ev.tipo
	_limpar(ev)
	# O que ninguém chegou a ver não gasta a vez: o mesmo tipo tenta de novo daqui a pouco.
	_marcar(_rng.randi_range(INTERVALO[0], INTERVALO[1]) if avisar else TENTA_DE_NOVO * 2)
	if avisar:
		terminou.emit(ev, motivo)


func _novo_evento(tipo: String) -> Dictionary:
	_proximo_id += 1
	return {"id": _proximo_id - 1, "tipo": tipo, "fase": "preparo", "pos": Jogo.jogador.global_position, "npc": null, "veiculo": null,
		"placa": "", "motivo": "", "crime": tipo != "denuncia", "visto": false, "ate": Relogio.minutos + int(PRAZO[tipo])}


# --- Ritmo ------------------------------------------------------------------------

func _ready() -> void:
	_rng.randomize()
	Eventos.abordagem_iniciada.connect(_ao_abordar)


func _marcar(daqui_a: int) -> void:
	_proximo = Relogio.minutos + daqui_a


## Chamados por ocorrencias.gd.
func ao_iniciar_servico() -> void:
	_marcar(_rng.randi_range(INTERVALO[0], INTERVALO[1]))


func ao_aceitar_ocorrencia() -> void:
	_proximo = maxi(_proximo, Relogio.minutos + INTERVALO[0])


func ao_encerrar_ocorrencia() -> void:
	_proximo = maxi(_proximo, Relogio.minutos + DEPOIS_DE_OCORRENCIA)


func novo_jogo() -> void:
	descartar()
	_proximo = 1 << 40
	_crimes_seguidos = 0
	_ultimo_motivo = ""
	_ultimo_tipo = ""
	_vez = ""
	_placa_camera = ""


## Some com tudo sem avisar ninguém (volta ao menu, antes de carregar).
func descartar() -> void:
	if _ev.is_empty():
		return
	var ev := _ev
	_geracao += 1
	_ev = {}
	_comecou = false
	_limpar(ev)


func exportar() -> Dictionary:
	return {"proximo": _proximo, "crimes_seguidos": _crimes_seguidos, "ultimo_motivo": _ultimo_motivo}


func importar(d: Dictionary) -> void:
	_crimes_seguidos = int(d.get("crimes_seguidos", 0))
	_ultimo_motivo = str(d.get("ultimo_motivo", ""))
	# Save de antes da rua viva, no meio de um turno: marca a partir de agora.
	_proximo = int(d.get("proximo", Relogio.minutos + INTERVALO[0]))


func minuto() -> void:
	if not _ev.is_empty():
		if Relogio.minutos >= int(_ev.ate) and not _ev.fase in ["conversa", "aviso"]:
			_venceu()
		return
	if not ligada or Relogio.minutos < _proximo or not Ocorrencias.livre_para_rua() or not Jogo.controle_livre():
		return
	if _vez == "" or _tentou >= TENTATIVAS:
		var pesos := PESOS.duplicate()
		if _ultimo_tipo in ["flagrante", "camera"]:
			pesos.erase(_ultimo_tipo)
		_vez = _sortear(pesos)
		_tentou = 0
	_tentou += 1
	if not forcar(_vez):
		_marcar(TENTA_DE_NOVO)


func _sortear(pesos: Dictionary) -> String:
	var total := 0.0
	for k: String in pesos:
		total += float(pesos[k])
	var r := _rng.randf() * total
	for k: String in pesos:
		r -= float(pesos[k])
		if r <= 0.0:
			return k
	return pesos.keys()[-1]


func _venceu() -> void:
	match _ev.tipo:
		"camera":
			Copom.transmitir("COPOM", "Viatura, a câmera perdeu o veículo. Retome a patrulha.")
			encerrar("perdido")
		"flagrante":
			if _ev.fase == "acao":
				_ev.fase = "fim"
				_ev.ate = Relogio.minutos + 8
				_ensaio.fim_do_flagrante()
			else:
				encerrar(_como_largou())
		_:
			encerrar("ignorado")


func _process(delta: float) -> void:
	if _ev.is_empty():
		return
	_espera -= delta
	if _espera > 0.0:
		return
	var passou := 0.25 - _espera
	_espera = 0.25
	if Jogo.jogador == null or not Jogo.jogador.is_inside_tree():
		descartar()
		return
	if Jogo.estado != Jogo.Estado.JOGANDO:
		return
	if not Ocorrencias.pode_seguir_na_rua(_ev.tipo):
		encerrar("cancelado")
		return
	match _ev.tipo:
		"denuncia":
			_cuidar_denuncia(passou)
		"flagrante":
			_cuidar_flagrante()
		"camera":
			_cuidar_camera()
		"roubado_parado":
			if not is_instance_valid(_ev.veiculo):
				encerrar("cancelado")


func _comecar() -> void:
	_comecou = true
	_vez = ""
	comecou.emit(_ev)


func _limpar(ev: Dictionary) -> void:
	if ev.fase == "conversa":
		Interface.cancelar_escolha()
	if is_instance_valid(_alca):
		_alca.queue_free()
	_alca = null
	if is_instance_valid(ev.npc):
		if ev.npc.desistiu.is_connected(_ao_desistir):
			ev.npc.desistiu.disconnect(_ao_desistir)
		ev.npc.parar_de_chamar()
		Populacao.liberar(ev.npc)
	if _ensaio != null:
		Populacao.acalmar(ev.pos)
		_ensaio.limpar(false)
		Ocorrencias.guardar_carros(_ensaio.carros)
		_ensaio = null
	if ev.tipo == "camera":
		if is_instance_valid(ev.veiculo) and ev.veiculo.motorista != Jogo.jogador and Ocorrencias.ativa.is_empty() \
				and not Abordagem.em_andamento and not Operacoes.em_perseguicao():
			Veiculos.dispensar(ev.veiculo)
		if ev.fase == "busca" and Ocorrencias.ativa.is_empty():
			Interface.definir_objetivo("")
			Quartel.atualizar_objetivo()
	elif ev.tipo == "roubado_parado" and ev.fase == "parado" and is_instance_valid(ev.veiculo):
		Ocorrencias.guardar_carros([ev.veiculo])


# --- O que o jogador vê -------------------------------------------------------------

## Ponto que a câmera não mostra agora: longe, fora do quadro ou atrás de parede.
func escondido(p: Vector3) -> bool:
	return p.distance_to(_olho()) > 80.0 or not a_vista(p)


func a_vista(p: Vector3) -> bool:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return false
	return (cam.is_position_in_frustum(p + Vector3.UP * 1.6) or cam.is_position_in_frustum(p + Vector3.UP * 0.2)) \
		and _sem_parede(cam.global_position, p + Vector3.UP * 1.4)


func _olho() -> Vector3:
	var cam := get_viewport().get_camera_3d()
	return cam.global_position if cam else Jogo.jogador.global_position


func _sem_parede(de: Vector3, para: Vector3) -> bool:
	return Jogo.jogador.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(de, para, 1)).is_empty()


## Para onde o jogador está indo: o carro, ou o corpo dele.
func _frente() -> Vector3:
	var quem: Node3D = Jogo.jogador.veiculo if Jogo.jogador.veiculo else Jogo.jogador
	return -quem.global_basis.z.slide(Vector3.UP).normalized()


## Calçada entre `de` e `ate` metros, de preferência na mesma rua e à frente, onde ninguém vê a cena nascer.
## De carro, só vale o que está adiante. `folga`: metros para cada lado que também precisam estar escondidos. null se não há.
func _lugar(de: float, ate: float, folga: float) -> Variant:
	var j: Vector3 = Jogo.jogador.global_position
	var frente := _frente()
	var porta := Dados.vetor(Dados.lugar("batalhao").porta)
	var melhor: Variant = null
	var nota := -INF
	for i in 28:
		var p: Vector3 = Mundo.calcada_perto(j + Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 28.0) * _rng.randf_range(de, ate))
		var d := p.distance_to(j)
		if d < de or d > ate or Mundo.bairro_em(p) == "" or p.distance_to(porta) < 45.0:
			continue
		var adiante := (p - j).normalized().dot(frente)
		if Jogo.jogador.veiculo and adiante < 0.3:
			continue
		if not [Vector3.ZERO, Vector3.RIGHT * folga, Vector3.LEFT * folga, Vector3.BACK * folga, Vector3.FORWARD * folga].all(
				func(o: Vector3) -> bool: return escondido(p + o)):
			continue
		var n := _rng.randf() + adiante * (2.0 if Jogo.jogador.veiculo else 0.6)
		if _sem_parede(j + Vector3.UP * 1.6, p + Vector3.UP * 1.4):
			n += 2.0
		if n > nota:
			nota = n
			melhor = p
	return melhor


# --- Denúncia -------------------------------------------------------------------------

func _abrir_denuncia(dados: Dictionary) -> bool:
	var id: String = dados.get("motivo", "")
	if id == "":
		id = _sortear_motivo()
	if not Denuncias.MOTIVOS.has(id):
		push_error("Rua: denúncia desconhecida: " + id)
		return false
	var m: Dictionary = Denuncias.MOTIVOS[id]
	if not _lugar_serve(m):
		return false
	var n := _denunciante(m.get("genero", ""))
	if n == null:
		return false
	n.dono = "rua"
	_ev.merge({"npc": n, "pos": n.global_position, "motivo": id, "crime": m.get("crime", false), "fase": "espera",
		"onde": Lugares.calcada(m.lugar) if m.has("lugar") else _local_do_fato(n.global_position) if m.has("tipo") else n.global_position}, true)
	_crimes_seguidos = _crimes_seguidos + 1 if _ev.crime else 0
	_ultimo_motivo = id
	n.desistiu.connect(_ao_desistir)
	n.chamar(Jogo.jogador.veiculo if Jogo.jogador.veiculo else Jogo.jogador, m.aceno, 90.0)
	_alca = Interativo.new()
	_alca.raio = 1.3
	_alca.texto = "Atender quem chamou"
	_alca.acionado.connect(func(_j: Node3D) -> void: conversar())
	n.add_child(_alca)
	_alca.position = Vector3.UP
	_comecar()
	if Jogo.jogador.veiculo != null:
		Quartel.patrulha.encostar_para(n)
	return true


## Quem não fala de um lugar certo serve sempre.
func _lugar_serve(m: Dictionary) -> bool:
	if not m.has("lugar"):
		return true
	var d: float = Jogo.jogador.global_position.distance_to(Lugares.calcada(m.lugar)) if Jogo.jogador else INF
	return Lugares.aberto(m.lugar) and d > LUGAR_DE and d < LUGAR_ATE


## Depois de dois crimes seguidos, a próxima não é crime: pelo menos uma em cada três.
func _sortear_motivo() -> String:
	var crime := _crimes_seguidos < 2 and _rng.randf() < 0.58
	var pesos := {}
	for id: String in Denuncias.ids(Relogio.hora(), crime):
		if id != _ultimo_motivo and _lugar_serve(Denuncias.MOTIVOS[id]):
			pesos[id] = Denuncias.MOTIVOS[id].peso
	return _sortear(pesos)


## Um pedestre que já está por ali; sem ninguém, alguém vem de onde o jogador não vê.
func _denunciante(genero: String) -> Node3D:
	var j: Vector3 = Jogo.jogador.global_position
	var embarcado: bool = Jogo.jogador.veiculo != null
	var frente := _frente()
	var melhor: Node3D = null
	var nota := -INF
	for n: Node3D in Populacao.quem_esta_perto(j + frente * (45.0 if embarcado else 18.0), 45.0):
		var p := n.global_position
		var d := p.distance_to(j)
		var adiante := (p - j).normalized().dot(frente)
		if genero != "" and n.ficha.genero != genero or d < 12.0 or d > 75.0 or embarcado and adiante < 0.4 or Veiculos.na_rua(p):
			continue
		var nn := adiante - absf(d - (52.0 if embarcado else 25.0)) / 40.0
		if _sem_parede(j + Vector3.UP * 1.6, p + Vector3.UP * 1.4):
			nn += 1.0
		if nn > nota:
			nota = nn
			melhor = n
	if melhor != null:
		return melhor
	var onde: Variant = _lugar(30.0, 95.0, 0.5)
	if onde == null:
		return null
	var f: Dictionary = Populacao.nova_ficha("civil")
	if genero != "" and f.genero != genero:
		f.genero = genero
		f.nome = "Rosana Lima" if genero == "f" else "Paulo Lima"
	f.merge({"procurado": false, "armado": "", "embriaguez": 0.0, "itens": ["celular", "documento"]}, true)
	return Populacao.criar(f, onde, "rua")


## O caso é a umas duas quadras: a cena nasce longe dos olhos e dá para ir a pé ou de viatura.
func _local_do_fato(de: Vector3) -> Vector3:
	var porta := Dados.vetor(Dados.lugar("batalhao").porta)
	var melhor := Mundo.calcada_perto(de)
	var nota := -INF
	for i in 24:
		var p: Vector3 = Mundo.calcada_perto(de + Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 24.0) * _rng.randf_range(150.0, 200.0))
		var d := p.distance_to(Jogo.jogador.global_position)
		# Longe do jogador e também de quem chamou: é lá que o jogador vai estar quando a cena nascer.
		var n := _rng.randf() * 10.0 - maxf(0.0, 140.0 - minf(d, p.distance_to(de))) - maxf(0.0, d - 220.0) - maxf(0.0, 60.0 - p.distance_to(porta)) * 3.0
		if Mundo.bairro_em(p) != "" and n > nota:
			nota = n
			melhor = p
	return melhor


func _ao_desistir() -> void:
	if _ev.get("tipo", "") == "denuncia" and _ev.fase == "espera":
		encerrar("ignorado")


func _cuidar_denuncia(passou: float) -> void:
	var n: Variant = _ev.npc
	if not is_instance_valid(n) or n.estado in ["caido", "morto", "fugindo", "agredindo"]:
		encerrar("cancelado")
		return
	_ev.pos = n.global_position
	if _ev.fase != "espera":
		return
	var d: float = Jogo.jogador.global_position.distance_to(n.global_position)
	_ev.visto = _ev.visto or d < VISTO_ATE and a_vista(n.global_position)
	if d > LONGE:
		encerrar("ignorado")
		return
	var carro: Node3D = Jogo.jogador.veiculo
	if carro != null and d < JANELA and carro.velocidade_kmh() < 1.5:
		_parado_ha += passou
		if _parado_ha >= 0.75 and Jogo.controle_livre() and not Interface.escolhendo():
			conversar()
	else:
		_parado_ha = 0.0


## A conversa com quem chamou. A pé pela tecla E; da viatura parada, pela janela.
func conversar() -> void:
	if _ev.get("tipo", "") != "denuncia" or _ev.fase != "espera":
		return
	_ev.fase = "conversa"
	_ev.visto = true
	var g := _geracao
	var n: Node3D = _ev.npc
	var m: Dictionary = Denuncias.MOTIVOS[_ev.motivo]
	var tem_caso: bool = m.has("tipo")
	_alca.ativo = false
	n.parar_de_chamar()
	n.olhar_para(Jogo.jogador.global_position)
	var fala: String = m.fala.format({"onde": Denuncias.onde(Mundo.endereco_em(_ev.onde))})
	var feitas := {}
	while true:
		var ops: Array = []
		for p: Dictionary in m.perguntas:
			if not feitas.has(p.id):
				ops.append({"id": p.id, "texto": p.texto, "resposta": p.resposta})
		ops.append({"id": "atender", "texto": m.atender[0], "dica": "Você assume o caso." if tem_caso else ""})
		ops.append({"id": "copom", "texto": "Passar ao COPOM", "dica": "Outra equipe cuida e você segue a patrulha." if tem_caso else ""})
		ops.append({"id": "orientar", "texto": m.orientar[0],
			"dica": "Risco: tem gente precisando de ajuda agora." if m.get("urgente", false) else "Você não vai até lá." if tem_caso else ""})
		var i: int = await Interface.escolher("Pessoa que chamou", fala, ops, 0.0, true)
		if g != _geracao:
			return
		if i < 0:
			_falar(n, "Tudo bem. Desculpa incomodar.")
			_fechar_conversa("ignorado")
			return
		var id: String = ops[i].id
		if id in ["atender", "copom", "orientar"]:
			_falar(n, m.copom if id == "copom" else m[id][1])
			_decidir_denuncia(id, m)
			return
		feitas[id] = true
		fala = ops[i].resposta


func _falar(n: Node3D, texto: String) -> void:
	if is_instance_valid(n):
		n.falar(texto, clampf(texto.length() / 16.0, 3.0, 7.0))


func _decidir_denuncia(id: String, m: Dictionary) -> void:
	var onde: Vector3 = _ev.onde
	if id in m.certas:
		Carreira.mudar_reputacao(Mundo.bairro_em(_ev.pos), 1.0)
	if id == "atender" and m.has("tipo"):
		var oc: Dictionary = Ocorrencias.presenciar(m.tipo, onde, m.variacao, "denuncia")
		if not oc.is_empty():
			oc.dados.despacho = m.fala.format({"onde": Denuncias.onde(Mundo.endereco_em(onde))})
		_fechar_conversa("cancelado" if oc.is_empty() else "ocorrencia")
		return
	Ocorrencias.adiar_radio(DEPOIS_DE_OCORRENCIA)
	if id == "copom":
		if m.has("tipo"):
			Ocorrencias.passar_ao_copom(m.tipo, onde, m.variacao)
		elif _ev.motivo == "garagem":
			Copom.transmitir("Viatura", "COPOM, carro tampando garagem em %s. Solicito apoio do trânsito." % Mundo.endereco_em(onde))
		else:
			Copom.transmitir("Viatura", "COPOM, pedido de ajuda de popular em %s. Só para registro." % Mundo.endereco_em(onde))
	_fechar_conversa("copom" if id == "copom" else "resolvido")


func _fechar_conversa(como: String) -> void:
	_ev.fase = "fim"
	encerrar(como)


# --- Flagrante --------------------------------------------------------------------------

func _abrir_flagrante(dados: Dictionary) -> bool:
	var tipo: String = dados.get("ocorrencia", "")
	if tipo == "":
		tipo = _sortear(_pesos_flagrante())
	var pos: Variant = dados.get("pos")
	if pos == null:
		pos = _lugar(38.0, 105.0, 10.0)
	if pos == null:
		return false
	var variacao: String = dados.get("variacao", "amigos" if tipo == "briga_bar" else "flagrante")
	var oc: Dictionary = Ocorrencias.preparar(tipo, pos, variacao, "flagrante")
	if oc.is_empty():
		return false
	_ensaio = Ocorrencias.montar_roteiro(oc)
	_ensaio.antes_do_flagrante()
	_ev.merge({"pos": oc.pos, "motivo": tipo, "ate": Relogio.minutos + int(PRAZO.preparo)}, true)
	if dados.get("ja", false):
		_acontecer()
	return true


func _pesos_flagrante() -> Dictionary:
	var h := Relogio.hora()
	return {"roubo_pedestre": 1.0, "furto_comercio": 1.2 if h >= 8 and h < 20 else 0.0, "briga_bar": 1.4 if h >= 17 or h < 4 else 0.4}


func _cuidar_flagrante() -> void:
	var j: Vector3 = Jogo.jogador.global_position
	if _ev.fase == "preparo":
		var d := j.distance_to(_ev.pos)
		if d < 35.0 or d < VISTO_ATE and a_vista(_ev.pos):
			_acontecer()
		elif d > LONGE * 1.6:
			encerrar("ignorado")
		return
	var perto := INF
	for id: String in _ensaio.atores:
		if _ensaio.existe(id):
			perto = minf(perto, j.distance_to(_ensaio.onde_esta(id)))
	_ev.visto = _ev.visto or perto < VISTO_ATE and a_vista(_ev.pos)
	if _ev.visto:
		_ev.mais_perto = minf(float(_ev.get("mais_perto", INF)), perto)
	if perto < ENTRA_NA_CENA and Jogo.jogador.veiculo == null:
		assumir_flagrante()
	elif perto > LONGE:
		encerrar(_como_largou())


func _como_largou() -> String:
	return "abandonado" if float(_ev.get("mais_perto", INF)) < PERTO_DEMAIS else "ignorado"


func _acontecer() -> void:
	_ev.fase = "acao"
	_ev.ate = Relogio.minutos + int(PRAZO.flagrante)
	_ensaio.comecar_flagrante()
	Populacao.alertar(_ev.pos, 60.0)
	Interface.notificar("%s à vista. %s" % [{"roubo_pedestre": "Roubo", "furto_comercio": "Furto", "briga_bar": "Briga"}.get(_ev.motivo, "Crime"),
		"Desça para agir ou avise o COPOM." if Jogo.jogador.veiculo else "Chegue perto para agir ou avise o COPOM."], "ruim")
	_comecar()
	Ocorrencias.comunicar()


## A ocorrência do flagrante que está à vista e ainda não é de ninguém ({} se não há).
func flagrante_a_vista() -> Dictionary:
	return _ensaio.oc if _ensaio != null and _ev.fase in ["acao", "fim"] else {}


## O jogador entrou na história: a cena que já está na rua vira a ocorrência dele. Devolve se virou.
func assumir_flagrante() -> bool:
	if flagrante_a_vista().is_empty():
		return false
	var rot := _ensaio
	_ensaio = null
	Ocorrencias.assumir(rot.oc, rot)
	encerrar("ocorrencia")
	return true


## A pessoa é da cena de um flagrante que ainda não virou ocorrência?
func no_flagrante(no: Node) -> bool:
	return not flagrante_a_vista().is_empty() and _ensaio.id_do_no(no) != ""


# --- Câmera -------------------------------------------------------------------------------

func _abrir_camera(dados: Dictionary) -> bool:
	var ficha: Dictionary = dados.get("ficha", {})
	if ficha.is_empty():
		ficha = Veiculos.roubado_fora_de_cena()
	if ficha.is_empty():
		return false
	var v: Node3D = Veiculos.soltar_perto(ficha, Jogo.jogador.global_position, 160.0, 320.0)
	if v == null:
		return false
	_ev.merge({"veiculo": v, "placa": ficha.placa, "pos": v.global_position, "fase": "aviso"}, true)
	_avisar_camera(v)
	return true


func _avisar_camera(v: Node3D) -> void:
	var g := _geracao
	var endereco := Mundo.endereco_em(v.global_position)
	var vai: bool = await Copom.avisar_camera(v.ficha, endereco, sentido(v))
	if g != _geracao:
		return
	if not is_instance_valid(v):
		encerrar("cancelado")
		return
	if not vai:
		_comecou = true
		_vez = ""
		encerrar("recusado")
		return
	_ev.fase = "busca"
	_ev.ate = Relogio.minutos + int(PRAZO.camera)
	_placa_camera = _ev.placa
	Ocorrencias.adiar_radio(int(PRAZO.camera))
	Interface.definir_objetivo("Procure o carro da câmera, placa %s. Visto em %s." % [str(_ev.placa).insert(3, " "), endereco], _ev.pos)
	_comecar()


static func sentido(v: Node3D) -> String:
	var f := -v.global_basis.z
	if absf(f.x) > absf(f.z):
		return "leste" if f.x > 0.0 else "oeste"
	return "sul" if f.z > 0.0 else "norte"


func _cuidar_camera() -> void:
	if not is_instance_valid(_ev.veiculo):
		if _ev.fase == "busca":
			_venceu()
		else:
			encerrar("cancelado")
	elif _ev.fase == "busca" and Operacoes.em_perseguicao():
		encerrar("achado")


func _ao_abordar(alvo: Node3D) -> void:
	if _ev.get("tipo", "") != "camera" or _ev.fase != "busca" or not is_instance_valid(_ev.veiculo):
		return
	if alvo == _ev.veiculo or _ev.veiculo.ocupantes.has(alvo):
		encerrar("achado")


## A placa é a do último aviso de câmera? (a prisão que sai dali leva a origem no BO)
func veio_da_camera(placa: String) -> bool:
	return placa != "" and placa == _placa_camera


# --- Roubado parado --------------------------------------------------------------------------

func _abrir_roubado(dados: Dictionary) -> bool:
	var ficha: Dictionary = dados.get("ficha", {})
	if ficha.is_empty():
		ficha = Veiculos.roubado_fora_de_cena()
	var onde: Variant = _lugar(30.0, 75.0, 3.0)
	if ficha.is_empty() or onde == null:
		return false
	var v: Node3D = Veiculos.estacionar_perto(ficha, onde)
	if v == null:
		return false
	_ev.merge({"veiculo": v, "placa": ficha.placa, "pos": v.global_position, "fase": "parado"}, true)
	return true


## Placa com queixa, carro parado e vazio bem ali: a descoberta é do jogador e abre a ocorrência.
func placa_confirmada(placa: String) -> void:
	var v := carro_parado(placa)
	if v == null:
		return
	var g: int = Ocorrencias.geracao()
	# Espera acabar a conversa do rádio, a abordagem ou o que o jogador já esteja resolvendo na rua.
	while not Ocorrencias.rua_calma() or _ev.get("fase", "") in ["conversa", "acao", "fim", "aviso"]:
		await get_tree().process_frame
		if g != Ocorrencias.geracao() or carro_parado(placa) != v:
			return
	if not _ev.get("tipo", "roubado_parado") == "roubado_parado":
		encerrar("cancelado")
	if _ev.is_empty():
		_ev = _novo_evento("roubado_parado")
	_ev.merge({"fase": "achado", "pos": v.global_position, "veiculo": v, "placa": placa, "visto": true}, true)
	_comecar()
	Ocorrencias.presenciar("veiculo_localizado", v.global_position, "abandonado", "patrulha", {"placa": placa, "achado": true})
	encerrar("ocorrencia")


func carro_parado(placa: String) -> Node3D:
	if Jogo.jogador == null or placa == "":
		return null
	for v: Node3D in Veiculos.perto(Jogo.jogador.global_position, 40.0):
		if str(v.ficha.get("placa", "")) == placa and v.ocupantes.is_empty() and v.velocidade_kmh() < 1.0:
			return v
	return null
