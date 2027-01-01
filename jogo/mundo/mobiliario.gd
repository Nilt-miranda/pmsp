extends RefCounted
## Tudo que fica na calçada e nos espaços abertos: postes, fios, árvores, placas, semáforos, praça, comunidade e bordas do mapa.

const Planta := preload("res://mundo/planta.gd")
const Quadras := preload("res://mundo/quadras.gd")
const Kit := preload("res://mundo/kit.gd")
const Comunidade := preload("res://mundo/comunidade.gd")
const Construtor := preload("res://mundo/construtor.gd")
const Chao := preload("res://mundo/chao.gd")
const Lugares := preload("res://mundo/lugares.gd")
const PLACA_RUA := Vector2(0.96, 0.24)
const PLACA_AFASTADA := 0.06 ## Do eixo do poste até a beira da chapa; as presilhas do modelo contam com isso.
const PLACA_MEIA_ESPESSURA := 0.012

## Bocas de luz: {pos, cor, alcance, forca (1 se faltar)}. Quem acende perto do jogador é luzes.gd.
var lampadas: Array[Dictionary] = []
## Lentes de semáforo: {t: Transform3D, cruz: Vector2i, ns: bool, cor: "vermelho"|"amarelo"|"verde"}.
var lentes: Array[Dictionary] = []
var _kit: Kit
var _quadras: Quadras
var _placas: Array[Dictionary] = [] ## {t, l, a, celula, aceso, cruz só nas de rua}
var _livre: Array[Vector3] = [] ## Pontos da rua que precisam ficar desimpedidos: x, z, raio.
## O mesmo, só por causa de Lugares.NOVOS. Fica à parte porque _livre comanda o sorteio das calçadas: o que está aqui
## tira a árvore ou a lixeira do caminho sem mudar as outras.
var _livre_novo: Array[Vector3] = []
var _celulas: Dictionary
var _usos := {} ## Letreiro -> onde já apareceu.
var _rng := RandomNumberGenerator.new()


func planejar(quadras: Quadras) -> void:
	_quadras = quadras
	_kit = quadras.kit
	_celulas = Dados.ler("res://mundo/modelos/placas.json")
	_rng.seed = 8890
	_reservar()
	_postes()
	_esquinas()
	_calcadas()
	_letreiros()
	_praca()
	_miolos()
	_comunidade()
	_bordas()
	_letreiros_novos()
	_lugares_novos()


func _reservar() -> void:
	for id: String in Dados.mapa().lugares:
		var p := Dados.vetor(Dados.lugar(id).porta) + Dados.vetor(Dados.lugar(id).frente) * 2.4
		(_livre_novo if id in Lugares.NOVOS else _livre).append(Vector3(p.x, p.z, 2.4))
	for q in Planta.quarteiroes():
		var r: Rect2 = q.rua
		var lista: Array[Dictionary] = Planta.rebaixos_fixos(q)
		lista.append_array(_quadras.rebaixos[q.id])
		lista.append_array(_quadras.rebaixos_de_antes[q.id])
		for b in lista:
			var p: Vector2 = {"N": Vector2(b.t, r.position.y), "S": Vector2(b.t, r.end.y), "O": Vector2(r.position.x, b.t), "L": Vector2(r.end.x, b.t)}[b.lado]
			(_livre_novo if b.get("origem") == Quadras.Origem.NOVO else _livre).append(Vector3(p.x, p.y, b.largura / 2.0 + 0.7))


func _desimpedido(p: Vector3, folga := 0.0) -> bool:
	return _longe(_livre, p, folga)


func _longe(lista: Array[Vector3], p: Vector3, folga: float) -> bool:
	for l in lista:
		if Vector2(l.x - p.x, l.y - p.z).length() < l.z + folga:
			return false
	return true


## Frente dos lugares com interior e das lojas: fica sem árvore nem abrigo tapando porta e letreiro.
func _na_vitrine(p: Vector3) -> bool:
	for id: String in Dados.mapa().lugares:
		var l := Dados.lugar(id)
		if l.interior and not id in Lugares.NOVOS and Dados.vetor(l.porta).distance_to(p) < (13.0 if id == "hospital" else 10.5):
			return true
	return _perto_de_letreiro(p, false)


