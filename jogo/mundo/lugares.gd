extends RefCounted
## Lugares abertos da versão 0.4 (posto, estacionamento, quadra) e a fachada da farmácia: vagas, pontos, guias e luzes.
## Medidas em metros a partir da porta do mapa.json: x para a direita de quem olha da calçada para o lugar,
## z para a rua (o terreno fica em z negativo). Os modelos de fontes_3d/mundo/lugares.py usam as mesmas medidas.

const Planta := preload("res://mundo/planta.gd")
## Ocuparam terreno de prédio comum: quadras.gd e mobiliario.gd sorteiam a cidade como se eles não existissem.
const NOVOS: Array[String] = ["posto", "estacionamento", "quadra", "farmacia"]
## [x, z, para onde aponta a frente do carro: "fundo", "rua" ou "esquerda"].
const VAGAS := {
	"posto": [[0.0, -3.7, "esquerda"], [0.0, -8.7, "esquerda"], [0.0, -11.7, "esquerda"], [0.0, -16.7, "esquerda"]],
	"estacionamento": [
		[-12.15, -21.0, "fundo"], [-9.45, -21.0, "fundo"], [-6.75, -21.0, "fundo"], [-4.05, -21.0, "fundo"], [-1.35, -21.0, "fundo"],
		[1.35, -21.0, "fundo"], [4.05, -21.0, "fundo"], [6.75, -21.0, "fundo"], [9.45, -21.0, "fundo"], [12.15, -21.0, "fundo"],
		[-14.2, -3.9, "rua"], [-11.5, -3.9, "rua"], [11.5, -3.9, "rua"], [14.2, -3.9, "rua"]]}
## Nome -> [x, z] no piso do terreno, ou [x, z, altura] na guia rebaixada.
const PONTOS := {
	"posto": {"caixa": [-5.0, -18.5], "bomba_1": [0.9, -7.2], "bomba_2": [0.9, -13.2], "entrada": [10.0, 2.4, 0.075], "saida": [-17.4, -10.2, 0.075]},
	"estacionamento": {"guarita": [3.8, -3.4], "entrada": [0.0, 2.4, 0.075]},
	"quadra": {"centro": [0.0, -10.5], "gol_a": [-13.0, -10.5], "gol_b": [13.0, -10.5], "arquibancada": [0.0, -19.4], "portao": [0.0, -0.9]},
	"farmacia": {"porta": [0.0, 0.6]}}
## Guias rebaixadas por quarteirão: {lugar, lado, t, largura} no mapa, como em Planta.rebaixos_fixos.
const REBAIXOS := {
	"11": [{"lugar": "posto", "lado": "S", "t": -87.0, "largura": 7.0, "fundo": false}, {"lugar": "posto", "lado": "O", "t": -21.2, "largura": 9.0, "fundo": false}],
	"20": [{"lugar": "estacionamento", "lado": "S", "t": 58.0, "largura": 6.0, "fundo": false}]}

## Luz da noite: [x, altura, z, alcance, força].
const LUZES := {
	"posto": [[-3.5, 4.6, -5.5, 17.0, 1.2], [3.5, 4.6, -5.5, 17.0, 1.2], [-3.5, 4.6, -14.8, 17.0, 1.2], [3.5, 4.6, -14.8, 17.0, 1.2]],
	"estacionamento": [[-16.4, 5.5, -12.0, 24.0, 1.5], [16.4, 5.5, -12.0, 24.0, 1.5], [0.0, 5.5, -22.3, 24.0, 1.5]],
	"quadra": [[-15.4, 7.8, -2.8, 26.0, 1.5], [15.4, 7.8, -2.8, 26.0, 1.5], [-15.4, 7.8, -20.4, 26.0, 1.5], [15.4, 7.8, -20.4, 26.0, 1.5]],
	"farmacia": [[0.0, 3.1, 1.6, 9.0, 0.5]]}
const MOITAS := {"posto": [[-12.0, -0.9], [-9.6, -0.9], [-7.2, -0.9], [-4.8, -0.9]]}
## Terreno cercado: o único jeito de entrar a pé, [lado de dentro, lado de fora], em [x, z].
const PASSAGENS := {"quadra": [[0.0, -1.6], [0.0, 1.4]], "estacionamento": [[0.0, -1.6], [0.0, 1.4]]}
## Metade da largura da calçada sem árvore, lixeira nem ponto de ônibus na frente.
const FRENTE_LIMPA := {"posto": 15.0, "estacionamento": 8.0, "quadra": 5.0, "farmacia": 8.0}


## Origem do lugar: no piso, na porta, com +Z para a rua.
static func base(id: String) -> Transform3D:
	var l := Dados.lugar(id)
	var frente := Dados.vetor(l.frente)
	return Transform3D(Basis(Vector3.UP, atan2(frente.x, frente.z)), Dados.vetor(l.porta))


## Guias rebaixadas dos lugares novos neste quarteirão.
static func rebaixos(quarteirao: String) -> Array:
	return REBAIXOS.get(quarteirao, []).filter(func(b: Dictionary) -> bool: return Dados.mapa().lugares.has(b.lugar))


static func vagas(id: String) -> Array[Transform3D]:
	var saida: Array[Transform3D] = []
	for v: Array in VAGAS.get(id, []):
		var giro: float = {"fundo": 0.0, "rua": PI, "esquerda": PI / 2.0}[v[2]]
		saida.append(base(id) * Transform3D(Basis(Vector3.UP, giro), Vector3(v[0], 0.0, v[1])))
	return saida


static func pontos(id: String) -> Dictionary:
	var saida := {}
	for nome: String in PONTOS.get(id, {}):
		var p: Array = PONTOS[id][nome]
		var v := base(id) * Vector3(p[0], 0.0, p[1])
		if p.size() > 2:
			v.y = p[2]
		saida[nome] = v
	return saida


## Passagem a pé do terreno cercado em que `pos` está: [dentro, fora], ou [] se não está em nenhum.
static func passagem(pos: Vector3) -> Array[Vector3]:
	var saida: Array[Vector3] = []
	for id: String in PASSAGENS:
		if Dados.mapa().lugares.has(id) and pos.y > -50.0 and Planta.terreno(id).has_point(Vector2(pos.x, pos.z)):
			for p: Array in PASSAGENS[id]:
				saida.append(base(id) * Vector3(p[0], 0.0, p[1]))
	return saida
