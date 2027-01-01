extends Node
## CONTRATO do agente `npcs`: pedestres, suspeitos, vítimas, colegas (corpo e comportamento).
##
## Nó de NPC: CharacterBody3D no grupo "npc", camada 3, com:
##   ficha: Dictionary (ver nova_ficha) ; estado: String ; saude: float ; algemado: bool
##   ir_para(pos: Vector3, correndo := false) ; seguir(alvo: Node3D) ; parar() ; olhar_para(pos)
##   mandar_parar(autor) -> String   # "obedeceu","ignorou","fugiu","reagiu"
##   render() ; fugir_de(pos ou nó) ; agredir(alvo) ; algemar() ; soltar() ; levantar()
##   levar_dano(qtd: float, tipo: String, autor: Node, parte := "tronco")
##   falar(texto: String, segundos := 3.0) ; animar(nome: String) ; ponto_mao() -> Node3D
##   chamar(alvo: Node3D, fala: String, segundos: float) ; parar_de_chamar() ; chamando() -> bool
##   ir_por(pontos, correndo := false) ; correr_ate(pos, ritmo) ; gesto(nome, segundos) ; plantado: bool
##   sinais: chegou(), caiu(), rendeu(), escapou(), desistiu(), estado_mudou(novo)
## Papel na ficha: "civil","suspeito","vitima","testemunha","policial","comerciante".

const Fichas := preload("res://populacao/fichas.gd")
const Npc := preload("res://populacao/npc.gd")
const Calcadas := preload("res://populacao/calcadas.gd")
const Estorvos := preload("res://populacao/estorvos.gd")
const Planta := preload("res://mundo/planta.gd")
const Lugares := preload("res://populacao/lugares.gd")
const BEIRA := 0.45 ## de quem chama até o meio-fio; árvore e poste ficam a 0,6, e na mesma fileira eles tapariam a pessoa
const FOLGA_ESTORVO := 1.0
const LONGE := 88.0 ## passou disso, o pedestre é recolhido
const NASCE_MIN := 28.0
const NASCE_MAX := 78.0

## Desligue para montar uma cena sem ninguém em volta (testes, operações).
var pedestres_ligados := true
## Limite de pedestres na rua; as opções gráficas podem baixar.
var maximo := 34

var lugares := Lugares.new()
var _calcadas: Calcadas
var _estorvos: Estorvos
var _t_gerar := 0.0
var _t_ronda := 0.0
var _proxima_fala := 0
var _focos: Array[Dictionary] = [] ## confusões à vista: {"pos", "resta" (s), "apontam" (quantos), "vistos" (id -> true)}
var _encher := true ## chegada à rua: povoa de uma vez


func _ready() -> void:
	Eventos.interior_entrou.connect(_ao_trocar_ambiente.unbind(1))
	Eventos.interior_saiu.connect(_ao_trocar_ambiente.unbind(1))
	Eventos.interior_entrou.connect(lugares.entrar)
	Eventos.jogo_iniciado.connect(func(_novo: bool) -> void:
		_encher = true
		estorvos()) # lê a planta agora: no meio do jogo daria um tranco
	Eventos.tiro_disparado.connect(_ao_ouvir_tiro)
	Eventos.arma_sacada.connect(_ao_ver_arma)
	Eventos.npc_ferido.connect(func(n: Node3D, _a: Node, _c: Dictionary) -> void: _ao_ver_briga(n))
	Eventos.abordagem_encerrada.connect(_ao_fim_da_abordagem)
	Eventos.ocorrencia_encerrada.connect(func(_oc: Dictionary, _r: Dictionary) -> void: acalmar())


func _process(delta: float) -> void:
	if Jogo.estado != Jogo.Estado.JOGANDO or Jogo.jogador == null:
		return
	if Mundo.em_interior():
		lugares.cuidar_dentro()
		return
	_t_gerar -= delta
	if _t_gerar <= 0.0:
		_t_gerar = 0.25
		_cuidar_dos_pedestres()
	_t_ronda -= delta
	if _t_ronda <= 0.0:
		_t_ronda = 0.5
		_ronda()


# --- Pedestres ------------------------------------------------------------

