extends RefCounted
## Decide o que fica em cada lote. O sorteio é sempre igual.

const Planta := preload("res://mundo/planta.gd")
const Kit := preload("res://mundo/kit.gd")
const Comunidade := preload("res://mundo/comunidade.gd")
const Construtor := preload("res://mundo/construtor.gd")
const Lugares := preload("res://mundo/lugares.gd")

const REBOCO: Array[String] = ["#B98F4E", "#7FA39A", "#C08672", "#D3C7AC", "#C9BFA8", "#A9A79C", "#D8D2C2", "#9FB0B4", "#B5A27C", "#CDB89A"]
## Peças por bairro com peso no sorteio.
const PERFIL := {
	"vila_aurora": {"sobrado_a": 3, "sobrado_b": 3, "sobrado_loja_a": 3, "sobrado_loja_b": 3, "terrea_a": 1, "predinho": 1},
	"centro": {"predio_a": 3, "predio_b": 3, "predio_c": 2, "sobrado_loja_a": 2, "banco": 1, "predinho": 2},
	"jardim_palmeiras": {"terrea_a": 4, "terrea_b": 4, "terrea_c": 3, "sobrado_a": 1},
	"vila_operaria": {"galpao_a": 3, "galpao_b": 3, "terrea_c": 1, "sobrado_loja_b": 2, "sobrado_b": 1}}

var kit := Kit.new()
var letreiros: Array[Dictionary] = [] ## {t: Transform3D no meio da placa, l: largura, ramo: "loja" ou "oficina", origem}
var rebaixos := {} ## id do quarteirão -> rebaixos de garagem e dos lugares abertos
## O que saiu para dar lugar a Lugares.NOVOS. O mobiliário ainda conta com eles no sorteio, para o resto da rua não mudar.
var rebaixos_de_antes := {}
var _rng := RandomNumberGenerator.new()
var _rng_novo := RandomNumberGenerator.new() ## Só para preencher as sobras ao lado dos lugares novos.
## Origem de letreiro e de rebaixo: FICOU como sempre foi, SAIU com o prédio demolido, NOVO ao lado de um lugar novo.
enum Origem { FICOU, SAIU, NOVO }


func planejar() -> void:
	_rng.seed = 570057
	_rng_novo.seed = 40404
	for q in Planta.quarteiroes():
		rebaixos[q.id] = [] as Array[Dictionary]
		rebaixos_de_antes[q.id] = [] as Array[Dictionary]
		for b: Dictionary in Lugares.rebaixos(q.id):
			rebaixos[q.id].append(b.merged({"origem": Origem.NOVO}))
		if q.comunidade:
			continue
		var r: Rect2 = q.lote
		var fundo := 24.0
		_frente(q, "N", r.position.x, r.end.x, r.position.y, Vector3(0, 0, -1))
		if q.id != "12":
			_frente(q, "S", r.position.x, r.end.x, r.end.y, Vector3(0, 0, 1))
			_frente(q, "O", r.position.y + fundo, r.end.y - fundo, r.position.x, Vector3(-1, 0, 0))
			_frente(q, "L", r.position.y + fundo, r.end.y - fundo, r.end.x, Vector3(1, 0, 0))
	for id: String in Dados.mapa().lugares:
		if kit.medidas.has("lugar_" + id):
			var l := Dados.lugar(id)
			var porta := Dados.vetor(l.porta)
			var t := Planta.terreno(id)
			var frente := Dados.vetor(l.frente)
			kit.por("lugar_" + id, Vector3(t.get_center().x, Planta.ALTURA, porta.z), frente, Color(String(kit.medidas["lugar_" + id].cor)), 0.3)
			if kit.medidas.has("lugar_%s_tela" % id):
				kit.por("lugar_%s_tela" % id, Vector3(t.get_center().x, Planta.ALTURA, porta.z), frente)
	kit.por("lugar_patio", Vector3(92, 0, -11), Vector3.BACK, Color(String(kit.medidas["lugar_patio"].cor)), 0.3)


## Preenche uma frente de rua entre a e b (coordenada ao longo), pulando os terrenos dos lugares.
func _frente(q: Dictionary, lado: String, a: float, b: float, fixo: float, normal: Vector3) -> void:
	var antigos: Array[Rect2] = [Planta.patio()]
	var recentes: Array[Rect2] = []
	for id: String in Dados.mapa().lugares:
		(recentes if id in Lugares.NOVOS else antigos).append(Planta.terreno(id))
	var demolir := _na_testada(recentes, fixo, normal)
	for t in _fora_de([Vector2(a, b)], _na_testada(antigos, fixo, normal)):
		var sobras := _preencher(q, lado, t.x, t.y, fixo, normal, demolir)
		if sobras.is_empty():
			continue
		var principal := _rng
		_rng = _rng_novo
		for s in _fora_de(sobras, demolir):
			_preencher(q, lado, s.x, s.y, fixo, normal, [], Origem.NOVO)
		_rng = principal


