extends Node
## CONTRATO do agente `mundo` (cidade externa) — interiores são do agente `interiores`.

var interior_atual := ""
var bairro_atual := ""
var _retorno := Transform3D.IDENTITY


## Id do bairro numa posição ("" fora do mapa).
func bairro_em(pos: Vector3) -> String:
	var bs: Dictionary = Dados.mapa().bairros
	for id in bs:
		var b: Dictionary = bs[id]
		if pos.x >= b.x[0] and pos.x < b.x[1] and pos.z >= b.z[0] and pos.z < b.z[1]:
			return id
	return ""


## "Rua X com Rua Y" ou "Rua X, altura do nº N" — usado como QTH pelo COPOM.
func endereco_em(pos: Vector3) -> String:
	var ns: Array = Dados.mapa().ruas.norte_sul.duplicate()
	var lo: Array = Dados.mapa().ruas.leste_oeste.duplicate()
	ns.sort_custom(func(a, b): return absf(a.x - pos.x) < absf(b.x - pos.x))
	lo.sort_custom(func(a, b): return absf(a.z - pos.z) < absf(b.z - pos.z))
	var dx := absf(ns[0].x - pos.x)
	var dz := absf(lo[0].z - pos.z)
	if dx < 18.0 and dz < 18.0:
		return "%s com %s" % [ns[0].nome, lo[0].nome]
	if dx < dz:
		return "%s, nº %d" % [ns[0].nome, int(absf(pos.z + 250.0)) + 10]
	return "%s, nº %d" % [lo[0].nome, int(absf(pos.x + 250.0)) + 10]


## Ponto de calçada mais próximo (y = altura da calçada).
func calcada_perto(pos: Vector3) -> Vector3:
	var melhor := pos
	var dist := INF
	for r in Dados.mapa().ruas.norte_sul:
		for lado in [-1.0, 1.0]:
			var c := Vector3(r.x + lado * (r.largura / 2.0 + 1.5), 0.15, clampf(pos.z, -248, 248))
			if c.distance_to(pos) < dist:
				dist = c.distance_to(pos)
				melhor = c
	for r in Dados.mapa().ruas.leste_oeste:
		for lado in [-1.0, 1.0]:
			var c := Vector3(clampf(pos.x, -248, 248), 0.15, r.z + lado * (r.largura / 2.0 + 1.5))
			if c.distance_to(pos) < dist:
				dist = c.distance_to(pos)
				melhor = c
	return melhor


func calcada_aleatoria(bairro: String = "") -> Vector3:
	var b: Dictionary = Dados.mapa().bairros.get(bairro, {"x": [-240, 240], "z": [-240, 240]})
	return calcada_perto(Vector3(randf_range(b.x[0] + 14, b.x[1] - 14), 0, randf_range(b.z[0] + 14, b.z[1] - 14)))


func em_interior() -> bool:
	return interior_atual != ""


## Troca para res://interiores/<id>.tscn, posicionado em y = -500. O exterior fica oculto e congelado.
func entrar_interior(id: String) -> void:
	var p := Jogo.principal
	if p == null or interior_atual == id:
		return
	if interior_atual == "":
		_retorno = Jogo.jogador.global_transform
	for f in p.interior.get_children():
		f.queue_free()
	var cena: Node3D = load("res://interiores/%s.tscn" % id).instantiate()
	p.interior.add_child(cena)
	p.ativar_exterior(false)
	var entrada: Node3D = cena.get_node("Entrada")
	Jogo.jogador.teleportar(entrada.global_transform)
	interior_atual = id
	Eventos.interior_entrou.emit(id)


func sair_interior() -> void:
	if interior_atual == "":
		return
	var id := interior_atual
	var l := Dados.lugar(id)
	var frente := Dados.vetor(l.frente)
	var destino := Transform3D(Basis.looking_at(frente), Dados.vetor(l.porta) + frente * 1.2)
	for f in Jogo.principal.interior.get_children():
		f.queue_free()
	interior_atual = ""
	Jogo.principal.ativar_exterior(true)
	Jogo.jogador.teleportar(destino)
	Eventos.interior_saiu.emit(id)


func novo_jogo() -> void:
	interior_atual = ""


func exportar() -> Dictionary:
	return {"interior": interior_atual}


func importar(d: Dictionary) -> void:
	interior_atual = d.get("interior", "")
