extends RefCounted
## Decide o que fica em cada lote. planejar() sorteia (sempre igual), montar() constrói.

const Planta := preload("res://mundo/planta.gd")
const Kit := preload("res://mundo/kit.gd")
const Comunidade := preload("res://mundo/comunidade.gd")
const Construtor := preload("res://mundo/construtor.gd")

const REBOCO: Array[String] = ["#B98F4E", "#7FA39A", "#C08672", "#D3C7AC", "#C9BFA8", "#A9A79C", "#D8D2C2", "#9FB0B4", "#B5A27C", "#CDB89A"]
## Peças por bairro com peso no sorteio.
const PERFIL := {
	"vila_aurora": {"sobrado_a": 3, "sobrado_b": 3, "sobrado_loja_a": 3, "sobrado_loja_b": 3, "terrea_a": 1, "predinho": 1},
	"centro": {"predio_a": 3, "predio_b": 3, "predio_c": 2, "sobrado_loja_a": 2, "banco": 1, "predinho": 2},
	"jardim_palmeiras": {"terrea_a": 4, "terrea_b": 4, "terrea_c": 3, "sobrado_a": 1},
	"vila_operaria": {"galpao_a": 3, "galpao_b": 3, "terrea_c": 1, "sobrado_loja_b": 2, "sobrado_b": 1}}

var kit := Kit.new()
var rebaixos := {} ## id do quarteirão -> rebaixos de garagem
var _rng := RandomNumberGenerator.new()


func planejar() -> void:
	_rng.seed = 570057
	for q in Planta.quarteiroes():
		rebaixos[q.id] = [] as Array[Dictionary]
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
	kit.por("lugar_patio", Vector3(92, 0, -11), Vector3.BACK, Color(String(kit.medidas["lugar_patio"].cor)), 0.3)


## Preenche uma frente de rua entre a e b (coordenada ao longo), pulando os terrenos dos lugares.
func _frente(q: Dictionary, lado: String, a: float, b: float, fixo: float, normal: Vector3) -> void:
	var trechos: Array[Vector2] = [Vector2(a, b)]
	var ocupados: Array[Rect2] = [Planta.patio()]
	for id: String in Dados.mapa().lugares:
		ocupados.append(Planta.terreno(id))
	for o in ocupados:
		var ao_longo := Vector2(o.position.x, o.end.x) if normal.x == 0.0 else Vector2(o.position.y, o.end.y)
		var dentro := Vector2(o.position.y, o.end.y) if normal.x == 0.0 else Vector2(o.position.x, o.end.x)
		var prof := Vector2(fixo, fixo - (normal.x + normal.z) * 24.0)
		if maxf(dentro.x, minf(prof.x, prof.y)) >= minf(dentro.y, maxf(prof.x, prof.y)) - 0.01:
			continue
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
	for t in trechos:
		_preencher(q, lado, t.x, t.y, fixo, normal)


func _preencher(q: Dictionary, lado: String, a: float, b: float, fixo: float, normal: Vector3) -> void:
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
		kit.por("muro", _na_frente(meio, fixo, normal), normal, _reboco(), -1.0, Vector3((b - a) / kit.largura("muro"), 1, 1))
		return
	var esc := (b - a) / soma
	var c := a
	for p in pecas:
		var l := kit.largura(p) * esc
		var meio := c + l / 2.0
		c += l
		kit.por(p, _na_frente(meio, fixo, normal), normal, _reboco(), _rng.randf(), Vector3(esc, 1, 1))
		if kit.medidas[p].has("garagem"):
			var g: Array = kit.medidas[p].garagem
			# +X da peça corre para a direita de quem olha da casa para a rua, virado conforme o lado.
			var sentido := normal.z if normal.x == 0.0 else -normal.x
			rebaixos[q.id].append({"lado": lado, "t": meio + sentido * g[0] * esc, "largura": g[1] * esc, "fundo": false})


func _na_frente(t: float, fixo: float, normal: Vector3) -> Vector3:
	return Vector3(t, Planta.ALTURA, fixo) if normal.x == 0.0 else Vector3(fixo, Planta.ALTURA, t)


func _reboco() -> Color:
	var c := Color(REBOCO[_rng.randi() % REBOCO.size()])
	return c.lightened(_rng.randf_range(0.0, 0.15)) if _rng.randf() < 0.6 else c.darkened(_rng.randf_range(0.0, 0.12))


func montar(raiz: Node3D, mat_kit: Material, mat_folha: Material, mat_piso: Material) -> void:
	_morro(raiz, mat_piso)
	kit.montar(raiz, mat_kit, mat_folha)


func _morro(raiz: Node3D, mat: Material) -> void:
	var k := Construtor.new()
	var n := 44
	var passo := 104.0 / n
	for i in n:
		for j in n:
			var x := 128.0 + i * passo
			var z := 128.0 + j * passo
			var p: Array[Vector3] = []
			for d: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
				p.append(Vector3(x + d.x * passo, Comunidade.altura(x + d.x * passo, z + d.y * passo), z + d.y * passo))
			k.quad(p[0], p[1], p[2], p[3], Vector3.UP, Color("#7a6a56"), 4)
	var m := MeshInstance3D.new()
	m.mesh = k.malha(mat)
	m.name = "Morro"
	raiz.add_child(m)
	var corpo := StaticBody3D.new()
	corpo.name = "ColisaoMorro"
	var f := CollisionShape3D.new()
	f.shape = ConcavePolygonShape3D.new()
	f.shape.set_faces(k.pontos)
	corpo.add_child(f)
	raiz.add_child(corpo)