## Quanta gente deve estar na rua agora em volta do jogador.
func lotacao() -> int:
	if not pedestres_ligados:
		return 0
	var h := Relogio.hora_decimal()
	var parte := 1.0
	if h < 5.0:
		parte = 0.2
	elif h < 7.0:
		parte = 0.55
	elif h >= 23.0:
		parte = 0.3
	elif h >= 20.0:
		parte = 0.6
	match Mundo.bairro_em(Jogo.jogador.global_position):
		"centro":
			parte *= 1.0 if h > 7.0 and h < 20.0 else 0.8
		"vila_aurora", "vila_operaria":
			parte *= 0.8
		"jardim_palmeiras":
			parte *= 0.65
	return int(maximo * parte)


func calcadas() -> Calcadas:
	if _calcadas == null:
		_calcadas = Calcadas.new()
	return _calcadas


func _cuidar_dos_pedestres() -> void:
	var j: Vector3 = Jogo.jogador.global_position
	var soltos := 0
	for n in get_tree().get_nodes_in_group("npc"):
		if n.dono != "" or n.is_queued_for_deletion() or not n.can_process():
			continue
		var d: float = n.global_position.distance_to(j)
		var parado_para_sempre: bool = n.estado in ["caido", "morto", "algemado", "rendido"]
		if d > LONGE or ((parado_para_sempre or n.ficha.papel == "policial") and d > 35.0 and not n.corpo.na_tela()):
			n.queue_free()
		else:
			soltos += 1
	lugares.cuidar(_encher)
	var falta := lotacao() - soltos - lugares.na_rua()
	if _encher and falta > 0:
		for i in falta:
			_nascer(true)
	elif falta > 0:
		_nascer(false)
	elif falta < -2:
		_recolher_um(j)
	_encher = false


func _recolher_um(j: Vector3) -> void:
	for n in get_tree().get_nodes_in_group("npc"):
		if n.dono == "" and n.passeando() and n.global_position.distance_to(j) > 30.0 and not n.corpo.na_tela():
			n.queue_free()
			return


func _nascer(chegando: bool) -> void:
	var c := calcadas()
	if c.pontos.is_empty():
		return
	var j: Vector3 = Jogo.jogador.global_position
	var cam := get_viewport().get_camera_3d()
	# Entre vários pontos possíveis, fica com o melhor: na mesma rua do jogador e do lado para onde ele olha.
	var frente := -cam.global_basis.z if cam else Vector3.FORWARD
	var melhor := -1
	var vizinho := -1
	var onde := Vector3.ZERO
	var nota := -INF
	var bons := 0
	for tentativa in 160:
		var a := randi() % c.pontos.size()
		var d := c.pontos[a].distance_to(j)
		if d > NASCE_MAX or d < (6.0 if chegando else NASCE_MIN):
			continue
		var b := c.proximo(a, -1)
		if b == a or c.e_travessia(a, b):
			continue
		var pos := c.pontos[a].lerp(c.pontos[b], randf())
		if not chegando and d < 60.0 and cam and cam.is_position_in_frustum(pos + Vector3.UP) and _livre(cam.global_position, pos + Vector3.UP * 0.6):
			continue
		var desvio := pos - j
		var mesma_rua := minf(absf(desvio.x), absf(desvio.z)) < 12.0
		var n := randf() * 1.2 + (1.4 if mesma_rua else 0.0) + 0.5 * frente.dot(desvio.normalized()) - d * 0.008
		if n > nota and perto(pos, 2.5).is_empty():
			nota = n
			melhor = a
			vizinho = b
			onde = pos
		bons += 1
		if bons >= 6:
			break
	if melhor < 0:
		return
	var novo: Node3D = criar(nova_ficha("civil").merged({"bairro": Mundo.bairro_em(onde)}, true), onde)
	if novo:
		novo.passear(melhor, vizinho)