func _perto_de_letreiro(p: Vector3, novo: bool) -> bool:
	for l in _quadras.letreiros:
		if (l.origem == Quadras.Origem.NOVO) == novo and Vector2(l.t.origin.x - p.x, l.t.origin.z - p.z).length() < 3.9:
			return true
	return false


## Atrapalharia a entrada, a fachada ou a vista de um lugar novo?
func _barrado(p: Vector3, folga := 0.5) -> bool:
	if not _longe(_livre_novo, p, folga) or _perto_de_letreiro(p, true):
		return true
	for id: String in Lugares.FRENTE_LIMPA:
		if Dados.mapa().lugares.has(id):
			var local := Lugares.base(id).affine_inverse() * p
			if local.z > 0.0 and local.z < 3.5 and absf(local.x) < Lugares.FRENTE_LIMPA[id]:
				return true
	return false


## A copa de uma árvore neste ponto encostaria na placa de alguma loja?
func _copa_no_letreiro(p: Vector3, raio: float) -> bool:
	for l in _quadras.letreiros:
		var meia: Vector3 = l.t.basis.x * (l.l / 2.0)
		var perto := Geometry3D.get_closest_point_to_segment(p, l.t.origin - meia, l.t.origin + meia)
		if Vector2(perto.x - p.x, perto.z - p.z).length() < raio:
			return true
	return false


func _ocupar(p: Vector3, raio: float) -> void:
	_livre.append(Vector3(p.x, p.z, raio))


static func _giro(frente: Vector3) -> Basis:
	return Basis(Vector3.UP, atan2(frente.x, frente.z))


# --------------------------------------------------------------- postes e fios
func _postes() -> void:
	var anterior := {}
	var n := 0
	for p in Planta.postes():
		var para := Vector3(sin(p.giro), 0, cos(p.giro))
		var ao_longo := Vector3(0, 0, 1) if p.eixo == 0 else Vector3(1, 0, 0)
		var pos: Vector3 = p.pos
		var antes := Vector3.INF ## Onde ele ficaria sem os lugares novos: é o que conta para o sorteio.
		for desvio: float in [0.0, 1.5, -1.5, 2.5, -2.5, 3.5, -3.5]:
			var tenta: Vector3 = p.pos + ao_longo * desvio
			if _desimpedido(tenta, 0.1):
				if antes == Vector3.INF:
					antes = tenta
				if _longe(_livre_novo, tenta, -0.3): # Aperta a folga da garagem do vizinho antes de arrastar o poste.
					pos = tenta
					break
		_ocupar(pos if antes == Vector3.INF else antes, 1.0)
		_livre_novo.append(Vector3(pos.x, pos.z, 1.0))
		_kit.por("poste", pos, para)
		n += 1
		if n % 4 == 0:
			_kit.por("transformador", pos, para)
		var led: bool = pos.x > -9.0 and pos.z < 9.0
		lampadas.append({"pos": pos + para * 2.5 + Vector3.UP * 7.9, "cor": Color("#DCEDFF") if led else Color("#FFB45E"), "alcance": 23.0})
		var linha := "%d_%d_%d" % [p.eixo, p.rua, int(p.lado)]
		if anterior.has(linha):
			_fio(anterior[linha], pos, para)
		anterior[linha] = pos


func _fio(a: Vector3, b: Vector3, para: Vector3) -> void:
	# +X do vão precisa correr de uma ponta à outra; o lado da rua fica em +Z.
	var x := para.cross(Vector3.UP) * -1.0
	var de := a if (b - a).dot(x) > 0.0 else b
	var ate := b if de == a else a
	var v := ate - de
	_kit.por_em("fios", Transform3D(Basis(v / 30.0, Vector3.UP, para), de))


# --------------------------------------------------------------- esquinas
## Cantos do cruzamento que levam placa de rua: dois opostos, sempre do lado de dentro do distrito.
## Onde há semáforo, os dois cantos em que a coluna dele fica longe do poste das placas.
static func cantos_das_placas(i: int, j: int) -> Array[Vector2]:
	var saida: Array[Vector2] = []
	var borda := i in [0, 4] or j in [0, 4]
	var sentido := -1.0 if Planta.SEMAFOROS.has(Vector2i(i, j)) else 1.0
	for s: Vector2 in [Vector2(1, 1), Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1)]:
		var dentro: bool = (i + s.x) in [0.0, 1.0, 2.0, 3.0, 4.0] and (j + s.y) in [0.0, 1.0, 2.0, 3.0, 4.0]
		if dentro and (borda or s.x * s.y == sentido):
			saida.append(s)
	return saida


