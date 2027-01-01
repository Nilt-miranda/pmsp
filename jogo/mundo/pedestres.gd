extends RefCounted
## Malha por onde se anda a pé: calçadas, faixas, praça e vielas.
## pontos: centro da calçada livre; ligacoes: vizinhos; travessia: {"a_b": true} com a < b.

const Planta := preload("res://mundo/planta.gd")
const Comunidade := preload("res://mundo/comunidade.gd")
const Lugares := preload("res://mundo/lugares.gd")

var pontos := PackedVector3Array()
var ligacoes: Array[PackedInt32Array] = []
var travessia := {}
var astar := AStar3D.new()


func montar() -> void:
	var esquinas := {}
	for q in Planta.quarteiroes():
		var r: Rect2 = (q.rua as Rect2).grow(-Planta.LIVRE)
		var cantos := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
		var volta: Array[int] = []
		var aneis := {}
		for l in 4:
			var a: Vector2 = cantos[l]
			var b: Vector2 = cantos[(l + 1) % 4]
			var dir := (b - a).normalized()
			var fora := dir.rotated(-PI / 2.0)
			var comp := a.distance_to(b)
			# Primeiro e último ponto do lado ficam no eixo da faixa que cruza esta frente.
			var d0 := Planta.FAIXA - Planta.LIVRE
			var ts := [0.0, d0]
			for k in range(1, 6):
				ts.append(lerpf(d0, comp - d0, k / 6.0))
			ts.append(comp - d0)
			for n in ts.size():
				var p: Vector2 = a + dir * ts[n]
				var id := _ponto(p)
				volta.append(id)
				if n == 1 or n == ts.size() - 1:
					aneis["%d%s" % [l, "a" if n == 1 else "b"]] = _ponto(p + fora * (Planta.LIVRE - 0.35), 0.06)
					_ligar(id, aneis["%d%s" % [l, "a" if n == 1 else "b"]])
		for n in volta.size():
			_ligar(volta[n], volta[(n + 1) % volta.size()])
		esquinas[q.id] = aneis
		_dentro(q, volta)
	# Faixas entre quarteirões vizinhos: L(1) de um com O(3) do outro; S(2) com N(0).
	for q in Planta.quarteiroes():
		var e: Dictionary = esquinas[q.id]
		if q.i < 3:
			var v: Dictionary = esquinas["%d%d" % [q.i + 1, q.j]]
			_faixa(e["1a"], v["3b"])
			_faixa(e["1b"], v["3a"])
		if q.j < 3:
			var v: Dictionary = esquinas["%d%d" % [q.i, q.j + 1]]
			_faixa(e["2b"], v["0a"])
			_faixa(e["2a"], v["0b"])


func _dentro(q: Dictionary, volta: Array[int]) -> void:
	if q.id == "12":
		var t := Planta.terreno("praca")
		var c := t.get_center()
		var centro: Array[int] = []
		# Anel em volta do coreto e quatro caminhos até a calçada da rua e das bordas.
		for k in 8:
			centro.append(_ponto(c + Vector2.from_angle(k * TAU / 8.0) * 9.0))
		for k in 8:
			_ligar(centro[k], centro[(k + 1) % 8])
		var oeste := _ponto(Vector2(t.position.x - 6.0, c.y))
		var leste := _ponto(Vector2(t.end.x + 5.0, c.y))
		var sul := _ponto(Vector2(c.x, t.end.y + 3.0))
		_ligar(centro[4], oeste)
		_ligar(centro[0], leste)
		_ligar(centro[2], sul)
		_ligar(oeste, _mais_perto(volta, oeste))
		_ligar(leste, _mais_perto(volta, leste))
		_ligar(sul, _mais_perto(volta, sul))
	if q.comunidade:
		var nos := {}
		for linha in Comunidade.vielas():
			var ant := -1
			for p: Vector2 in linha:
				var chave := p.snappedf(0.1)
				if not nos.has(chave):
					nos[chave] = _ponto(p, Comunidade.altura(p.x, p.y))
				if ant >= 0:
					_ligar(ant, nos[chave])
				ant = nos[chave]
		for chave: Vector2 in nos:
			var borda: Rect2 = (q.lote as Rect2).grow(-2.0)
			if not borda.has_point(chave):
				_ligar(nos[chave], _mais_perto(volta, nos[chave]))


func _mais_perto(lista: Array[int], de: int) -> int:
	var melhor := lista[0]
	for i in lista:
		if pontos[i].distance_squared_to(pontos[de]) < pontos[melhor].distance_squared_to(pontos[de]):
			melhor = i
	return melhor


func _ponto(p: Vector2, y: float = Planta.ALTURA) -> int:
	var id := pontos.size()
	pontos.append(Vector3(p.x, y, p.y))
	ligacoes.append(PackedInt32Array())
	astar.add_point(id, pontos[id])
	return id


func _ligar(a: int, b: int) -> void:
	if a == b or ligacoes[a].has(b):
		return
	ligacoes[a].append(b)
	ligacoes[b].append(a)
	astar.connect_points(a, b)


func _faixa(a: int, b: int) -> void:
	_ligar(a, b)
	travessia["%d_%d" % [mini(a, b), maxi(a, b)]] = true


func rota(de: Vector3, para: Vector3) -> PackedVector3Array:
	# Quadra e estacionamento são cercados: entra-se e sai-se pela passagem, não atravessando a cerca.
	var saindo := Lugares.passagem(de)
	var entrando := Lugares.passagem(para)
	if not saindo.is_empty() and saindo == entrando:
		return PackedVector3Array([para])
	var r := PackedVector3Array(saindo)
	var a: Vector3 = de if saindo.is_empty() else saindo[1]
	var b: Vector3 = para if entrando.is_empty() else entrando[1]
	r.append_array(astar.get_point_path(astar.get_closest_point(a), astar.get_closest_point(b)))
	entrando.reverse()
	r.append_array(PackedVector3Array(entrando))
	r.append(para)
	return r