## A cada meio segundo: quem está vendo viatura com sirene, briga ou polícia chegando.
func _ronda() -> void:
	var j := Jogo.jogador
	var policia: Array[Vector3] = []
	if j.fardado and j.veiculo == null:
		policia.append(j.global_position)
	var sirenes: Array[Vector3] = []
	for v in Veiculos.perto(j.global_position, 70.0):
		if v.has_method("eh_viatura") and v.eh_viatura():
			policia.append(v.global_position)
			if v.get("sirene"):
				sirenes.append(v.global_position)
	_espalhar_focos(0.5)
	for n in get_tree().get_nodes_in_group("npc"):
		if n.estado == "agredindo" and n.alvo != j:
			if not _focos.any(func(f: Dictionary) -> bool: return n.global_position.distance_to(f.pos) < 20.0):
				_ao_ver_briga(n)
		elif n.dono == "" and n.passeando():
			for s in sirenes:
				if n.global_position.distance_to(s) < 32.0:
					n.reparar(s, 1.5)
			for p in policia:
				if n.global_position.distance_to(p) < 20.0:
					n.ver_policia(p)


## Quem cruza com a farda na calçada às vezes fala, conforme o respeito do bairro. No máximo um por minuto.
func cumprimentar(n: Node3D) -> void:
	if Time.get_ticks_msec() < _proxima_fala or n.ficha.temperamento == "assustado" or not Jogo.controle_livre():
		return
	var respeito: float = Carreira.reputacao.get(Mundo.bairro_em(n.global_position), 0.0)
	var h := Relogio.hora()
	var saudacao := "Bom dia" if h >= 5 and h < 12 else ("Boa tarde" if h >= 12 and h < 18 else "Boa noite")
	if respeito >= 10.0:
		n.falar([saudacao + ", soldado.", saudacao + "! Bom serviço aí.", "Que bom ver vocês por aqui."].pick_random())
	elif respeito <= -20.0:
		n.falar(["Lá vem...", "Agora aparece, né?", "Só passa aqui pra isso."].pick_random())
	elif randf() < 0.3:
		n.falar(saudacao + ".")
	_proxima_fala = Time.get_ticks_msec() + 60000


# --- Rua viva -------------------------------------------------------------

## Pedestres comuns e livres num raio, do mais perto ao mais longe: podem virar denunciante ou testemunha.
## Ficam de fora quem tem dono, quem deve à polícia (não ia chamá-la), bêbado e quem já está ocupado com outra coisa.
func quem_esta_perto(pos: Vector3, raio: float) -> Array:
	var r := perto(pos, raio, "civil").filter(func(n: Node3D) -> bool:
		var f: Dictionary = n.ficha
		return n.dono == "" and n.passeando() and not n.is_queued_for_deletion() and n._foco == Vector3.INF \
			and not f.procurado and f.armado == "" and f.embriaguez < 0.4 \
			and not f.itens.any(func(i: String) -> bool: return i in Fichas.ILICITOS))
	r.sort_custom(func(a: Node3D, b: Node3D) -> bool:
		return a.global_position.distance_squared_to(pos) < b.global_position.distance_squared_to(pos))
	return r


