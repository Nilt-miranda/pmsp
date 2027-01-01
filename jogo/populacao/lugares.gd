extends RefCounted
## Gente dos lugares: frentista do posto, guarita do estacionamento, a pelada da quadra e a farmácia por dentro.
## Só existe com o jogador perto, nasce e some fora da vista e ocupa vaga no limite de pedestres (não soma a ele).
##
## Quem é daqui tem dono "lugar" e ficha.funcao: "frentista", "guarita", "jogador", "plateia", "balconista" ou "cliente".
## Outro sistema pega a pessoa emprestada trocando o `dono`: daí em diante ninguém daqui mexe nela. Populacao.liberar()
## devolve quem trabalha ao posto dele; os outros viram pedestres.
## Ocorrência no lugar tem prioridade: a pelada acaba e ninguém novo aparece; quem trabalha continua onde está.

const Pelada := preload("res://populacao/pelada.gd")
const DONO := "lugar"
const NASCE := 80.0
const SOME := 96.0
const NA_RUA := ["posto", "estacionamento", "quadra"]
const TRABALHO := {"frentista": "posto", "guarita": "estacionamento", "balconista": "farmacia"}
## Primeiro degrau da arquibancada: o corpo que colide fica encostado nele, e quem se vê sentado, 0,5 m atrás.
const BEIRA_DO_DEGRAU := 0.42
const RECUO_NO_DEGRAU := 0.5
## Um por turno no posto (6h, 14h, 22h); guarita e farmácia trocam às 14h. Mesma pessoa, mesma cara.
const EQUIPE := {
	"posto": [["Edna Batista", "f", 41], ["Juvenal Rocha", "m", 52], ["Wesley Campos", "m", 27]],
	"estacionamento": [["Nivaldo Dias", "m", 63], ["Keila Moura", "f", 34]],
	"farmacia": [["Dalva Teixeira", "f", 46], ["Renan Haddad", "m", 31]],
}
const ESPERA := ["bracos_cruzados", "", "olhar_em_volta", "celular", ""]

var _gente := {} ## id -> Array de nós
var _pelada: Pelada
var _centros := {}


## Pessoas daquele lugar em cena agora.
func no_lugar(id: String) -> Array:
	var r: Array = _gente.get(id, []).filter(func(n: Variant) -> bool:
		return is_instance_valid(n) and not n.is_queued_for_deletion() and n.dono == DONO)
	_gente[id] = r
	return r.duplicate()


## Quantos ocupam vaga de pedestre na rua.
func na_rua() -> int:
	var total := 0
	for id: String in NA_RUA:
		total += no_lugar(id).size()
	return total


func pelada() -> Pelada:
	return _pelada if is_instance_valid(_pelada) else null


func limpar() -> void:
	for id: String in _gente.keys():
		_tirar(id)


## Quem trabalha aqui e foi devolvido volta a ser do lugar. Devolve se ficou.
func receber(n: Node3D) -> bool:
	var funcao: String = n.ficha.get("funcao", "")
	if not TRABALHO.has(funcao) or n.estado not in ["parado", "andando", "abordado"]:
		return false
	var id: String = TRABALHO[funcao]
	if not no_lugar(id).filter(func(o: Node3D) -> bool: return o.ficha.funcao == funcao).is_empty():
		return false
	if n.estado == "abordado":
		n.soltar()
	n.dono = DONO
	n.ficha.erase("vai")
	if not n.assustou.is_connected(_ao_assustar):
		n.assustou.connect(_ao_assustar.bind(n))
	_gente[id].append(n)
	return true


## A cada 0,25 s na rua. `chegando`: o jogador acabou de aparecer aqui, então nada estava à vista antes.
func cuidar(chegando: bool) -> void:
	var j: Vector3 = Jogo.jogador.global_position
	for id: String in NA_RUA:
		var d := _centro(id).distance_to(j)
		var gente := no_lugar(id)
		if d > SOME:
			_tirar(id)
			continue
		if gente.is_empty() and (d > NASCE or not Populacao.pedestres_ligados):
			continue
		for n: Node3D in gente:
			_vigiar(n)
		var pontos := Mundo.pontos_do_lugar(id)
		match id:
			"posto":
				_posto(pontos, chegando)
			"estacionamento":
				_estacionamento(pontos, chegando)
			"quadra":
				_quadra(pontos, chegando)