## Trechos da testada ocupados por estes terrenos.
func _na_testada(terrenos: Array[Rect2], fixo: float, normal: Vector3) -> Array[Vector2]:
	var saida: Array[Vector2] = []
	var prof := Vector2(fixo, fixo - (normal.x + normal.z) * 24.0)
	for o in terrenos:
		var dentro := Vector2(o.position.y, o.end.y) if normal.x == 0.0 else Vector2(o.position.x, o.end.x)
		if maxf(dentro.x, minf(prof.x, prof.y)) < minf(dentro.y, maxf(prof.x, prof.y)) - 0.01:
			saida.append(Vector2(o.position.x, o.end.x) if normal.x == 0.0 else Vector2(o.position.y, o.end.y))
	return saida


## O que sobra dos trechos tirando os ocupados.
func _fora_de(trechos: Array[Vector2], ocupados: Array[Vector2]) -> Array[Vector2]:
	for ao_longo in ocupados:
		var novos: Array[Vector2] = []
		for t in trechos:
			if ao_longo.y <= t.x or ao_longo.x >= t.y:
				novos.append(t)
				continue
			if ao_longo.x - t.x > 0.5:
				novos.append(Vector2(t.x, ao_longo.x))
			if t.y - ao_longo.y > 0.5:
				novos.append(Vector2(ao_longo.y, t.y))
		trechos = novos
	return trechos


## Sorteia e põe os prédios entre a e b. Os que caem num trecho de `demolir` gastam o sorteio mas não são construídos;
## devolve os vãos que eles deixaram, já emendados.
func _preencher(q: Dictionary, lado: String, a: float, b: float, fixo: float, normal: Vector3, demolir: Array[Vector2] = [],
		origem := Origem.FICOU) -> Array[Vector2]:
	var vaos: Array[Vector2] = []
	var perfil: Dictionary = PERFIL[q.bairro]
	var pecas: Array[String] = []
	var soma := 0.0
	var ultima := ""
	while true:
		var cabem := {}
		var total := 0.0
		for p: String in perfil:
			if kit.largura(p) <= b - a - soma and (p != ultima or perfil.size() < 3):
				cabem[p] = perfil[p]
				total += perfil[p]
		if cabem.is_empty():
			break
		var s := _rng.randf() * total
		for p: String in cabem:
			s -= cabem[p]
			if s <= 0.0 or p == cabem.keys().back():
				ultima = p
				break
		pecas.append(ultima)
		soma += kit.largura(ultima)
	if pecas.is_empty():
		var meio := (a + b) / 2.0
		var cor := _reboco()
		if _cruza(a, b, demolir):
			vaos.append(Vector2(a, b))
		else:
			kit.por("muro", _na_frente(meio, fixo, normal), normal, cor, -1.0, Vector3((b - a) / kit.largura("muro"), 1, 1))
		return vaos
	var esc := (b - a) / soma
	var c := a
	for p in pecas:
		var l := kit.largura(p) * esc
		var meio := c + l / 2.0
		c += l
		var pos := _na_frente(meio, fixo, normal)
		var cor := _reboco()
		var semente := _rng.randf()
		var desta := origem
		if _cruza(c - l, c, demolir):
			desta = Origem.SAIU
			if not vaos.is_empty() and is_equal_approx(vaos[-1].y, c - l):
				vaos[-1].y = c
			else:
				vaos.append(Vector2(c - l, c))
		else:
			kit.por(p, pos, normal, cor, semente, Vector3(esc, 1, 1))
		if kit.medidas[p].has("letreiro"):
			var ancora: Array = kit.medidas[p].letreiro
			var giro := Basis(Vector3.UP, atan2(normal.x, normal.z))
			letreiros.append({"t": Transform3D(giro, pos + giro * Vector3(ancora[0] * esc, ancora[1] + 0.3, ancora[2])), "l": ancora[3], "ramo": "oficina" if p.begins_with("galpao") else "loja", "origem": desta})
		if lado != "" and kit.medidas[p].has("garagem"):
			var g: Array = kit.medidas[p].garagem
			# +X da peça corre para a direita de quem olha da casa para a rua, virado conforme o lado.
			var sentido := normal.z if normal.x == 0.0 else -normal.x
			(rebaixos_de_antes if desta == Origem.SAIU else rebaixos)[q.id].append(
				{"lado": lado, "t": meio + sentido * g[0] * esc, "largura": g[1] * esc, "fundo": false, "origem": desta})
	return vaos


func _cruza(a: float, b: float, trechos: Array[Vector2]) -> bool:
	return trechos.any(func(t: Vector2) -> bool: return a < t.y - 0.01 and b > t.x + 0.01)


func _na_frente(t: float, fixo: float, normal: Vector3) -> Vector3:
	return Vector3(t, Planta.ALTURA, fixo) if normal.x == 0.0 else Vector3(fixo, Planta.ALTURA, t)


func _reboco() -> Color:
	var c := Color(REBOCO[_rng.randi() % REBOCO.size()])
	return c.lightened(_rng.randf_range(0.0, 0.15)) if _rng.randf() < 0.6 else c.darkened(_rng.randf_range(0.0, 0.12))


## Casas e galpões do lado de fora do anel, de frente para o distrito: são a barreira natural do mapa.
func frente_externa(bairro: String, a: float, b: float, fixo: float, normal: Vector3) -> void:
	_preencher({"id": "fora", "bairro": bairro}, "", a, b, fixo, normal)