## Trajeto até onde ficar para chamar `alvo`: a beira da calçada (junto do meio-fio), com 1 m livre de
## lixeira, poste, árvore, ponto de ônibus e carro parado, num ponto que ele enxergue. Longe de rua, o próprio lugar.
func beira_para_chamar(pos: Vector3, alvo: Node3D) -> PackedVector3Array:
	var no_asfalto := Mundo.altura_piso(pos) < 0.08
	var base := Mundo.calcada_perto(pos) if no_asfalto else pos
	var quadra := Rect2()
	for q in Planta.quarteiroes():
		if (q.rua as Rect2).has_point(Vector2(base.x, base.z)):
			quadra = q.rua
	if not quadra.has_area():
		return PackedVector3Array([base])
	var perto_dali := estorvos().perto(base, 60.0)
	for v: Node3D in Veiculos.perto(base, 60.0):
		if v != alvo and v.velocidade_kmh() < 4.0:
			perto_dali.append(Estorvos.do_veiculo(v))
	var ali := perto_dali.filter(func(e: Dictionary) -> bool: return Vector2(base.x, base.z).distance_squared_to(e.c) < 324.0)
	var olho := alvo.global_position
	# Os candidatos ficam a menos de 12 m de `base`: só quem está neste corredor pode tapar a vista de algum deles.
	var base2 := Vector2(base.x, base.z)
	var olho2 := Vector2(olho.x, olho.z)
	var na_vista := perto_dali.filter(func(e: Dictionary) -> bool:
		return Geometry2D.get_closest_point_to_segment(e.c, base2, olho2).distance_squared_to(e.c) < 256.0)
	var na_chegada := perto_dali.filter(func(e: Dictionary) -> bool: return base2.distance_squared_to(e.c) < 900.0)
	var melhor := PackedVector3Array([base])
	var nota := INF
	for d: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]:
		var canto := quadra.end if d.x + d.z > 0.0 else quadra.position
		var ate_a_guia := absf(canto.x - base.x if d.x != 0.0 else canto.y - base.z)
		if ate_a_guia > 4.0:
			continue
		var ao_longo := d.cross(Vector3.UP)
		var vem := signf((olho - base).dot(ao_longo))
		for i in 41: # do mais perto para o mais longe; assim que há um bom, o resto nem é medido
			var k := (i + 1) / 2 * (1 if i % 2 else -1)
			var p := base + d * (ate_a_guia - BEIRA) + ao_longo * (k * 0.5)
			var n := base.distance_to(p)
			if n >= nota:
				break
			n += 40.0 * maxf(0.0, FOLGA_ESTORVO - Estorvos.folga(ali, p))
			if n >= nota:
				continue
			if not quadra.has_point(Vector2(p.x, p.z)):
				continue
			var por := p - d # pelo meio da calçada, que é livre, e só então até a beira
			if Estorvos.na_linha(na_vista, olho, p):
				n += 8.0
				if n >= nota:
					continue
			if Estorvos.na_linha(na_chegada, p + d * 3.5 + ao_longo * vem * 14.0, p):
				n += 5.0 # nem quando ele chegar mais perto
			if n >= nota or Mundo.altura_piso(p) < 0.08 or not _livre(base, por) or not _livre(por, p):
				continue
			if Estorvos.na_linha(ali, base, por, 0.1):
				n += 8.0
			if n < nota:
				nota = n
				melhor = PackedVector3Array([por, p])
	return melhor


func estorvos() -> Estorvos:
	if _estorvos == null:
		_estorvos = Estorvos.new()
	return _estorvos


## Crime ou confusão à vista em `pos`: quem está perto se afasta, quem está longe para e olha, e até dois apontam.
## Vale também para quem chegar depois. Termina em `segundos`, com acalmar() ou no fim da ocorrência.
func alertar(pos: Vector3, segundos: float = 60.0) -> void:
	acalmar(pos)
	_focos.append({"pos": pos, "resta": segundos, "apontam": 0, "vistos": {}})
	_espalhar_focos(0.0)


## Sem argumento, acaba com todas.
func acalmar(pos: Vector3 = Vector3.INF) -> void:
	for f: Dictionary in _focos.duplicate():
		if pos == Vector3.INF or pos.distance_to(f.pos) < 25.0:
			_focos.erase(f)
			for id: int in f.vistos:
				var n: Object = instance_from_id(id)
				if n != null:
					n.call("esquecer")


func _espalhar_focos(passou: float) -> void:
	for f: Dictionary in _focos.duplicate():
		f.resta -= passou
		if f.resta <= 0.0:
			acalmar(f.pos)
			continue
		for n: Node3D in perto(f.pos, 28.0, "civil"):
			var id := n.get_instance_id()
			if n.dono != "" or not n.passeando() or f.vistos.has(id):
				continue
			f.vistos[id] = true
			var aponta: bool = f.apontam < 2 and n.global_position.distance_to(f.pos) > 9.0
			f.apontam += 1 if aponta else 0
			n.notar(f.pos, minf(f.resta, randf_range(14.0, 35.0)), aponta)


# --- Sustos ---------------------------------------------------------------

func _ao_ouvir_tiro(_autor: Node, origem: Vector3) -> void:
	for n in perto(origem, 60.0):
		if n.dono != "":
			n.assustou.emit(origem)
		elif n.ficha.papel != "policial" and n.estado in ["parado", "andando"]:
			if randf() < (0.35 if n.ficha.temperamento in ["assustado", "nervoso"] or n.ficha.idade > 60 else 0.12):
				n.encolher(randf_range(6.0, 11.0))
			else:
				n.fugir_de(origem)


