extends RefCounted
## O que fica plantado na calçada (lixeira, saco, poste, árvore, orelhão, ponto de ônibus...), em retângulos vistos de cima.
## Só geometria, lida da mesma planta que monta a rua. Serve para ninguém parar em cima de uma lixeira ou atrás dela.

const Quadras := preload("res://mundo/quadras.gd")
const Mobiliario := preload("res://mundo/mobiliario.gd")
## De pé fininho: só o tronco conta, não a copa nem o braço da luminária.
const HASTES := ["poste", "poste_praca", "poste_placa", "semaforo", "pare", "arvore_a", "arvore_b", "palmeira"]
const LARGOS := ["lixeira", "saco_lixo", "orelhao", "ponto_onibus", "banco_praca", "banca"]
const HASTE := 0.2 ## meia largura do tronco
const CORPO := 0.3 ## meia largura de uma pessoa

var lista: Array[Dictionary] = [] ## {"peca", "c": Vector2 centro, "x": Vector2 eixo da largura, "m": Vector2 metade do tamanho}


func _init() -> void:
	var quadras := Quadras.new()
	quadras.planejar()
	Mobiliario.new().planejar(quadras)
	for chave: String in quadras.kit._lotes:
		var peca := chave.get_slice("|", 0)
		if peca not in HASTES and peca not in LARGOS:
			continue
		var m: Dictionary = quadras.kit.medidas[peca]
		for l: Array in quadras.kit._lotes[chave]:
			var t: Transform3D = l[0]
			var x := Vector2(t.basis.x.x, t.basis.x.z).normalized()
			var o := t.origin
			var meia := Vector2(HASTE, HASTE)
			if peca in LARGOS:
				o = t * Vector3(0, 0, -float(m.p) / 2.0)
				meia = Vector2(float(m.l) / 2.0, maxf(float(m.p) / 2.0, 0.25))
			lista.append({"peca": peca, "c": Vector2(o.x, o.z), "x": x, "m": meia})


static func do_veiculo(v: Node3D) -> Dictionary:
	var b := v.global_basis.x
	return {"peca": "veiculo", "c": Vector2(v.global_position.x, v.global_position.z), "x": Vector2(b.x, b.z).normalized(), "m": Vector2(v.largura, v.comprimento) / 2.0}


func perto(pos: Vector3, raio: float) -> Array[Dictionary]:
	var p := Vector2(pos.x, pos.z)
	return lista.filter(func(e: Dictionary) -> bool: return p.distance_squared_to(e.c) < raio * raio)


## Distância da pessoa até a beira do estorvo mais próximo.
static func folga(estorvos: Array[Dictionary], pos: Vector3) -> float:
	var menor := INF
	for e in estorvos:
		menor = minf(menor, (_local(e, pos).abs() - (e.m as Vector2)).max(Vector2.ZERO).length())
	return menor


## Algum deles fica na linha entre os dois pontos? `gordura` alarga o estorvo.
static func na_linha(estorvos: Array[Dictionary], de: Vector3, para: Vector3, gordura: float = CORPO) -> bool:
	var de2 := Vector2(de.x, de.z)
	var para2 := Vector2(para.x, para.z)
	for e in estorvos:
		var meia: Vector2 = e.m + Vector2.ONE * gordura
		if Geometry2D.get_closest_point_to_segment(e.c, de2, para2).distance_squared_to(e.c) > meia.length_squared():
			continue
		var a := _local(e, de)
		var b := _local(e, para)
		var r := Rect2(-meia, meia * 2.0)
		if r.has_point(a) or r.has_point(b):
			return true
		var cantos := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
		for i in 4:
			if Geometry2D.segment_intersects_segment(a, b, cantos[i], cantos[(i + 1) % 4]) != null:
				return true
	return false


static func _local(e: Dictionary, pos: Vector3) -> Vector2:
	var d := Vector2(pos.x, pos.z) - (e.c as Vector2)
	var x: Vector2 = e.x
	return Vector2(d.dot(x), d.dot(x.orthogonal()))
