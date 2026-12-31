extends RefCounted
## Escolhe com o que o jogador interage (E) e quem ele aborda (F).

const ALCANCE := 1.7
const ALCANCE_NOME := 2.0
const ALCANCE_PESSOA := 14.0
const ALCANCE_VEICULO := 22.0

var _bola := SphereShape3D.new()


## Melhor nó do grupo "interativo": perto do peito e na direção do olhar.
func procurar(j: CharacterBody3D, cam: Camera3D, frente_corpo: Vector3) -> Node3D:
	var peito := j.global_position + Vector3.UP * 1.05
	var espaco := j.get_world_3d().direct_space_state
	var perto := {} # nó -> ponto mais próximo
	_bola.radius = ALCANCE
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _bola
	q.transform.origin = peito
	q.collision_mask = 1 << 4
	q.collide_with_areas = true
	q.exclude = [j.get_rid()]
	for r in espaco.intersect_shape(q, 24):
		var n := _interativo_de(r.collider)
		if n:
			perto[n] = true
	for n in j.get_tree().get_nodes_in_group("interativo"):
		if n is Node3D and n.is_inside_tree() and n.global_position.distance_to(peito) < ALCANCE_NOME:
			perto[n] = true
	# O que está bem no centro da visão ganha.
	var na_mira: Node3D = null
	var rq := PhysicsRayQueryParameters3D.create(cam.global_position, cam.global_position - cam.global_basis.z * 6.0, (1 << 4) | 1, [j.get_rid()])
	rq.collide_with_areas = true
	var visto := espaco.intersect_ray(rq)
	if visto and peito.distance_to(visto.position) < ALCANCE_NOME + 0.3:
		na_mira = _interativo_de(visto.collider)
		if na_mira:
			perto[na_mira] = true
	var olhar := -cam.global_basis.z
	olhar.y = 0.0
	olhar = olhar.normalized()
	var melhor: Node3D = null
	var nota := INF
	for n: Node3D in perto:
		if not n.is_visible_in_tree() or not n.has_method("interagir") or (n.has_method("pode_interagir") and not n.pode_interagir(j)):
			continue
		var d := n.global_position - peito
		d.y *= 0.5
		var plano := Vector3(d.x, 0, d.z)
		var longe := d.length()
		var angulo := 0.0
		if plano.length() > 0.45:
			angulo = minf(plano.angle_to(olhar), plano.angle_to(frente_corpo) + 0.25)
			if angulo > 1.35:
				continue
		if n != na_mira and _tapado(espaco, peito, n, j):
			continue
		var v := longe + angulo * 0.9 - (0.8 if n == na_mira else 0.0)
		if v < nota:
			nota = v
			melhor = n
	return melhor


func _interativo_de(n: Node) -> Node3D:
	while n:
		if n.is_in_group("interativo"):
			return n as Node3D
		n = n.get_parent()
	return null


## Parede entre o peito e o objeto (balcão e móvel do próprio objeto não contam).
func _tapado(espaco: PhysicsDirectSpaceState3D, de: Vector3, n: Node3D, j: CharacterBody3D) -> bool:
	var alvo := n.global_position
	alvo.y = maxf(alvo.y, de.y)
	var r := espaco.intersect_ray(PhysicsRayQueryParameters3D.create(de, alvo, 1, [j.get_rid()]))
	return not r.is_empty() and (r.position as Vector3).distance_to(alvo) > 0.7 and not n.is_ancestor_of(r.collider) and not (r.collider as Node).is_ancestor_of(n)


## Pessoa ou veículo na mira: primeiro o raio da câmera, depois um cone estreito.
func alvo_abordagem(j: CharacterBody3D, cam: Camera3D, dentro_de: Node3D) -> Node3D:
	var origem := cam.global_position
	var dir := -cam.global_basis.z
	var fora: Array[RID] = [j.get_rid()]
	if dentro_de is CollisionObject3D:
		fora.append((dentro_de as CollisionObject3D).get_rid())
	var espaco := j.get_world_3d().direct_space_state
	var r := espaco.intersect_ray(PhysicsRayQueryParameters3D.create(origem, origem + dir * (ALCANCE_VEICULO + 8.0), 0b1101, fora))
	if r:
		var n := _abordavel(r.collider)
		if n and _no_alcance(j, n):
			return n
	var melhor: Node3D = null
	var nota := INF
	for grupo: String in ["npc", "veiculo"]:
		var folga := 0.16 if grupo == "npc" else 0.22
		for n in j.get_tree().get_nodes_in_group(grupo):
			if n == dentro_de or not n is Node3D or not n.is_visible_in_tree() or not _no_alcance(j, n):
				continue
			var ponto: Vector3 = n.global_position + Vector3.UP * 1.0
			var ang := dir.angle_to(ponto - origem)
			var dist := origem.distance_to(ponto)
			if ang > folga + 0.6 / maxf(dist, 1.0):
				continue
			if espaco.intersect_ray(PhysicsRayQueryParameters3D.create(origem, ponto, 1, fora)):
				continue
			var v := ang * 12.0 + dist * 0.2
			if v < nota:
				nota = v
				melhor = n
	return melhor


func _abordavel(n: Node) -> Node3D:
	while n:
		if n.is_in_group("npc") or n.is_in_group("veiculo"):
			return n as Node3D
		n = n.get_parent()
	return null


func _no_alcance(j: Node3D, n: Node3D) -> bool:
	return j.global_position.distance_to(n.global_position) <= (ALCANCE_VEICULO if n.is_in_group("veiculo") else ALCANCE_PESSOA)
