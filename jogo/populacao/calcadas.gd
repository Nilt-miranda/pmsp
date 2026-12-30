extends RefCounted
## Malha por onde os pedestres andam, feita a partir de Mundo.malha_pedestres().

var pontos := PackedVector3Array()
var ligacoes: Array = []
var travessia := {}
var _busca := AStar3D.new()


func _init() -> void:
	var m: Dictionary = Mundo.malha_pedestres()
	pontos = m.pontos
	ligacoes = m.ligacoes
	travessia = m.travessia
	for i in pontos.size():
		_busca.add_point(i, pontos[i])


func mais_perto(pos: Vector3) -> int:
	return _busca.get_closest_point(pos)


func e_travessia(a: int, b: int) -> bool:
	return travessia.has("%d_%d" % [mini(a, b), maxi(a, b)])


## Próximo ponto de quem passeia: prefere seguir em frente e quase nunca volta.
func proximo(atual: int, anterior: int) -> int:
	var viz: PackedInt32Array = ligacoes[atual]
	if viz.is_empty():
		return atual
	var frente := (pontos[atual] - pontos[anterior]).normalized() if anterior >= 0 else Vector3.ZERO
	var pesos := PackedFloat32Array()
	var total := 0.0
	for v in viz:
		var p := 0.04 if v == anterior else 0.35 + maxf(0.0, frente.dot((pontos[v] - pontos[atual]).normalized()))
		pesos.append(p)
		total += p
	var r := randf() * total
	for i in viz.size():
		r -= pesos[i]
		if r <= 0.0:
			return viz[i]
	return viz[viz.size() - 1]


## Afasta-se da ameaça trecho a trecho, com um pouco de acaso para não ser previsível.
func fuga(de: Vector3, ameaca: Vector3, trechos: int = 7) -> PackedVector3Array:
	var atual := mais_perto(de)
	# Não começar indo ao encontro de quem persegue.
	if (pontos[atual] - de).dot(ameaca - de) > 0.0:
		for v in ligacoes[atual]:
			if (pontos[v] - de).dot(ameaca - de) < 0.0:
				atual = v
				break
	var r := PackedVector3Array([pontos[atual]])
	var visto := {atual: true}
	for i in trechos:
		var melhor := -1
		var nota := -INF
		for v in ligacoes[atual]:
			if visto.has(v):
				continue
			var n := pontos[v].distance_to(ameaca) + randf() * 7.0
			if n > nota:
				nota = n
				melhor = v
		if melhor < 0:
			break
		visto[melhor] = true
		atual = melhor
		r.append(pontos[atual])
	return r