func _esquinas() -> void:
	for i in 5:
		for j in 5:
			var c := Vector2(Planta.ns()[i].x, Planta.lo()[j].z)
			var h := Vector2(Planta.ns()[i].largura, Planta.lo()[j].largura) / 2.0
			for s in cantos_das_placas(i, j):
				var p := Vector3(c.x + s.x * (h.x + 2.1), Planta.ALTURA, c.y + s.y * (h.y + 0.55))
				var de_cima := Vector3(0, 0, s.y) if s.x == s.y else Vector3(s.x, 0, 0)
				_kit.por("poste_placa", p, de_cima)
				_ocupar(p, 0.8)
				for ao_longo: Vector3 in [Vector3(s.x, 0, 0), Vector3(0, 0, s.y)]:
					# Cada chapa corre paralela à rua que anuncia e começa depois do poste, para o lado de dentro da calçada.
					var rua: Dictionary = Planta.lo()[j] if ao_longo.z == 0.0 else Planta.ns()[i]
					var meio := p + ao_longo * (PLACA_RUA.x / 2.0 + PLACA_AFASTADA) + Vector3.UP * (2.86 if ao_longo == de_cima else 2.58)
					_placas.append({"t": Transform3D(_giro(Vector3(ao_longo.z, 0, ao_longo.x).abs()), meio), "l": PLACA_RUA.x, "a": PLACA_RUA.y, "celula": _celulas.ruas[rua.nome], "aceso": 0.0, "cruz": Vector2i(i, j)})
			var cruz := Vector2i(i, j)
			var anel := i in [0, 4] or j in [0, 4]
			for d: Vector2 in [Vector2(0, 1), Vector2(0, -1), Vector2(1, 0), Vector2(-1, 0)]:
				# d = sentido de quem se aproxima; à direita dele fica a calçada da sua mão.
				var dir := Vector3(d.x, 0, d.y)
				var direita := dir.cross(Vector3.UP)
				var eh_ns := d.x == 0.0
				var meia := h.x if eh_ns else h.y
				var cruzada := h.y if eh_ns else h.x
				var centro := Vector3(c.x, Planta.ALTURA, c.y)
				if Planta.SEMAFOROS.has(cruz):
					var p := centro + dir * (cruzada + 1.6) + direita * (meia + 0.75)
					_kit.por("semaforo", p, -direita)
					_ocupar(p, 1.2)
					for foco: Vector3 in [p - direita * 4.0 + Vector3.UP * 5.1 - dir * 0.12, p + Vector3.UP * 2.9 - dir * 0.2]:
						_kit.por("foco", foco, -dir)
						var nomes := ["verde", "amarelo", "vermelho"]
						for k in 3:
							lentes.append({"t": Transform3D(_giro(-dir), foco + Vector3(0, (k - 1) * 0.31, 0) - dir * 0.115), "cruz": cruz, "ns": eh_ns, "cor": nomes[k]})
				elif eh_ns and not anel:
					var p := centro - dir * (cruzada + 5.3) + direita * (meia + 0.45)
					if _desimpedido(p):
						_kit.por("pare", p, -dir)
						_ocupar(p, 0.8)