func _ao_ver_arma(arma: String) -> void:
	var j := Jogo.jogador
	if arma == "" or j == null:
		return
	for n in perto(j.global_position, 12.0):
		if n.dono == "" and n.passeando():
			if j.fardado and n.ficha.temperamento != "assustado":
				n.apressar(8.0)
				n.reparar(j.global_position, 3.0)
			else:
				n.fugir_de(j.global_position)


func _ao_ver_briga(quem: Node3D) -> void:
	for n in perto(quem.global_position, 15.0):
		if n == quem or n.dono != "" or not n.passeando():
			continue
		if n.ficha.temperamento in ["assustado", "nervoso"] or n.global_position.distance_to(quem.global_position) < 3.0:
			n.fugir_de(quem.global_position)
		else:
			n.assistir(quem.global_position, randf_range(5.0, 11.0))


func _ao_fim_da_abordagem(alvo: Node3D, resultado: Dictionary) -> void:
	if is_instance_valid(alvo) and alvo.is_in_group("npc") and resultado.get("decisao", "") == "liberado" and alvo.estado in ["abordado", "rendido"]:
		alvo.soltar()


# --- Contrato -------------------------------------------------------------


## Pessoas daquele lugar em cena agora, com a função em ficha.funcao: "posto" (frentista), "estacionamento" (guarita),
## "quadra" (jogador e plateia) e "farmacia" (balconista e cliente, só com o jogador dentro). Para usar alguém numa cena,
## troque o `dono`; ao terminar, liberar(). Ver lugares.gd.
func no_lugar(id: String) -> Array:
	return lugares.no_lugar(id)


## Quem está seguindo o jogador atravessa a porta com ele; quem ficou num interior abandonado some.
func _ao_trocar_ambiente() -> void:
	var j := Jogo.jogador
	var dentro := Mundo.em_interior()
	_encher = not dentro
	_focos.clear()
	var lado := 0
	for n in get_tree().get_nodes_in_group("npc"):
		var vem: bool = n.estado == "seguindo" and n.alvo == j
		var era_dentro: bool = n.get_parent().name == "PessoasInterior"
		if vem:
			lado += 1
			var t: Vector3 = j.global_position + j.global_basis * Vector3(0.7 * (lado % 2 * 2 - 1), 0.05, 0.9 * ceilf(lado / 2.0))
			var novo := _recipiente(t)
			if n.get_parent() != novo:
				n.reparent(novo)
			n.global_position = t
			n.velocity = Vector3.ZERO
			n.reset_physics_interpolation()
		elif era_dentro and not dentro:
			n.queue_free()


## Pessoa sorteada. Troque o que quiser antes de criar(); a aparência é resolvida no criar() pela idade e gênero finais.
## Extras: "reacao_forcada" ("" ou resultado fixo de mandar_parar), "sinais" (lista), "aparencia" (só o que quiser fixar).
func nova_ficha(papel: String = "civil") -> Dictionary:
	var j := Jogo.jogador
	return Fichas.gerar(papel, Mundo.bairro_em(j.global_position) if j else "")


## Cria um NPC em pessoas/. Se dono != "", não é reciclado pelo gerador de pedestres até liberar(npc).
func criar(ficha: Dictionary, onde: Vector3, dono: String = "") -> Node3D:
	if Jogo.principal == null or Jogo.principal.pessoas == null:
		return null
	var f := nova_ficha(ficha.get("papel", "civil"))
	f.merge(ficha, true)
	if f.papel == "policial" and ficha.has("nome") and not ficha.has("nome_guerra"):
		f.nome_guerra = String(f.nome).get_slice(" ", String(f.nome).get_slice_count(" ") - 1).to_upper()
	var a: Dictionary = Fichas.aparencia(f.genero, int(f.idade), f.id)
	if f.papel == "comerciante":
		a.roupa = "avental"
	a.merge(f.aparencia, true)
	f.aparencia = a
	var n := Npc.new()
	n.dono = dono
	n.preparar(f)
	_recipiente(onde).add_child(n)
	n.global_position = onde
	n.rotation.y = randf() * TAU
	n.reset_physics_interpolation()
	return n


