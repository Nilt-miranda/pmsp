extends Node
## CONTRATO do agente `mundo` (cidade externa) — interiores são do agente `interiores`.

const Planta := preload("res://mundo/planta.gd")
const Sinais := preload("res://mundo/sinais.gd")
const Pedestres := preload("res://mundo/pedestres.gd")
const Comunidade := preload("res://mundo/comunidade.gd")
const Lugares := preload("res://mundo/lugares.gd")

var interior_atual := ""
var bairro_atual := ""
var _retorno := Transform3D.IDENTITY
var _malha: Pedestres
var _tempo_sinais := 0.0
var _espera := 0.0


func _physics_process(delta: float) -> void:
	_tempo_sinais += delta
	_espera -= delta
	if _espera > 0.0:
		return
	_espera = 0.4
	if em_interior() or not is_instance_valid(Jogo.jogador) or Jogo.estado != Jogo.Estado.JOGANDO:
		return
	var b := bairro_em(Jogo.jogador.global_position)
	if b != "" and b != bairro_atual:
		bairro_atual = b
		Eventos.bairro_mudou.emit(b)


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
	for q in Planta.quarteiroes():
		var r: Rect2 = (q.rua as Rect2).grow(-Planta.LIVRE)
		var p := Vector2(clampf(pos.x, r.position.x, r.end.x), clampf(pos.z, r.position.y, r.end.y))
		var beiras := [Vector2(r.position.x, p.y), Vector2(r.end.x, p.y), Vector2(p.x, r.position.y), Vector2(p.x, r.end.y)]
		for b: Vector2 in beiras:
			var d := b.distance_to(Vector2(pos.x, pos.z))
			if d < dist:
				dist = d
				melhor = Vector3(b.x, Planta.ALTURA, b.y)
	return melhor


func calcada_aleatoria(bairro: String = "") -> Vector3:
	var b: Dictionary = Dados.mapa().bairros.get(bairro, {"x": [-240, 240], "z": [-240, 240]})
	return calcada_perto(Vector3(randf_range(b.x[0] + 14, b.x[1] - 14), 0, randf_range(b.z[0] + 14, b.z[1] - 14)))


## Malha de pedestres: {"pontos": PackedVector3Array, "ligacoes": Array[PackedInt32Array],
## "travessia": {"a_b" com a < b: true} nos trechos que cruzam a rua pela faixa}. Não alterar o que volta.
func malha_pedestres() -> Dictionary:
	_garantir_malha()
	return {"pontos": _malha.pontos, "ligacoes": _malha.ligacoes, "travessia": _malha.travessia}


## Caminho a pé por calçadas, faixas, praça e vielas até perto de `para` (que é o último ponto).
func rota_a_pe(de: Vector3, para: Vector3) -> PackedVector3Array:
	_garantir_malha()
	return _malha.rota(de, para)


## Vagas de dentro do terreno, no piso, com -Z para a frente do carro: 14 no estacionamento, 4 no posto (ao lado das
## bombas), [] nos outros.
func vagas_do_lugar(id: String) -> Array[Transform3D]:
	return Lugares.vagas(id)


## Posições no piso. posto: caixa, bomba_1, bomba_2, entrada, saida; estacionamento: guarita, entrada;
## quadra: centro, gol_a, gol_b, arquibancada, portao; farmacia: porta. {} nos outros. Entrada e saída ficam na guia.
func pontos_do_lugar(id: String) -> Dictionary:
	return Lugares.pontos(id)


func _garantir_malha() -> void:
	if _malha == null:
		_malha = Pedestres.new()
		_malha.montar()


## Altura do piso (sem contar objetos): rua 0, calçada 0,15, morro da comunidade.
func altura_piso(pos: Vector3) -> float:
	for q in Planta.quarteiroes():
		if (q.rua as Rect2).has_point(Vector2(pos.x, pos.z)):
			if q.comunidade and (q.lote as Rect2).has_point(Vector2(pos.x, pos.z)):
				return Comunidade.altura(pos.x, pos.z)
			return 0.0 if q.id == "21" and Planta.patio().has_point(Vector2(pos.x, pos.z)) else Planta.ALTURA
	return Planta.ALTURA if maxf(absf(pos.x), absf(pos.z)) > 245.0 else 0.0


## "asfalto", "calcada" ou "grama" sob uma posição da rua (o corpo do gramado também traz o metadado "chao").
func tipo_piso(pos: Vector3) -> String:
	if Jogo.principal != null and Jogo.principal.is_inside_tree():
		var raio := PhysicsRayQueryParameters3D.create(pos + Vector3.UP * 0.5, pos + Vector3.DOWN, 1)
		var r: Dictionary = Jogo.principal.get_world_3d().direct_space_state.intersect_ray(raio)
		if not r.is_empty() and r.collider.get_meta("chao", "") == "grama":
			return "grama"
	return "calcada" if altura_piso(pos) > 0.0 else "asfalto"


## Semáforo do cruzamento (índices x, z de 0 a 4 das ruas do mapa) para quem anda na rua norte-sul ou leste-oeste:
## "verde", "amarelo", "vermelho" ou "" quando não há semáforo.
func sinal(cruz: Vector2i, norte_sul: bool) -> String:
	return Sinais.estado(cruz, norte_sul, _tempo_sinais)


func sinal_aberto(cruz: Vector2i, norte_sul: bool) -> bool:
	return sinal(cruz, norte_sul) in ["verde", ""]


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
	bairro_atual = ""


func exportar() -> Dictionary:
	return {"interior": interior_atual}


func importar(d: Dictionary) -> void:
	interior_atual = d.get("interior", "")