# --------------------------------------------------------------- calçadas
func _calcadas() -> void:
	for q in Planta.quarteiroes():
		var r: Rect2 = q.rua
		var chance: float = {"vila_aurora": 0.45, "centro": 0.5, "jardim_palmeiras": 0.9, "vila_operaria": 0.18}[q.bairro]
		for l: Array in [["N", r.position.y, Vector3(0, 0, 1)], ["S", r.end.y, Vector3(0, 0, -1)], ["O", r.position.x, Vector3(1, 0, 0)], ["L", r.end.x, Vector3(-1, 0, 0)]]:
			var dentro: Vector3 = l[2]
			var no_x: bool = dentro.x == 0.0
			var a := (r.position.x if no_x else r.position.y) + 9.0
			var b := (r.end.x if no_x else r.end.y) - 9.0
			var avenida: bool = absf(l[1]) < 9.0
			var t := a
			while t < b:
				var p := Vector3(t, Planta.ALTURA, l[1]) if no_x else Vector3(l[1], Planta.ALTURA, t)
				var na_guia := p + dentro * 0.6
				t += 7.4
				if not _desimpedido(na_guia, 0.5):
					continue
				if _na_vitrine(na_guia):
					continue
				var barrado := _barrado(na_guia)
				if _rng.randf() < chance and not q.comunidade:
					var especie := "arvore_a"
					if q.bairro == "jardim_palmeiras":
						especie = "palmeira" if absf(l[1]) in [115.0, 125.0] else "arvore_a"
					var e := _rng.randf_range(0.82, 1.12)
					var giro := _rng.randf() * TAU
					var semente := _rng.randf()
					if barrado:
						continue
					if especie == "palmeira" or not _copa_no_letreiro(na_guia, 3.0 * e):
						_kit.por(especie, na_guia, Vector3.FORWARD.rotated(Vector3.UP, giro), Color.WHITE, semente, Vector3(e, e, e))
				elif _rng.randf() < 0.3:
					var peca := "saco_lixo" if _rng.randf() < 0.55 else "lixeira"
					if not barrado:
						_kit.por(peca, na_guia, dentro)
			if avenida:
				var meio := (a + b) / 2.0
				for item: Array in [["ponto_onibus", meio - 6.0, 0.62, 2.8, -1.0], ["orelhao", meio + 9.0, 0.95, 1.0, 1.0], ["banca", meio + 24.0, 0.0, 0.0, 0.0]]:
					if item[0] == "banca":
						continue
					var antes := Vector3.INF
					for desvio: float in [0.0, 3.0, -3.0, 6.0, -6.0, 9.0, -9.0, 13.0, -13.0, 20.0, -20.0, 27.0, -27.0]:
						var d: float = item[1] + desvio
						var p := (Vector3(d, Planta.ALTURA, l[1]) if no_x else Vector3(l[1], Planta.ALTURA, d)) + dentro * float(item[2])
						if _desimpedido(p, item[3]) and not _na_vitrine(p):
							if antes == Vector3.INF:
								antes = p
							if not _barrado(p, item[3]):
								_kit.por(item[0], p, dentro * float(item[4]))
								_livre_novo.append(Vector3(p.x, p.z, item[3]))
								break
					if antes != Vector3.INF:
						_ocupar(antes, item[3])


## Placas das lojas e galpões, a partir do letreiro número `desde`.
func _letreiros(desde := 0) -> void:
	for l: Dictionary in _quadras.letreiros.slice(desde):
		if l.origem != Quadras.Origem.NOVO:
			_letreiro(l)


## Fica com o nome cujo uso mais próximo está mais longe daqui: vizinhos nunca repetem.
func _letreiro(l: Dictionary) -> void:
	var o: Vector3 = l.t.origin
	var opcoes: Array = _celulas[l.ramo]
	var melhor: Array = opcoes[0]
	var folga := -1.0
	var inicio := _rng.randi() % opcoes.size()
	for k in opcoes.size():
		var c: Array = opcoes[(inicio + k) % opcoes.size()]
		var d := 9999.0
		for u: Vector3 in _usos.get(str(c), []):
			d = minf(d, u.distance_to(o))
		if d > folga:
			folga = d
			melhor = c
	if not _usos.has(str(melhor)):
		_usos[str(melhor)] = []
	_usos[str(melhor)].append(o)
	if l.origem != Quadras.Origem.SAIU:
		_placas.append({"t": l.t, "l": l.l, "a": l.l / 4.0, "celula": melhor, "aceso": 0.75 if l.ramo == "loja" else 0.0})


## Lojas que entraram na sobra ao lado de um lugar novo. Por último, para não mexer no nome das outras.
func _letreiros_novos() -> void:
	for l in _quadras.letreiros:
		if l.origem == Quadras.Origem.NOVO:
			_letreiro(l)


## Luzes e moitas do posto, do estacionamento, da quadra e da farmácia. O modelo de cada um é posto por quadras.gd.
func _lugares_novos() -> void:
	for id: String in Lugares.NOVOS:
		if not Dados.mapa().lugares.has(id):
			continue
		var base := Lugares.base(id)
		for l: Array in Lugares.LUZES.get(id, []):
			lampadas.append({"pos": base * Vector3(l[0], l[1], l[2]), "cor": Color("#E8F1FF"), "alcance": l[3], "forca": l[4]})
		for m: Array in Lugares.MOITAS.get(id, []):
			_kit.por("moita", base * Vector3(m[0], 0.25, m[1]), base.basis.z, Color.WHITE, -1.0, Vector3(0.8, 0.6, 0.5))