## Quem está num interior (y = -500) não pode ficar em pessoas/, que congela quando o jogador entra.
func _recipiente(onde: Vector3) -> Node3D:
	var p := Jogo.principal
	if onde.y > -250.0:
		return p.pessoas
	var n: Node3D = p.get_node_or_null("PessoasInterior")
	if n == null:
		n = Node3D.new()
		n.name = "PessoasInterior"
		p.add_child(n)
	return n


## Devolve o NPC à cidade: some quando ninguém estiver olhando.
func liberar(npc: Node3D) -> void:
	if not is_instance_valid(npc):
		return
	if lugares.receber(npc):
		return
	npc.dono = ""
	if npc.estado in ["abordado", "seguindo"] and not npc.algemado:
		npc.soltar()


func perto(pos: Vector3, raio: float, papel: String = "") -> Array:
	return get_tree().get_nodes_in_group("npc").filter(func(n):
		return n.global_position.distance_to(pos) <= raio and (papel == "" or n.ficha.papel == papel))


## Pontos do trajeto a pé (sem o ponto de partida). Curto e livre vai direto; longo vai pelas calçadas.
func caminho(de: Vector3, para: Vector3) -> PackedVector3Array:
	if de.y < -250.0:
		return PackedVector3Array([para])
	var d := de.distance_to(para)
	if d < 45.0 and _livre(de, para):
		return PackedVector3Array([para])
	var r := Mundo.rota_a_pe(de, para)
	# Corta o começo quando o segundo ponto já está mais à mão que o primeiro.
	while r.size() > 2 and de.distance_to(r[1]) < r[0].distance_to(r[1]):
		r.remove_at(0)
	return r


func passagem_livre(de: Vector3, para: Vector3) -> bool:
	return _livre(de, para)


const FOLGA_CARRO := 0.55

## Refaz o começo do trajeto por fora dos veículos parados que estiverem no meio. Quem anda na rua não atravessa lataria.
func contornar_veiculos(de: Vector3, rota: PackedVector3Array) -> PackedVector3Array:
	if rota.is_empty() or de.y < -250.0:
		return rota
	var r := rota.duplicate()
	var ini := de
	var i := 0
	# Encostado na lataria, nenhum canto serve de saída: primeiro descola do carro.
	for v: Node3D in Veiculos.perto(de, 6.0):
		var fora := _descolar(v, de)
		if fora != de and v.velocidade_kmh() <= 4.0 and _cruza_veiculo(v, de, r[0]) >= 0.0:
			r.insert(0, fora)
			ini = fora
			i = 1
			break
	# Só os primeiros trechos importam: o resto é recalculado quando chegar perto.
	while i < mini(r.size(), 5):
		var melhor := {}
		for v: Node3D in Veiculos.perto(ini, 14.0):
			if v.velocidade_kmh() > 4.0:
				continue
			var corte := _cruza_veiculo(v, ini, r[i])
			if corte >= 0.0 and (melhor.is_empty() or corte < float(melhor.em)):
				melhor = {"em": corte, "v": v}
		if melhor.is_empty():
			ini = r[i]
			i += 1
			continue
		var desvio := _por_fora(melhor.v, ini, r[i])
		if desvio.is_empty() or r.size() > 24:
			break
		for k in desvio.size():
			r.insert(i + k, desvio[k])
		ini = desvio[desvio.size() - 1]
		i += desvio.size()
	return r


## Fração do segmento onde ele entra no contorno do veículo, ou -1 se não passa por dentro.
func _cruza_veiculo(v: Node3D, de: Vector3, para: Vector3) -> float:
	var a := v.to_local(de)
	var b := v.to_local(para)
	if absf(a.y) > 2.5:
		return -1.0
	var meia := Vector2(float(v.largura) / 2.0 + FOLGA_CARRO - 0.12, float(v.comprimento) / 2.0 + FOLGA_CARRO - 0.12)
	var p := Vector2(a.x, a.z)
	var d := Vector2(b.x, b.z) - p
	# O destino dentro do contorno é a porta ou o próprio carro: deixa chegar.
	if absf(b.x) < meia.x and absf(b.z) < meia.y and d.length() < 1.2:
		return -1.0
	var t0 := 0.0
	var t1 := 1.0
	for eixo in 2:
		if absf(d[eixo]) < 0.0001:
			if absf(p[eixo]) > meia[eixo]:
				return -1.0
			continue
		var e := (-meia[eixo] - p[eixo]) / d[eixo]
		var s := (meia[eixo] - p[eixo]) / d[eixo]
		t0 = maxf(t0, minf(e, s))
		t1 = minf(t1, maxf(e, s))
	return t0 if t1 - t0 > 0.02 else -1.0


