extends RefCounted
## Leitura do mapa.json já resolvida: quarteirões, guias rebaixadas, semáforos e postes.
## Só dados; quem desenha é o exterior.

const ALTURA := 0.15
const RAIO_ESQUINA := 3.0
const FAIXA := 3.6 ## Eixo da faixa de pedestre: distância até a borda da rua transversal.
const LIVRE := 1.6 ## Centro da calçada livre: distância até o meio-fio.
const SEMAFOROS: Array[Vector2i] = [Vector2i(2, 2), Vector2i(1, 2), Vector2i(3, 2), Vector2i(2, 1), Vector2i(2, 3)]


static func ns() -> Array:
	return Dados.mapa().ruas.norte_sul


static func lo() -> Array:
	return Dados.mapa().ruas.leste_oeste


## 16 quarteirões: {id, i, j, rua: Rect2 até o meio-fio, lote: Rect2 depois da calçada, bairro}.
static func quarteiroes() -> Array[Dictionary]:
	var calcada: float = Dados.mapa().ruas.calcada
	var saida: Array[Dictionary] = []
	for i in 4:
		for j in 4:
			var a := Vector2(ns()[i].x + ns()[i].largura / 2.0, lo()[j].z + lo()[j].largura / 2.0)
			var b := Vector2(ns()[i + 1].x - ns()[i + 1].largura / 2.0, lo()[j + 1].z - lo()[j + 1].largura / 2.0)
			var r := Rect2(a, b - a)
			var bairro := ("vila_aurora" if j < 2 else "jardim_palmeiras") if i < 2 else ("centro" if j < 2 else "vila_operaria")
			saida.append({"id": "%d%d" % [i, j], "i": i, "j": j, "rua": r, "lote": r.grow(-calcada), "bairro": bairro,
				"comunidade": i == 3 and j == 3})
	return saida


static func terreno(id: String) -> Rect2:
	var t: Dictionary = Dados.lugar(id).terreno
	return Rect2(t.x[0], t.z[0], t.x[1] - t.x[0], t.z[1] - t.z[0])


## Área rebaixada (y = 0) das viaturas.
static func patio() -> Rect2:
	return Rect2(76, -48, 32, 37)


## Rebaixos fixos por lado do quarteirão: {lado, t, largura, fundo}. fundo = a calçada inteira desce.
static func rebaixos_fixos(q: Dictionary) -> Array[Dictionary]:
	var r: Rect2 = q.rua
	var s: Array[Dictionary] = []
	for lado in ["N", "S"]:
		s.append({"lado": lado, "t": r.position.x + FAIXA, "largura": 1.4, "fundo": false})
		s.append({"lado": lado, "t": r.end.x - FAIXA, "largura": 1.4, "fundo": false})
	for lado in ["L", "O"]:
		s.append({"lado": lado, "t": r.position.y + FAIXA, "largura": 1.4, "fundo": false})
		s.append({"lado": lado, "t": r.end.y - FAIXA, "largura": 1.4, "fundo": false})
	if q.id == "21":
		s.append({"lado": "S", "t": 92.0, "largura": 8.0, "fundo": true})
	if q.id == "02":
		s.append({"lado": "S", "t": -177.0, "largura": 3.2, "fundo": false})
	return s


## Postes a cada 30 m (15, 45, 75, 105 depois de cada esquina). {pos, giro, avenida, rua, lado}
static func postes() -> Array[Dictionary]:
	var s: Array[Dictionary] = []
	for eixo in 2:
		var ruas: Array = ns() if eixo == 0 else lo()
		for idx in ruas.size():
			var rua: Dictionary = ruas[idx]
			var c: float = rua.x if eixo == 0 else rua.z
			var larga: bool = rua.largura > 12
			for lado: float in ([-1.0, 1.0] if larga else [-1.0]):
				for k in range(-8, 8):
					var t := k * 30.0 + 15.0
					if absf(t) > 236.0:
						continue
					var d: float = c + lado * (rua.largura / 2.0 + 0.55)
					var pos := Vector3(d, ALTURA, t) if eixo == 0 else Vector3(t, ALTURA, d)
					# O braço (+Z do modelo) aponta para a rua.
					var para := Vector3(-lado, 0, 0) if eixo == 0 else Vector3(0, 0, -lado)
					s.append({"pos": pos, "giro": atan2(para.x, para.z), "avenida": larga, "eixo": eixo, "rua": idx, "lado": lado, "t": t})
	return s