# --------------------------------------------------------------- praça
func _praca() -> void:
	var t := Planta.terreno("praca")
	var c := Vector3(t.get_center().x, Planta.ALTURA, t.get_center().y)
	_kit.por("coreto", c, Vector3.BACK, Color("#D8D2C2"), 0.2)
	for k in 8:
		var d := Vector3.FORWARD.rotated(Vector3.UP, (k + 0.5) * TAU / 8.0)
		_kit.por("banco_praca", c + d * 11.4, -d)
		_kit.por("palmeira" if k % 2 == 0 else "arvore_b", c + d * (16.0 if k % 2 == 0 else 19.0), d)
	for k in 4:
		var d := Vector3.FORWARD.rotated(Vector3.UP, (k + 0.5) * TAU / 4.0)
		_lampiao(c + d * 12.6 + d.cross(Vector3.UP) * 2.0)
	for x: float in [-104.0, -92.0, -80.0, -40.0, -28.0, -18.0]:
		for z: float in [48.0, 60.0, 88.0, 101.0]:
			var p := Vector3(x + _rng.randf_range(-2, 2), Planta.ALTURA, z + _rng.randf_range(-2, 2))
			if Vector2(p.x - c.x, p.z - c.z).length() > 22.0 and absf(p.z - c.z) > 4.0:
				var e := _rng.randf_range(0.8, 1.25)
				_kit.por("arvore_b" if _rng.randf() < 0.6 else "arvore_a", p, Vector3.FORWARD.rotated(Vector3.UP, _rng.randf() * TAU), Color.WHITE, _rng.randf(), Vector3(e, e, e))
	for x: float in [-96.0, -84.0, -36.0, -24.0]:
		_kit.por("banco_praca", Vector3(x, Planta.ALTURA, c.z - 2.4), Vector3.BACK)
		_lampiao(Vector3(x + 3.0, Planta.ALTURA, c.z + 2.3))
	for x: float in [-66.0, -54.0]:
		_lampiao(Vector3(x, Planta.ALTURA, 98))
	_kit.por("banca", Vector3(-26, Planta.ALTURA, 107.5), Vector3.BACK)
	for p: Vector3 in [Vector3(77.2, 0, -20), Vector3(106.8, 0, -20), Vector3(92, 0, -47)]:
		_lampiao(p)
	for i in 14:
		_kit.por("moita", Vector3(-104.0 + i * 6.6, Planta.ALTURA, 39.6), Vector3.BACK)
	for i in 25:
		_kit.por("muro", Vector3(-110.0 + i * 4.0, Planta.ALTURA, 37.6), Vector3.BACK, Color("#D3C7AC"), 0.4)


func _lampiao(p: Vector3) -> void:
	_kit.por("poste_praca", p, Vector3.BACK)
	lampadas.append({"pos": p + Vector3.UP * 3.65, "cor": Color("#FFD9A0"), "alcance": 14.0})


## Caminhos da praça, desenhados por cima da grama.
func piso_praca(raiz: Node3D, mat: Material) -> void:
	var k := Construtor.new()
	var t := Planta.terreno("praca")
	var c := t.get_center()
	var y := Planta.ALTURA + 0.015
	var cor := Color("#a39d92")
	var roda := PackedVector2Array()
	for i in 32:
		roda.append(c + Vector2.from_angle(i * TAU / 32.0) * 12.6)
	k.poligono(roda, y, cor, Chao.Piso.PEDRA)
	for r: Rect2 in [Rect2(-112, c.y - 1.7, 40, 3.4), Rect2(c.x + 12, c.y - 1.7, 37, 3.4), Rect2(c.x - 1.9, c.y + 12, 3.8, 112 - c.y - 12), Rect2(-100, 106, 80, 6)]:
		k.retangulo(r, y - 0.005, cor, Chao.Piso.PEDRA)
	var m := MeshInstance3D.new()
	raiz.add_child(Chao.corpo_de_malha(k, "ColisaoCaminhosPraca", "asfalto"))
	m.name = "CaminhosPraca"
	m.mesh = k.malha(mat)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	raiz.add_child(m)