## Ponto logo fora do contorno do veículo, pelo lado mais perto que não tenha parede; `de` se já está fora.
func _descolar(v: Node3D, de: Vector3) -> Vector3:
	var l := v.to_local(de)
	var x := float(v.largura) / 2.0 + FOLGA_CARRO
	var z := float(v.comprimento) / 2.0 + FOLGA_CARRO
	if absf(l.y) > 2.5 or absf(l.x) >= x - 0.12 or absf(l.z) >= z - 0.12:
		return de
	var saidas := [Vector3(x, 0, l.z), Vector3(-x, 0, l.z), Vector3(l.x, 0, z), Vector3(l.x, 0, -z)]
	saidas.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_squared_to(l) < b.distance_squared_to(l))
	for s: Vector3 in saidas:
		var g := v.to_global(s)
		g.y = de.y
		if _livre(de, g):
			return g
	return de


## Tem carro parado atravessado neste pedaço de caminho?
func veiculo_no_meio(de: Vector3, para: Vector3, exceto: Node3D = null) -> bool:
	for v: Node3D in Veiculos.perto(de, 7.0):
		if v != exceto and v.velocidade_kmh() < 4.0 and _cruza_veiculo(v, de, para) >= 0.0:
			return true
	return false


## Metros que o veículo pede livres à frente (x) e atrás (y); zero = não quer andar.
func _caminho_pedido(v: Node3D, policial: bool) -> Vector2:
	if v.motorista != null and v.motorista == Jogo.jogador:
		# Jogador no volante: frente e traseira ficam livres mesmo com o carro parado, porque ele pode dar ré.
		return Vector2(clampf(v.velocidade_longa * 1.8, 5.0, 24.0), clampf(-v.velocidade_longa * 1.8, 5.0, 14.0))
	if v.ia == null or v.ia.modo == "" or (policial and Operacoes.atual == "blitz"):
		return Vector2.ZERO # na blitz o policial fica na pista de propósito: quem para é o carro
	var frente := 0.0
	if v.ia.parado_ha > 0.6:
		frente = 6.0 # parou por causa de alguém e quer seguir
	elif v.velocidade_longa > 2.5:
		frente = v.velocidade_longa * 0.45 # não vai dar para frear
	return Vector2(frente, 3.5 if v.re else 0.0)


## Sobra de cada lado que deixa o carro seguir. O motorista automático freia por gente a 0,75 m da lataria (condutor._obstaculo):
## menos que isso e os dois ficam cedendo a vez para sempre.
func _folga_lateral(v: Node3D) -> float:
	return 0.45 if v.motorista == Jogo.jogador else 0.9


## Veículo que quer passar por onde está `pos`, ou null.
func carro_pedindo(pos: Vector3, policial := false) -> Node3D:
	if pos.y < -250.0:
		return null
	for v: Node3D in Veiculos.perto(pos, 27.0):
		var pede := _caminho_pedido(v, policial)
		if pede == Vector2.ZERO:
			continue
		var l := v.to_local(pos)
		var ponta := float(v.comprimento) / 2.0
		if absf(l.y) > 2.5 or absf(l.x) > float(v.largura) / 2.0 + _folga_lateral(v) or -l.z > ponta + pede.x or l.z > ponta + pede.y:
			continue
		if absf(l.z) < ponta and absf(l.x) > float(v.largura) / 2.0:
			continue # encostado na lateral não atrapalha
		return v
	return null


