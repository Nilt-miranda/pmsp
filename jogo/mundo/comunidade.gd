extends RefCounted
## Morro do Sabiá: relevo e vielas do quarteirão sudeste (x e z de 128 a 232).

const Planta := preload("res://mundo/planta.gd")
const CENTRO := Vector2(180, 180)
const MEIO := 52.0
const TOPO := 9.0
const LARGURA := 2.6


## Morro em degraus suaves: sobe por igual a partir das quatro bordas e tem o alto plano.
static func altura(x: float, z: float) -> float:
	var d := maxf(absf(x - CENTRO.x), absf(z - CENTRO.y))
	return Planta.ALTURA + TOPO * smoothstep(MEIO - 2.0, 8.0, d)


## Cada viela é uma linha de pontos (x, z) ligada às outras nos cruzamentos.
static func vielas() -> Array[PackedVector2Array]:
	var linhas: Array[PackedVector2Array] = []
	var t := PackedFloat32Array([128, 137, 146, 154, 163, 171.5, 180, 188.5, 197, 206, 214, 223, 232])
	for c: float in [146.0, 180.0, 214.0]:
		var a := PackedVector2Array()
		var b := PackedVector2Array()
		for v in t:
			a.append(Vector2(c, v))
			b.append(Vector2(v, c))
		linhas.append(a)
		linhas.append(b)
	return linhas