# --------------------------------------------------------------- miolos
func _miolos() -> void:
	for q in Planta.quarteiroes():
		if q.id == "12" or q.comunidade:
			continue
		var r: Rect2 = (q.lote as Rect2).grow(-32.0)
		if q.bairro == "centro":
			for s: Vector2 in [Vector2(0.25, 0.55), Vector2(0.75, 0.55)]:
				var p := r.position + r.size * s
				if q.id == "21":
					p.y = r.position.y + 6.0
				_kit.por(["predio_a", "predio_b", "predio_c"][_rng.randi() % 3], Vector3(p.x, Planta.ALTURA, p.y), Vector3.BACK, Color("#c9bfa8").lerp(Color("#9fb0b4"), _rng.randf()))
			continue
		for n in 9:
			var p := Vector3(_rng.randf_range(r.position.x, r.end.x), Planta.ALTURA, _rng.randf_range(r.position.y, r.end.y))
			var e := _rng.randf_range(0.9, 1.35)
			_kit.por("arvore_b" if n % 3 else "arvore_a", p, Vector3.FORWARD.rotated(Vector3.UP, _rng.randf() * TAU), Color.WHITE, _rng.randf(), Vector3(e, e, e))


# --------------------------------------------------------------- comunidade
func _comunidade() -> void:
	var m := Comunidade.LARGURA / 2.0 + 0.15
	var cortes := [128.0 - m, 146.0, 180.0, 214.0, 232.0 + m]
	for i in 4:
		for j in 4:
			var cel := Rect2(cortes[i] + m, cortes[j] + m, cortes[i + 1] - cortes[i] - 2.0 * m, cortes[j + 1] - cortes[j] - 2.0 * m)
			while cel.size.x > 5.5 and cel.size.y > 5.5:
				_fila(cel.position, Vector2(cel.end.x, cel.position.y), Vector3(0, 0, -1))
				if cel.size.y > 12.4:
					_fila(Vector2(cel.position.x, cel.end.y), cel.end, Vector3(0, 0, 1))
				if cel.size.y > 17.5:
					_fila(cel.position + Vector2(0, 6.5), Vector2(cel.position.x, cel.end.y - 6.5), Vector3(-1, 0, 0))
					if cel.size.x > 12.4:
						_fila(Vector2(cel.end.x, cel.position.y + 6.5), cel.end - Vector2(0, 6.5), Vector3(1, 0, 0))
				cel = cel.grow(-7.6)
	for c: float in [146.0, 180.0, 214.0]:
		for t: float in [135.0, 163.0, 197.0, 225.0]:
			for p: Vector2 in [Vector2(c + 1.05, t), Vector2(t, c + 1.05)]:
				var frente := Vector3(-1, 0, 0) if p.x == c + 1.05 else Vector3(0, 0, -1)
				var pos := Vector3(p.x, Comunidade.altura(p.x, p.y) - 0.05, p.y)
				_kit.por("poste", pos, frente, Color.WHITE, -1.0, Vector3(0.75, 0.72, 0.5))
				lampadas.append({"pos": pos + frente * 1.2 + Vector3.UP * 5.6, "cor": Color("#FFB45E"), "alcance": 15.0})
		for par: Vector2 in [Vector2(135, 163), Vector2(163, 197), Vector2(197, 225)]:
			for eixo in 2:
				var a := Vector2(c + 1.05, par.x) if eixo == 0 else Vector2(par.x, c + 1.05)
				var b := Vector2(c + 1.05, par.y) if eixo == 0 else Vector2(par.y, c + 1.05)
				var pa := Vector3(a.x, Comunidade.altura(a.x, a.y) - 0.05, a.y)
				var v := Vector3(b.x, Comunidade.altura(b.x, b.y) - 0.05, b.y) - pa
				var lado := Vector3(v.x, 0, v.z).normalized().cross(Vector3.UP)
				_kit.por_em("fios", Transform3D(Basis(v / 30.0, Vector3.UP * 0.72, lado * 0.5), pa))


