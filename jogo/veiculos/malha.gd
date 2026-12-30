extends RefCounted
## Malha de ruas do mapa.json em faixas de mão direita. Rumos: 0 = leste, 1 = sul, 2 = oeste, 3 = norte.
## Um cruzamento é Vector2i(índice da rua norte-sul, índice da rua leste-oeste).

const RUMOS: Array[Vector3] = [Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(-1, 0, 0), Vector3(0, 0, -1)]
const NENHUM := Vector2i(-1, -1)
const PASSO := 2.0

var xs: PackedFloat32Array = []
var zs: PackedFloat32Array = []
var largura_ns: PackedFloat32Array = []
var largura_lo: PackedFloat32Array = []
## id -> {"pos": Vector3, "raio": float}
var interdicoes := {}


func _init(ruas: Dictionary) -> void:
	for r in ruas.norte_sul:
		xs.append(r.x)
		largura_ns.append(r.largura)
	for r in ruas.leste_oeste:
		zs.append(r.z)
		largura_lo.append(r.largura)


func centro(no: Vector2i) -> Vector3:
	return Vector3(xs[no.x], 0, zs[no.y])


## Metade da largura das ruas que se cruzam no nó: x = rua norte-sul, y = rua leste-oeste.
func meias(no: Vector2i) -> Vector2:
	return Vector2(largura_ns[no.x], largura_lo[no.y]) / 2.0


static func direita(rumo: int) -> Vector3:
	return RUMOS[(rumo + 1) % 4]


static func rumo_de(v: Vector3) -> int:
	if absf(v.x) > absf(v.z):
		return 0 if v.x > 0.0 else 2
	return 1 if v.z > 0.0 else 3


## Largura da rua percorrida ao passar pelo nó neste rumo.
func largura(no: Vector2i, rumo: int) -> float:
	return largura_lo[no.y] if rumo % 2 == 0 else largura_ns[no.x]


## Deslocamento do eixo da rua até o centro da faixa da direita.
func faixa(no: Vector2i, rumo: int) -> Vector3:
	return direita(rumo) * largura(no, rumo) / 4.0


func vizinho(no: Vector2i, rumo: int) -> Vector2i:
	var v := no + Vector2i(int(RUMOS[rumo].x), int(RUMOS[rumo].z))
	return v if v.x >= 0 and v.y >= 0 and v.x < xs.size() and v.y < zs.size() else NENHUM


func interditado(de: Vector2i, para: Vector2i) -> bool:
	if interdicoes.is_empty():
		return false
	var a := centro(de)
	var b := centro(para)
	for i: Dictionary in interdicoes.values():
		if Geometry3D.get_closest_point_to_segment(i.pos, a, b).distance_to(i.pos) < float(i.raio) + 4.0:
			return true
	return false


## Rumos possíveis ao sair do nó (sem meia-volta), evitando trechos interditados quando há escolha.
func saidas(no: Vector2i, rumo: int) -> Array[int]:
	var livres: Array[int] = []
	var todas: Array[int] = []
	for r: int in [rumo, (rumo + 1) % 4, (rumo + 3) % 4]:
		var v := vizinho(no, r)
		if v == NENHUM:
			continue
		todas.append(r)
		if not interditado(no, v):
			livres.append(r)
	return todas if livres.is_empty() else livres


## Trecho de rua mais próximo. `sentido` (opcional) obriga o rumo a concordar com a frente do veículo.
## {"de": nó atrás, "para": nó à frente, "rumo": int, "ponto": Vector3 na faixa}
func localizar(pos: Vector3, sentido: Vector3 = Vector3.ZERO, rumo_fixo: int = -1) -> Dictionary:
	var ix := 0
	for i in xs.size():
		if absf(pos.x - xs[i]) < absf(pos.x - xs[ix]):
			ix = i
	var iz := 0
	for i in zs.size():
		if absf(pos.z - zs[i]) < absf(pos.z - zs[iz]):
			iz = i
	# Distância até a beira de cada rua; dentro das duas (cruzamento), decide a frente do veículo.
	var dx := maxf(0.0, absf(pos.x - xs[ix]) - largura_ns[ix] / 2.0)
	var dz := maxf(0.0, absf(pos.z - zs[iz]) - largura_lo[iz] / 2.0)
	var eixo_x := dz < dx
	if rumo_fixo >= 0:
		eixo_x = rumo_fixo % 2 == 0
	elif dx == dz:
		eixo_x = absf(sentido.x) > absf(sentido.z)
	var idx := iz if eixo_x else ix
	var linhas := xs if eixo_x else zs
	var rumo := rumo_fixo
	if rumo < 0:
		var s := sentido.x if eixo_x else sentido.z
		var positivo := s > 0.0
		if absf(s) < 0.1:
			positivo = pos.z > zs[idx] if eixo_x else pos.x < xs[idx]
		rumo = (0 if positivo else 2) if eixo_x else (1 if positivo else 3)
	var v := pos.x if eixo_x else pos.z
	var t := 0
	while t < linhas.size() - 2 and v >= linhas[t + 1]:
		t += 1
	var a := Vector2i(t, idx) if eixo_x else Vector2i(idx, t)
	var b := Vector2i(t + 1, idx) if eixo_x else Vector2i(idx, t + 1)
	if rumo >= 2:
		var c := a
		a = b
		b = c
	var ponto := centro(a) + faixa(a, rumo)
	if eixo_x:
		ponto.x = clampf(pos.x, xs[0], xs[xs.size() - 1])
	else:
		ponto.z = clampf(pos.z, zs[0], zs[zs.size() - 1])
	return {"de": a, "para": b, "rumo": rumo, "ponto": ponto}