## Há ocorrência ali (mesmo a caminho)?
func ocupado(id: String) -> bool:
	return Ocorrencias.caso_no_lugar(id)


func quadra_aberta() -> bool:
	return Relogio.entre(17.0, 22.0) or (Relogio.data().weekday in [0, 6] and Relogio.entre(14.0, 22.0))


func _centro(id: String) -> Vector3:
	if not _centros.has(id):
		var t: Dictionary = Dados.lugar(id).terreno
		_centros[id] = Vector3((t.x[0] + t.x[1]) / 2.0, 0.15, (t.z[0] + t.z[1]) / 2.0)
	return _centros[id]


func _a_vista(p: Vector3) -> bool:
	var cam := Jogo.jogador.get_viewport().get_camera_3d()
	return cam != null and cam.global_position.distance_to(p) < 60.0 and cam.is_position_in_frustum(p + Vector3.UP) \
		and Populacao.passagem_livre(cam.global_position, p + Vector3.UP * 0.6)


func _pode_nascer(p: Vector3, chegando: bool) -> bool:
	return Populacao.pedestres_ligados and p.distance_to(Jogo.jogador.global_position) > 3.0 and (chegando or not _a_vista(p))


func _criar(id: String, funcao: String, f: Dictionary, onde: Vector3, olha: Vector3) -> Node3D:
	var n := Populacao.criar(f.merged({"funcao": funcao}), onde, DONO)
	if n == null:
		return null
	n.look_at_from_position(onde, Vector3(olha.x, onde.y, olha.z))
	n.reset_physics_interpolation()
	n.olhar_para(olha)
	n.assustou.connect(_ao_assustar.bind(n))
	_gente[id] = no_lugar(id) + [n]
	return n


func _funcionario(id: String, turno: int, funcao: String, oficio: String, roupa: String, onde: Vector3, olha: Vector3) -> Node3D:
	# Emprestado a uma cena e ainda por ali: não aparece um segundo igual.
	if not Populacao.perto(onde, 60.0).filter(func(n: Node3D) -> bool: return n.ficha.get("funcao", "") == funcao).is_empty():
		return null
	var e: Array = EQUIPE[id][turno]
	return _criar(id, funcao, {"papel": "comerciante", "id": absi(hash("lugar_" + String(e[0]))), "nome": e[0], "genero": e[1], "idade": e[2],
		"turno": turno, "oficio": oficio, "rotulo": oficio.capitalize(), "temperamento": "calmo", "procurado": false, "antecedentes": [],
		"armado": "", "embriaguez": 0.0, "itens": ["carteira", "celular"], "cooperacao": 85.0,
		"aparencia": {"roupa": roupa, "mochila": false, "cor_cima": {"posto": 1, "estacionamento": 0, "farmacia": 0}[id]}}, onde, olha)


## Quem foi preso, fugiu ou apanhou deixa de ser do lugar e segue as regras de qualquer pedestre.
func _vigiar(n: Node3D) -> void:
	if n.estado == "abordado":
		if not Abordagem.em_andamento and (Jogo.jogador.veiculo != null or n.global_position.distance_to(Jogo.jogador.global_position) > 25.0):
			n.soltar()
	elif not _as_ordens(n):
		_soltar_de_vez(n)


func _as_ordens(n: Node3D) -> bool:
	return n.estado in ["parado", "andando"]


func _soltar_de_vez(n: Node3D) -> void:
	n.plantado = false
	n.dono = ""
	if n.ficha.get("funcao", "") == "plateia" and _as_ordens(n):
		n.animar("parado")


func _ao_assustar(origem: Vector3, n: Node3D) -> void:
	if n.dono != DONO or not _as_ordens(n):
		return
	if TRABALHO.has(n.ficha.funcao) or n.global_position.y < -250.0:
		n.animar("medo")
		n.ficha.muda = Time.get_ticks_msec() + 9000
	else:
		_soltar_de_vez(n)
		n.fugir_de(origem)


func _tirar(id: String) -> void:
	for n: Node3D in no_lugar(id):
		n.queue_free()
	_gente[id] = []
	if id == "quadra":
		_guardar_bola()


func _guardar_bola() -> void:
	if is_instance_valid(_pelada):
		_pelada.queue_free()
	_pelada = null