## Fila de barracos encostados entre dois cantos, de frente para `normal`.
func _fila(a: Vector2, b: Vector2, normal: Vector3) -> void:
	var tipos := ["barraco_a", "barraco_b", "barraco_c", "barraco_d", "barraco_e"]
	var pesos := PackedFloat32Array([1.6, 3.0, 2.4, 1.8, 1.2])
	var comp := a.distance_to(b)
	var lista: Array[String] = []
	var soma := 0.0
	while true:
		var p: String = tipos[_rng.rand_weighted(pesos)]
		if soma + _kit.largura(p) > comp:
			break
		lista.append(p)
		soma += _kit.largura(p)
	if lista.is_empty():
		return
	var esc := minf(comp / soma, 1.18)
	var t := (comp - soma * esc) / 2.0
	var dir := (b - a) / comp
	for p in lista:
		var l := _kit.largura(p) * esc
		var c := a + dir * (t + l / 2.0)
		t += l
		var h := -INF
		var porta := INF
		for s: float in [-0.45, 0.0, 0.45]:
			var g := c + dir * l * s
			h = maxf(h, Comunidade.altura(g.x, g.y))
			porta = minf(porta, Comunidade.altura(g.x, g.y))
		var cor := Color(Quadras.REBOCO[_rng.randi() % Quadras.REBOCO.size()])
		_kit.por(p, Vector3(c.x, lerpf(porta, h, 0.65), c.y), normal, cor, _rng.randf(), Vector3(esc, 1, 1))


# --------------------------------------------------------------- bordas do mapa
func _bordas() -> void:
	var borda := 248.0
	# Norte: ferrovia. Oeste: muro e mato. Sul e leste: casas e galpões de costas para fora do distrito.
	for i in 83:
		_kit.por("muro_pre", Vector3(-246.0 + i * 6.0, Planta.ALTURA, -borda - 0.4), Vector3.BACK)
	for i in 22:
		for z: float in [-257.0, -264.0]:
			_kit.por("trilho", Vector3(-315.0 + i * 30.0, 0.1, z), Vector3.BACK)
	for i in 6:
		_kit.por("vagao", Vector3(-150.0 + i * 14.6, 0.1, -264.0), Vector3.BACK)
	for i in 124:
		_kit.por("muro", Vector3(-borda - 0.4, Planta.ALTURA, -246.0 + i * 4.0), Vector3.RIGHT, Color("#A9A79C"), fmod(i * 0.37, 1.0))
	for i in 90:
		_kit.por("mato", Vector3(-borda + _rng.randf_range(-0.1, 0.25), Planta.ALTURA, _rng.randf_range(-243, 243)), Vector3.RIGHT.rotated(Vector3.UP, _rng.randf() * TAU), Color.WHITE, -1.0, Vector3(0.3, 0.7, 0.8))
	for i in 46:
		for lado in 2:
			var e := _rng.randf_range(0.9, 1.4)
			var fora := _rng.randf_range(254, 275)
			var ao := -246.0 + i * 11.0
			_kit.por("arvore_b", Vector3(-fora, 0.1, ao) if lado == 0 else Vector3(ao, 0.1, -fora - 16.0), Vector3.FORWARD.rotated(Vector3.UP, _rng.randf() * TAU), Color.WHITE, _rng.randf(), Vector3(e, e, e))
	var ja_postos := _quadras.letreiros.size()
	_quadras.frente_externa("jardim_palmeiras", -borda, 0.0, borda, Vector3(0, 0, -1))
	_quadras.frente_externa("vila_operaria", 0.0, borda, borda, Vector3(0, 0, -1))
	_quadras.frente_externa("vila_operaria", 0.0, borda, borda, Vector3(-1, 0, 0))
	_quadras.frente_externa("vila_aurora", -borda, 0.0, borda, Vector3(-1, 0, 0))
	_letreiros(ja_postos)
	for i in 12:
		for l: Vector3 in [Vector3.FORWARD, Vector3.BACK, Vector3.LEFT, Vector3.RIGHT]:
			var ao := l.cross(Vector3.UP) * (-330.0 + i * 60.0)
			_kit.por("horizonte", l * (322.0 if i % 2 else 336.0) + ao, -l, Color.WHITE, _rng.randf())