## Pontos para atravessar o nó, da entrada à saída, com curva suave na conversão.
func passar(no: Vector2i, rumo: int, saida: int) -> PackedVector3Array:
	var c := centro(no)
	var m := meias(no)
	var fa := faixa(no, rumo)
	var recuo := m.x if rumo % 2 == 0 else m.y
	if saida == rumo:
		return PackedVector3Array([c + fa - RUMOS[rumo] * recuo, c + fa + RUMOS[rumo] * recuo])
	var avanco := m.x if saida % 2 == 0 else m.y
	var fs := faixa(no, saida)
	var folga := 3.0 if saida == (rumo + 1) % 4 else 0.5
	var a := c + fa - RUMOS[rumo] * (recuo + folga)
	var b := c + fs + RUMOS[saida] * (avanco + folga)
	return curva(a, c + fa + fs, b)


## Curva entre duas retas que se encontram em k.
static func curva(a: Vector3, k: Vector3, b: Vector3) -> PackedVector3Array:
	var r := PackedVector3Array()
	for i in 9:
		var t := i / 8.0
		r.append(a.lerp(k, t).lerp(k.lerp(b, t), t))
	return r


## Emenda pontos preenchendo as retas a cada PASSO metros.
static func ligar(base: PackedVector3Array, novos: PackedVector3Array) -> PackedVector3Array:
	var r := base.duplicate()
	for p in novos:
		if not r.is_empty():
			var u := r[r.size() - 1]
			var d := u.distance_to(p)
			if d < 0.3:
				continue
			var n := int(d / PASSO)
			for i in range(1, n):
				r.append(u.lerp(p, float(i) / n))
		r.append(p)
	return r


## Rota pelas faixas entre dois pontos quaisquer. `sentido` = frente do veículo (evita meia-volta impossível).
## `rumo_final` >= 0 obriga a chegar por esse rumo.
func rota(de: Vector3, para: Vector3, sentido: Vector3 = Vector3.ZERO, rumo_final: int = -1) -> PackedVector3Array:
	var ini := localizar(de, sentido)
	var fins: Array[Dictionary] = [localizar(para, Vector3.ZERO, rumo_final)]
	if rumo_final < 0:
		fins.append(localizar(para, Vector3.ZERO, (int(fins[0].rumo) + 2) % 4))
	var r := PackedVector3Array([Vector3(de.x, 0, de.z)])
	for f in fins:
		if f.de == ini.de and f.rumo == ini.rumo and (f.ponto - ini.ponto).dot(RUMOS[ini.rumo]) >= 0.0:
			return ligar(r, PackedVector3Array([_adiante(ini, f), f.ponto]))
	# Menor caminho sobre (nó, rumo de chegada).
	var custo := {}
	var veio := {}
	var partida := Vector3i(ini.para.x, ini.para.y, ini.rumo)
	custo[partida] = (ini.ponto as Vector3).distance_to(centro(ini.para))
	var fila: Array = [[custo[partida], partida]]
	var fim := {}
	var ultimo := partida
	var melhor := INF
	while not fila.is_empty():
		var m := 0
		for i in range(1, fila.size()):
			if fila[i][0] < fila[m][0]:
				m = i
		var atual: Array = fila.pop_at(m)
		var e: Vector3i = atual[1]
		if atual[0] > custo[e] or atual[0] >= melhor:
			continue
		var no := Vector2i(e.x, e.y)
		for s: int in [e.z, (e.z + 1) % 4, (e.z + 3) % 4]:
			var v := vizinho(no, s)
			if v == NENHUM:
				continue
			var c: float = atual[0] + (0.0 if s == e.z else (10.0 if s == (e.z + 1) % 4 else 25.0))
			for f in fins:
				if f.de == no and f.rumo == s:
					var total: float = c + centro(no).distance_to(f.ponto)
					if total < melhor:
						melhor = total
						fim = f
						ultimo = e
			c += centro(no).distance_to(centro(v)) + (800.0 if interditado(no, v) else 0.0)
			var chave := Vector3i(v.x, v.y, s)
			if c < custo.get(chave, INF):
				custo[chave] = c
				veio[chave] = e
				fila.append([c, chave])
	if fim.is_empty():
		return ligar(r, PackedVector3Array([para]))
	var nos: Array[Vector3i] = [ultimo]
	while nos[0] != partida:
		nos.push_front(veio[nos[0]])
	r = ligar(r, PackedVector3Array([_adiante(ini, {})]))
	for i in nos.size():
		var saida: int = nos[i + 1].z if i + 1 < nos.size() else int(fim.rumo)
		r = emendar(r, passar(Vector2i(nos[i].x, nos[i].y), nos[i].z, saida), nos[i].z)
	return emendar(r, PackedVector3Array([fim.ponto]), int(fim.rumo))


## Ponto da faixa alguns metros adiante, para entrar nela em diagonal suave.
func _adiante(ini: Dictionary, f: Dictionary) -> Vector3:
	var d: Vector3 = RUMOS[ini.rumo]
	var limite: float = (centro(ini.para) - ini.ponto).dot(d) - 12.0
	if not f.is_empty():
		limite = minf(limite, (f.ponto - ini.ponto).dot(d))
	return ini.ponto + d * clampf(limite, 0.0, 9.0)


## Emenda descartando pontos que ficariam para trás no rumo (começo já dentro do cruzamento).
func emendar(base: PackedVector3Array, novos: PackedVector3Array, rumo: int) -> PackedVector3Array:
	var u := base[base.size() - 1]
	var i := 0
	while i < novos.size() - 1 and (novos[i] - u).dot(RUMOS[rumo]) < 0.0:
		i += 1
	return ligar(base, novos.slice(i))