## Muda de pose de vez em quando, para não virar estátua.
func _esperar(n: Node3D) -> void:
	if n.estado != "parado" or Time.get_ticks_msec() < int(n.ficha.get("muda", 0)):
		return
	n.ficha.muda = Time.get_ticks_msec() + randi_range(9000, 26000)
	n.animar(ESPERA.pick_random())


## Quem está trabalhando. Troca de turno e fim do expediente só acontecem quando ninguém está vendo.
func _plantao(id: String, turno: int) -> Node3D:
	for n: Node3D in no_lugar(id):
		if n.ficha.get("turno", -1) != turno and _as_ordens(n) and not n.corpo.na_tela() and not ocupado(id):
			n.queue_free()
			continue
		return n
	return null


# --- Posto ----------------------------------------------------------------

func _posto(p: Dictionary, chegando: bool) -> void:
	var h := Relogio.hora()
	var turno := 0 if h >= 6 and h < 14 else (1 if h >= 14 and h < 22 else 2)
	var n := _plantao("posto", turno)
	if n == null:
		if not ocupado("posto") and _pode_nascer(p.bomba_1, chegando):
			_funcionario("posto", turno, "frentista", "frentista", "uniforme", p.bomba_1, p.entrada)
		return
	if not _as_ordens(n):
		return
	# Atende na bomba em que há carro parado; sem carro, fica onde está, perto de uma delas.
	var onde: Vector3 = p.bomba_1 if n.global_position.distance_to(p.bomba_1) <= n.global_position.distance_to(p.bomba_2) else p.bomba_2
	var carro: Node3D = null
	for b: Vector3 in [onde, p.bomba_2 if onde == p.bomba_1 else p.bomba_1]:
		for v: Node3D in Veiculos.perto(b, 5.0):
			if v.velocidade_kmh() < 2.0 and (carro == null or v == Jogo.jogador.veiculo):
				carro = v
				onde = b
	n.olhar_para(carro.global_position if carro else p.entrada)
	if n.global_position.distance_to(onde) > 0.7:
		if n.ficha.get("vai", Vector3.INF) != onde or n.estado == "parado":
			n.ficha.vai = onde
			n.ir_para(onde)
	elif carro == null:
		_esperar(n)
	elif n.ficha.get("muda", 0) != 0:
		n.ficha.muda = 0
		n.animar("")


# --- Estacionamento -------------------------------------------------------

func _estacionamento(p: Dictionary, chegando: bool) -> void:
	var turno := -2 if not Relogio.entre(7.0, 22.0) else (0 if Relogio.hora() < 14 else 1)
	var n := _plantao("estacionamento", turno)
	if n == null:
		if turno >= 0 and not ocupado("estacionamento") and _pode_nascer(p.guarita, chegando):
			n = _funcionario("estacionamento", turno, "guarita", "atendente", "uniforme", p.guarita, p.entrada)
			if n:
				n.plantado = true
	elif _as_ordens(n):
		if n.global_position.distance_to(p.guarita) > 0.7 and n.estado == "parado":
			n.ir_para(p.guarita) # voltou de uma cena
		n.olhar_para(p.entrada)
		_esperar(n)


# --- Quadra ---------------------------------------------------------------

func _quadra(p: Dictionary, chegando: bool) -> void:
	var gente := no_lugar("quadra")
	var aberta := quadra_aberta() and not ocupado("quadra")
	if gente.is_empty():
		_guardar_bola()
		if aberta and ["centro", "gol_a", "gol_b", "arquibancada"].all(func(k: String) -> bool: return _pode_nascer(p[k], chegando)):
			_montar_pelada(p)
		return
	if aberta and pelada() and _pelada.da_jogo():
		return
	if not gente.any(func(n: Node3D) -> bool: return n.corpo.na_tela()):
		_tirar("quadra")
		return
	# À vista: a bola sai de cena debaixo do braço e cada um vai embora andando pelo portão.
	_guardar_bola()
	var fora := Dados.vetor(Dados.lugar("quadra").frente) * 2.2
	for n: Node3D in gente:
		if _as_ordens(n) and not n.ficha.has("saindo"):
			n.ficha.saindo = true
			n.plantado = false
			n.chegou.connect(_saiu_da_quadra.bind(n), CONNECT_ONE_SHOT)
			n.ir_por(PackedVector3Array([p.portao - fora, p.portao + fora]))


