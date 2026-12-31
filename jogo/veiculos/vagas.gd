extends RefCounted
## Onde dá para estacionar na beira da rua: junto à guia, na mão certa, longe de esquina, faixa de pedestre,
## guia rebaixada, ponto de ônibus e local de blitz. Só geometria; quem cria o carro é veiculos.gd.

const Quadras := preload("res://mundo/quadras.gd")
const Planta := preload("res://mundo/planta.gd")
const Mobiliario := preload("res://mundo/mobiliario.gd")

const PASSO := 1.0
const DA_GUIA := 0.22 ## do pneu até o meio-fio
const DA_ESQUINA := 10.0 ## do para-choque até a rua transversal (a faixa de pedestre termina a 4,8 m)
const DA_BLITZ := 30.0
const DO_ONIBUS := 9.0
const NA_PISTA := 14.0 ## de carro andando atrás ou ao lado, para dar tempo de frear

## Trechos de guia que não se tampa: x, z e metade do comprimento.
var proibidos: Array[Vector3] = []


func _init() -> void:
	var quadras := Quadras.new()
	quadras.planejar()
	for q in Planta.quarteiroes():
		var r: Rect2 = q.rua
		for b: Dictionary in Planta.rebaixos_fixos(q) + quadras.rebaixos[q.id]:
			var p: Vector2 = {"N": Vector2(b.t, r.position.y), "S": Vector2(b.t, r.end.y), "O": Vector2(r.position.x, b.t), "L": Vector2(r.end.x, b.t)}[b.lado]
			proibidos.append(Vector3(p.x, p.y, float(b.largura) / 2.0))
	Mobiliario.new().planejar(quadras)
	for p in _pontos_de_onibus(quadras.kit):
		proibidos.append(Vector3(p.x, p.z, DO_ONIBUS))


static func _pontos_de_onibus(kit: RefCounted) -> Array[Vector3]:
	var s: Array[Vector3] = []
	for chave: String in kit._lotes:
		if chave.begins_with("ponto_onibus|"):
			for l: Array in kit._lotes[chave]:
				s.append((l[0] as Transform3D).origin)
	return s


## Vagas até `raio` de `pos`, da mais perto para a mais longe: [{"t": Transform3D, "d": distância}].
## Não olha se há carro nelas (ver livre()).
func perto(pos: Vector3, comprimento: float, largura: float, raio: float) -> Array[Dictionary]:
	var malha: RefCounted = Veiculos.malha
	var saida: Array[Dictionary] = []
	var p := Vector3(pos.x, 0, pos.z)
	for ix: int in malha.xs.size():
		for iz: int in malha.zs.size():
			var de := Vector2i(ix, iz)
			for rumo in 4:
				var para: Vector2i = malha.vizinho(de, rumo)
				if para == malha.NENHUM or not _tem_calcada(malha, de, rumo) or malha.interditado(de, para):
					continue
				var d: Vector3 = malha.RUMOS[rumo]
				var lado: Vector3 = malha.direita(rumo)
				var a: Vector3 = malha.centro(de)
				var fim: float = a.distance_to(malha.centro(para))
				var meia: float = malha.largura(de, rumo) / 2.0
				var linha := a + lado * (meia - largura / 2.0 - DA_GUIA)
				if absf((p - linha).dot(lado)) > raio:
					continue
				# Metade da rua transversal em cada ponta (é a mesma ideia de largura, no outro sentido).
				var t: float = malha.largura(de, rumo + 1) / 2.0 + DA_ESQUINA + comprimento / 2.0
				var ate: float = fim - malha.largura(para, rumo + 1) / 2.0 - DA_ESQUINA - comprimento / 2.0
				var no_eixo := (p - linha).dot(d)
				t = maxf(t, t + ceilf((no_eixo - raio - t) / PASSO) * PASSO)
				while t <= minf(ate, no_eixo + raio):
					var c := linha + d * t
					if c.distance_to(p) <= raio and _permitida(c, c + lado * (largura / 2.0 + DA_GUIA), comprimento):
						saida.append({"t": Transform3D(Basis.looking_at(d), Vector3(c.x, 0.05, c.z)), "d": c.distance_to(p)})
					t += PASSO
	saida.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return x.d < y.d)
	return saida


## A calçada do lado de fora do anel não tem guia rebaixada nem quarteirão planejado: ali não se estaciona.
func _tem_calcada(malha: RefCounted, no: Vector2i, rumo: int) -> bool:
	return malha.vizinho(no, (rumo + 1) % 4) != malha.NENHUM


func _permitida(centro: Vector3, guia: Vector3, comprimento: float) -> bool:
	for b in proibidos:
		if Vector2(b.x - guia.x, b.y - guia.z).length() < b.z + comprimento / 2.0 + 0.6:
			return false
	for b: Dictionary in Dados.mapa().blitz:
		if Dados.vetor(b.pos).distance_to(centro) < DA_BLITZ:
			return false
	return true


## Ninguém em cima, e ninguém chegando tão perto que não dê para frear.
func livre(t: Transform3D, comprimento: float, largura: float) -> bool:
	var inv := t.affine_inverse()
	for o: Node3D in Veiculos.lista():
		var l := inv * o.global_position
		var de_lado := absf(t.basis.z.dot(o.frente())) < 0.7
		var meio: float = (o.largura if de_lado else o.comprimento) / 2.0
		var largo: float = (o.comprimento if de_lado else o.largura) / 2.0
		var folga := 0.9 if o.linear_velocity.length_squared() < 1.0 else NA_PISTA
		if absf(l.y) < 3.0 and absf(l.x) < largura / 2.0 + largo + 0.3 and absf(l.z) < comprimento / 2.0 + meio + folga:
			return false
	for q: Node3D in Veiculos.pessoas_a_pe():
		var l := inv * q.global_position
		if absf(l.y) < 3.0 and absf(l.x) < largura / 2.0 + 0.5 and absf(l.z) < comprimento / 2.0 + 0.8:
			return false
	return true