# --------------------------------------------------------------- montagem
func montar(raiz: Node3D, mat_placa: ShaderMaterial, mat_piso: Material) -> void:
	piso_praca(raiz, mat_piso)
	_montar_placas(raiz, mat_placa)
	_institucional(raiz)
	# Fecho de segurança atrás dos muros e das casas da borda.
	var corpo := StaticBody3D.new()
	corpo.name = "FechoDoMapa"
	for l: Vector3 in [Vector3.FORWARD, Vector3.BACK, Vector3.LEFT, Vector3.RIGHT]:
		var f := CollisionShape3D.new()
		f.shape = BoxShape3D.new()
		f.shape.size = Vector3(540, 30, 1) if l.x == 0.0 else Vector3(1, 30, 540)
		f.position = l * 249.6 + Vector3.UP * 15.0
		corpo.add_child(f)
	raiz.add_child(corpo)


func _montar_placas(raiz: Node3D, mat: ShaderMaterial) -> void:
	var caixa := Construtor.new()
	# Chapa de frente e verso, com a mesma imagem nos dois lados.
	for s: float in [1.0, -1.0]:
		var z := PLACA_MEIA_ESPESSURA * s
		var u := [Vector3(-0.5 * s, 0.5, z), Vector3(0.5 * s, 0.5, z), Vector3(0.5 * s, -0.5, z), Vector3(-0.5 * s, -0.5, z)]
		caixa.quad(u[0], u[1], u[2], u[3], Vector3(0, 0, s), Color.WHITE, 0)
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = caixa.pontos
	a[Mesh.ARRAY_NORMAL] = caixa.normais
	var uv := PackedVector2Array()
	for i in caixa.pontos.size():
		var p := caixa.pontos[i]
		uv.append(Vector2(p.x * signf(p.z) + 0.5, 0.5 - p.y))
	a[Mesh.ARRAY_TEX_UV] = uv
	var malha := ArrayMesh.new()
	malha.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	var setores := {}
	for p in _placas:
		var o: Vector3 = p.t.origin
		var s := Vector2i(floori(o.x / 120.0), floori(o.z / 120.0))
		if not setores.has(s):
			setores[s] = []
		setores[s].append(p)
	for s: Vector2i in setores:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = malha
		mm.instance_count = setores[s].size()
		for i in setores[s].size():
			var p: Dictionary = setores[s][i]
			mm.set_instance_transform(i, (p.t as Transform3D) * Transform3D(Basis.from_scale(Vector3(p.l, p.a, 1.0)), Vector3.ZERO))
			mm.set_instance_custom_data(i, Color(p.celula[0], p.celula[1], p.aceso))
		var no := MultiMeshInstance3D.new()
		no.name = "Placas_%d_%d" % [s.x, s.y]
		no.multimesh = mm
		no.material_override = mat
		no.visibility_range_end = 230.0
		no.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		raiz.add_child(no)


## Brasão e bandeiras do batalhão (imagens trocáveis em comum/institucional).
func _institucional(raiz: Node3D) -> void:
	var m: Dictionary = _kit.medidas.lugar_batalhao
	var t := Transform3D(Basis.IDENTITY, Vector3(Planta.terreno("batalhao").get_center().x, Planta.ALTURA, -11))
	var brasao := MeshInstance3D.new()
	brasao.name = "Brasao"
	brasao.mesh = QuadMesh.new()
	brasao.mesh.size = Vector2.ONE * float(m.brasao[3])
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = load("res://comum/institucional/logomarca_pmesp.png")
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mat.roughness = 0.6
	brasao.material_override = mat
	brasao.transform = t * Transform3D(Basis.IDENTITY, Vector3(m.brasao[0], m.brasao[1], m.brasao[2]))
	brasao.visibility_range_end = 200.0
	raiz.add_child(brasao)
	var pano := PlaneMesh.new()
	pano.orientation = PlaneMesh.FACE_Z
	pano.size = Vector2(1.8, 1.2)
	pano.subdivide_width = 12
	pano.subdivide_depth = 3
	pano.center_offset = Vector3(0.95, 0, 0)
	var mb := ShaderMaterial.new()
	mb.shader = preload("res://mundo/shaders/bandeira.gdshader")
	mb.set_shader_parameter("imagem", load("res://comum/institucional/bandeira_sp.png"))
	var b := MeshInstance3D.new()
	b.name = "BandeiraSP"
	b.mesh = pano
	b.material_override = mb
	b.position = t * Vector3(m.mastros[0][0], m.mastros[0][1] - 0.7, m.mastros[0][2])
	b.visibility_range_end = 220.0
	raiz.add_child(b)
