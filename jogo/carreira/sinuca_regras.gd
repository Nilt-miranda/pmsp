extends RefCounted
## Mesa de sinuca simples, sem tela: bolas, tabela, caçapa, vez e uma mira de adversário. Unidade: mesa de 100 × 50.
## Regra da casa: sete bolas, quem matar quatro primeiro ganha. Matou, continua. Branca na caçapa passa a vez.

signal bateu(forca: float) ## bola com bola, para o som
signal caiu(numero: int)

const LARGURA := 100.0
const ALTURA := 50.0
const RAIO := 1.5
const BOCA := 2.9
const ATRITO := 17.0
const FORCA_MAXIMA := 125.0
const PASSO := 1.0 / 240.0
const CACAPAS: Array[Vector2] = [Vector2(0, 0), Vector2(50, -0.8), Vector2(100, 0), Vector2(0, 50), Vector2(50, 50.8), Vector2(100, 50)]
const MARCA := Vector2(25, 25)
const PARA_GANHAR := 4

## Índice 0 = branca. {p: Vector2, v: Vector2, n: número, fora: bool}
var bolas: Array[Dictionary] = []
var vez := 0 ## 0 = jogador, 1 = adversário
var placar := [0, 0]
var vencedor := -1
var _matou := false
var _falta := false
var _resto := 0.0


func _init() -> void:
	bolas.append({"p": MARCA, "v": Vector2.ZERO, "n": 0, "fora": false})
	var n := 1
	for coluna in 3:
		for linha in coluna + 1:
			bolas.append({"p": Vector2(70 + coluna * RAIO * 1.85, 25 + (linha - coluna / 2.0) * RAIO * 2.15), "v": Vector2.ZERO, "n": n, "fora": false})
			n += 1
	bolas.append({"p": Vector2(70 + 3 * RAIO * 1.85, 25), "v": Vector2.ZERO, "n": n, "fora": false})


func parado() -> bool:
	return bolas.all(func(b: Dictionary) -> bool: return b.fora or b.v == Vector2.ZERO)


func tacar(direcao: Vector2, forca: float) -> void:
	if not parado() or vencedor >= 0 or direcao.is_zero_approx():
		return
	_matou = false
	_falta = false
	bolas[0].v = direcao.normalized() * clampf(forca, 0.05, 1.0) * FORCA_MAXIMA


## Devolve verdadeiro no instante em que as bolas param e a vez se resolve.
func andar(delta: float) -> bool:
	if parado() or vencedor >= 0:
		return false
	_resto += delta
	while _resto >= PASSO:
		_resto -= PASSO
		_passo()
		if parado():
			_resolver()
			return true
	return false


func _passo() -> void:
	for b in bolas:
		if b.fora:
			continue
		var rapidez: float = b.v.length()
		b.v = Vector2.ZERO if rapidez <= ATRITO * PASSO else b.v * (1.0 - ATRITO * PASSO / rapidez)
		b.p += b.v * PASSO
		if CACAPAS.any(func(c: Vector2) -> bool: return b.p.distance_to(c) < BOCA):
			_encacapar(b)
			continue
		if b.p.x < RAIO or b.p.x > LARGURA - RAIO:
			b.v.x = absf(b.v.x) * 0.82 * (1.0 if b.p.x < RAIO else -1.0)
			b.p.x = clampf(b.p.x, RAIO, LARGURA - RAIO)
		if b.p.y < RAIO or b.p.y > ALTURA - RAIO:
			b.v.y = absf(b.v.y) * 0.82 * (1.0 if b.p.y < RAIO else -1.0)
			b.p.y = clampf(b.p.y, RAIO, ALTURA - RAIO)
	for i in bolas.size():
		for k in range(i + 1, bolas.size()):
			_chocar(bolas[i], bolas[k])


func _chocar(a: Dictionary, b: Dictionary) -> void:
	if a.fora or b.fora:
		return
	var d: Vector2 = b.p - a.p
	var dist := d.length()
	if dist >= RAIO * 2.0 or dist < 0.0001:
		return
	var n := d / dist
	var sobra := (RAIO * 2.0 - dist) / 2.0
	a.p -= n * sobra
	b.p += n * sobra
	var impulso: float = (a.v - b.v).dot(n)
	if impulso <= 0.0:
		return
	a.v -= n * impulso * 0.97
	b.v += n * impulso * 0.97
	if impulso > 1.5:
		bateu.emit(clampf(impulso / 70.0, 0.05, 1.0))


func _encacapar(b: Dictionary) -> void:
	b.fora = true
	b.v = Vector2.ZERO
	caiu.emit(b.n)
	if b.n == 0:
		_falta = true
	else:
		_matou = true
		placar[vez] += 1


func _resolver() -> void:
	if placar[vez] >= PARA_GANHAR:
		vencedor = vez
		return
	if _falta:
		bolas[0].fora = false
		bolas[0].p = _lugar_livre()
	if _falta or not _matou:
		vez = 1 - vez


func _lugar_livre() -> Vector2:
	for x in range(0, 40, 4):
		for y in [0, 4, -4, 8, -8, 12, -12]:
			var p := MARCA + Vector2(x, y)
			if bolas.all(func(b: Dictionary) -> bool: return b.fora or b.p.distance_to(p) > RAIO * 2.2):
				return p
	return MARCA


## Tacada do adversário: escolhe a bola mais fácil e erra conforme a habilidade (0 a 1).
func mirar(habilidade: float) -> Dictionary:
	var branca: Vector2 = bolas[0].p
	var melhor := {"direcao": Vector2.RIGHT.rotated(randf() * TAU), "forca": 0.6}
	var nota := -1.0
	for b in bolas.slice(1):
		if b.fora:
			continue
		for c in CACAPAS:
			var rumo: Vector2 = (c - b.p).normalized()
			var contato: Vector2 = b.p - rumo * RAIO * 2.0
			var corte := (contato - branca).normalized().dot(rumo)
			if corte < 0.2 or not _livre(branca, contato, b) or not _livre(b.p, c, b):
				continue
			var n: float = corte / (1.0 + (contato.distance_to(branca) + c.distance_to(b.p)) / 60.0)
			if n > nota:
				nota = n
				melhor = {"direcao": (contato - branca).normalized(), "forca": clampf((contato.distance_to(branca) + c.distance_to(b.p) / corte) / 95.0 + 0.22, 0.25, 0.95)}
	melhor.direcao = melhor.direcao.rotated(randfn(0.0, lerpf(0.05, 0.008, habilidade)))
	return melhor


func _livre(de: Vector2, ate: Vector2, menos: Dictionary) -> bool:
	for b in bolas.slice(1):
		if b.fora or b.n == menos.n:
			continue
		if Geometry2D.get_closest_point_to_segment(b.p, de, ate).distance_to(b.p) < RAIO * 1.95:
			return false
	return true


## Linha da mira: até onde a branca vai antes de tocar em algo. {"fim": Vector2, "alvo": Vector2 (rumo da bola tocada) ou null}
func previsao(direcao: Vector2) -> Dictionary:
	var p: Vector2 = bolas[0].p
	var d := direcao.normalized()
	for i in 400:
		p += d * 0.35
		for b in bolas.slice(1):
			if not b.fora and b.p.distance_to(p) <= RAIO * 2.0:
				return {"fim": p, "alvo": (b.p - p).normalized(), "bola": b.p}
		if p.x < RAIO or p.x > LARGURA - RAIO or p.y < RAIO or p.y > ALTURA - RAIO:
			break
	return {"fim": p, "alvo": null, "bola": p}