## Ponto ao lado do carro, fora do caminho dele; `pos` se os dois lados estão fechados.
func ao_lado_do_carro(v: Node3D, pos: Vector3) -> Vector3:
	var l := v.to_local(pos)
	var perto_ := 1.0 if l.x >= 0.0 else -1.0
	for lado: float in [perto_, -perto_]:
		var g := v.to_global(Vector3(lado * (float(v.largura) / 2.0 + _folga_lateral(v) + 0.45), 0, l.z))
		g.y = pos.y
		if _livre(pos, g) and not veiculo_no_meio(pos, g, v):
			return g
	return pos


## O ponto pedido ou, se ele cai no caminho de um carro que quer andar, o lugar ao lado.
func fora_do_caminho(pos: Vector3, policial := false) -> Vector3:
	var v := carro_pedindo(pos, policial)
	return pos if v == null else ao_lado_do_carro(v, pos)


## O carro a quem se deu passagem ainda não passou? (depois que ele sai do lugar já não "pede", mas ainda vem)
func ainda_vai_passar(v: Node3D, pos: Vector3) -> bool:
	var dele: bool = v.motorista != null and v.motorista == Jogo.jogador
	if not dele and (v.ia == null or v.ia.modo == ""):
		return false
	var l := v.to_local(pos)
	var ponta := float(v.comprimento) / 2.0
	return absf(l.x) < float(v.largura) / 2.0 + 3.0 and -l.z < ponta + 8.0 and l.z < ponta + (5.0 if dele else 0.5)


## Cantos do veículo por onde passar, escolhendo o lado mais curto.
func _por_fora(v: Node3D, de: Vector3, para: Vector3) -> PackedVector3Array:
	var x := float(v.largura) / 2.0 + FOLGA_CARRO + 0.05
	var z := float(v.comprimento) / 2.0 + FOLGA_CARRO + 0.05
	var cantos := PackedVector3Array()
	for c: Vector2 in [Vector2(-x, -z), Vector2(x, -z), Vector2(x, z), Vector2(-x, z)]:
		var g: Vector3 = v.to_global(Vector3(c.x, 0, c.y))
		cantos.append(Vector3(g.x, de.y, g.z))
	var melhor := PackedVector3Array()
	var custo := INF
	for inicio in 4:
		if _cruza_veiculo(v, de, cantos[inicio]) >= 0.0 and de.distance_to(cantos[inicio]) > 0.3:
			continue
		for sentido: int in [1, 3]:
			var caminho := PackedVector3Array()
			var total := 0.0
			var antes := de
			for k in 3:
				var c := cantos[(inicio + k * sentido) % 4]
				if not _livre(antes, c):
					break
				total += antes.distance_to(c)
				caminho.append(c)
				antes = c
				if _cruza_veiculo(v, c, para) < 0.0:
					if total + c.distance_to(para) < custo:
						custo = total + c.distance_to(para)
						melhor = caminho.duplicate()
					break
	return melhor


func _livre(de: Vector3, para: Vector3) -> bool:
	var espaco := get_viewport().find_world_3d().direct_space_state
	var alto := Vector3.UP * 0.7
	return espaco.intersect_ray(PhysicsRayQueryParameters3D.create(de + alto, para + alto, 1)).is_empty()


## Trajeto para longe da ameaça.
func rota_fuga(de: Vector3, ameaca: Vector3) -> PackedVector3Array:
	if de.y > -250.0 and not calcadas().pontos.is_empty():
		var r := calcadas().fuga(de, ameaca)
		# Primeiro o instinto: correr para o lado oposto, se houver espaço; depois, a calçada.
		var oposto := de + (de - ameaca).slide(Vector3.UP).normalized() * 7.0
		if (r[0] - de).normalized().dot((de - ameaca).normalized()) < 0.5 and _livre(de, oposto):
			r.insert(0, oposto)
		return r
	var d := (de - ameaca).slide(Vector3.UP).normalized()
	return PackedVector3Array([de + (d if d != Vector3.ZERO else Vector3.FORWARD) * 6.0])


func novo_jogo() -> void:
	_encher = true
	_focos.clear()
	lugares.limpar()


## Pessoas não vão para o save: pedestres renascem e quem tem dono é recriado pelo dono.
func exportar() -> Dictionary:
	return {}


func importar(_d: Dictionary) -> void:
	pass