func _saiu_da_quadra(n: Node3D) -> void:
	if n.dono == DONO:
		_soltar_de_vez(n)


func _montar_pelada(p: Dictionary) -> void:
	var sorte := RandomNumberGenerator.new()
	sorte.seed = hash("pelada_%d" % Relogio.dia())
	var quantos := sorte.randi_range(4, 6)
	var cores: Array = [[2, 5], [3, 0], [4, 7], [5, 13]][sorte.randi_range(0, 3)]
	_pelada = Pelada.new()
	Jogo.principal.pessoas.add_child(_pelada)
	_pelada.preparar(p)
	for k in quantos:
		var time := k % 2
		var f := {"papel": "civil", "idade": sorte.randi_range(18, 44), "genero": "f" if sorte.randf() < 0.25 else "m", "embriaguez": 0.0,
			"aparencia": {"roupa": "camiseta_bermuda", "cor_cima": cores[time], "mochila": false, "bone": false}}
		var n := _criar("quadra", "jogador", f, _pelada.posto(time, floori(k / 2.0)), p.centro)
		if n:
			_pelada.entrar(n, time)
	var longo := ((p.gol_b as Vector3) - (p.gol_a as Vector3)).normalized()
	var fundo := ((p.arquibancada as Vector3) - (p.centro as Vector3)).normalized()
	for k in sorte.randi_range(1, 2):
		var lado := longo * (k * 1.3 - 0.6)
		var n := _criar("quadra", "plateia", {"papel": "civil", "embriaguez": 0.0, "aparencia": {"mochila": false}},
			p.arquibancada + lado + fundo * BEIRA_DO_DEGRAU, p.centro + lado)
		if n:
			n.plantado = true
			n.recuo_sentado = RECUO_NO_DEGRAU
			n.corpo.position.z = RECUO_NO_DEGRAU
			n.animar("sentar")


# --- Farmácia (por dentro) ------------------------------------------------

func entrar(id: String) -> void:
	if id != "farmacia" or not Populacao.pedestres_ligados:
		return
	var m := _marcador("atendente_balcao")
	if m == null:
		push_error("Lugares: farmácia sem o ponto 'atendente_balcao'")
		return
	if ocupado(id) or not Vida.farmacia.aberta():
		return
	var t := m.global_transform.orthonormalized()
	var n := _funcionario(id, 0 if Relogio.hora() < 14 else 1, "balconista", "balconista", "jaleco", t.origin, t * Vector3.FORWARD)
	if n:
		n.plantado = true
	var livres := ["cliente_1", "cliente_2"].filter(func(c: String) -> bool: return _marcador(c) != null)
	livres.shuffle()
	for c: String in livres.slice(0, randi_range(0, 2)):
		t = _marcador(c).global_transform.orthonormalized()
		n = _criar(id, "cliente", {"papel": "civil", "embriaguez": 0.0}, t.origin, t * Vector3.FORWARD)
		if n:
			n.plantado = true


func cuidar_dentro() -> void:
	if Mundo.interior_atual != "farmacia":
		return
	var aberta: bool = Vida.farmacia.aberta()
	var gente := no_lugar("farmacia")
	# O jogador já estava dentro quando abriu: a equipe aparece assim que ele não estiver olhando.
	if aberta and gente.is_empty() and ["atendente_balcao", "cliente_1", "cliente_2"].all(func(c: String) -> bool:
			return _marcador(c) == null or _pode_nascer(_marcador(c).global_position, false)):
		entrar("farmacia")
	for n: Node3D in gente:
		_vigiar(n)
		if not aberta and n.dono == DONO and _as_ordens(n) and not n.corpo.na_tela():
			n.queue_free() # fechou: vão embora sem ninguém ver sumir
			continue
		if n.dono == DONO and _as_ordens(n):
			_esperar(n)
			if n.ficha.funcao == "balconista" and n.global_position.distance_to(Jogo.jogador.global_position) < 4.5:
				n.reparar(Jogo.jogador.global_position + Vector3.UP * 1.5, 1.0)


func _marcador(nome: String) -> Node3D:
	for cena: Node in Jogo.principal.interior.get_children():
		if not cena.is_queued_for_deletion() and cena.has_node("Pontos/" + nome):
			return cena.get_node("Pontos/" + nome)
	return null
