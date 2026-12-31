extends "res://testes/caso.gd"
## Controle, degrau, parede, câmera, interação, gestos, roupa, veículo e save do jogador, numa pista de provas própria.

const Animacoes := preload("res://jogador/animacoes.gd")
const Interativo := preload("res://comum/componentes/interativo.gd")

var j: CharacterBody3D
var _teclas: Array[String] = []


## Pista em y = 300: chão, guia de 0,15 em z = -4, degraus de 0,18 em x = 8, rampa em x = -8, parede em z = 6.
func _pista() -> void:
	for t: String in ["mover_frente", "mover_tras", "mover_esquerda", "mover_direita", "correr", "pular"]:
		Input.action_release(t)
	await iniciar_partida()
	Mundo.sair_interior()
	j = Jogo.jogador
	var p := Node3D.new()
	add_child(p)
	p.global_position.y = 300.0
	_bloco(p, Vector3(0, -0.5, 0), Vector3(40, 1, 40))
	_bloco(p, Vector3(0, 0.075, -9), Vector3(6, 0.15, 10))
	for i in 5:
		_bloco(p, Vector3(8, 0.09 * (i + 1), -4.0 - 0.3 * i), Vector3(3, 0.18 * (i + 1), 0.3))
	var rampa := _bloco(p, Vector3(-8, 0, -5), Vector3(3, 0.4, 8))
	rampa.rotation.x = deg_to_rad(20)
	_bloco(p, Vector3(0, 1.5, 6), Vector3(10, 3, 0.3))
	await _em(Vector3.ZERO)


func _bloco(pai: Node3D, pos: Vector3, tam: Vector3) -> StaticBody3D:
	var b := StaticBody3D.new()
	var c := CollisionShape3D.new()
	c.shape = BoxShape3D.new()
	c.shape.size = tam
	b.add_child(c)
	# Posição antes de entrar na cena: senão o bloco existe por um instante no lugar errado e empurra o jogador.
	b.position = pos
	pai.add_child(b)
	return b


func _em(pos: Vector3, giro: float = 0.0) -> void:
	_soltar()
	j.teleportar(Transform3D(Basis(Vector3.UP, giro), pos + Vector3(0, 300.02, 0)))
	await quadros(8)


func _segurar(teclas: Array[String]) -> void:
	_soltar()
	for t in teclas:
		Input.action_press(t)
	_teclas = teclas


func _soltar() -> void:
	for t in _teclas:
		Input.action_release(t)
	_teclas = []


func _apertar(acao: String) -> void:
	var ev := InputEventAction.new()
	ev.action = acao
	ev.pressed = true
	j._unhandled_input(ev)


func _rapidez() -> float:
	return Vector2(j.velocity.x, j.velocity.z).length()


func teste_andar_e_correr() -> void:
	await _pista()
	_segurar(["mover_frente"])
	await quadros(6)
	conferir(_rapidez() < 1.5, "arranca com peso, veio %.2f" % _rapidez())
	await quadros(40)
	conferir(absf(_rapidez() - 1.6) < 0.05, "anda a 1,6 m/s, veio %.2f" % _rapidez())
	conferir(j.global_position.z < -0.5, "foi para a frente (-Z)")
	await _em(Vector3(12, 0, 16))
	Vida.energia = 80.0
	var f: float = j.folego
	_segurar(["mover_frente", "correr"])
	await quadros(100)
	conferir(_rapidez() > 4.2, "corre, veio %.2f" % _rapidez())
	conferir(j.folego < f, "correr gasta fôlego")
	_soltar()
	await quadros(50)
	conferir(_rapidez() < 0.05, "para, veio %.2f" % _rapidez())


func teste_folego_acaba() -> void:
	await _pista()
	await _em(Vector3(12, 0, 18))
	j.folego = 0.02
	_segurar(["mover_frente", "correr"])
	await quadros(120)
	conferir(_rapidez() < 3.4, "sem fôlego só trota, veio %.2f" % _rapidez())
	_soltar()


func teste_toque_no_shift_troca_o_passo() -> void:
	await _pista()
	await _em(Vector3(12, 0, 16))
	Input.action_press("correr")
	await quadros(5)
	Input.action_release("correr")
	_segurar(["mover_frente"])
	await quadros(60)
	conferir(absf(_rapidez() - 3.2) < 0.1, "trota a 3,2, veio %.2f" % _rapidez())
	_soltar()


func teste_guia_e_degraus() -> void:
	await _pista()
	await _em(Vector3(0, 0, -2))
	_segurar(["mover_frente"])
	var parou := 0
	for i in 150:
		await quadros(1)
		if i > 20 and _rapidez() < 0.6:
			parou += 1
	conferir(j.global_position.z < -5.0, "passou da guia, z=%.2f" % j.global_position.z)
	conferir(absf(j.global_position.y - 300.15) < 0.04, "em cima da calçada, y=%.3f" % (j.global_position.y - 300.0))
	conferir(parou < 6, "não travou na guia (%d quadros lento)" % parou)
	await _em(Vector3(8, 0, -2.5))
	_segurar(["mover_frente"])
	await quadros(100)
	conferir(j.global_position.y > 300.5, "subiu os degraus, y=%.2f" % (j.global_position.y - 300.0))


func teste_rampa_nao_escorrega() -> void:
	await _pista()
	await _em(Vector3(-8, 1.0, -4))
	await quadros(60)
	var a := j.global_position
	await quadros(120)
	conferir(a.distance_to(j.global_position) < 0.02, "escorregou %.3f" % a.distance_to(j.global_position))


func teste_pular_e_agachar() -> void:
	await _pista()
	conferir(await ate(func() -> bool: return j.is_on_floor(), 2.0), "começa no chão")
	Input.action_press("pular")
	var alto := 0.0
	for i in 75:
		await quadros(1)
		if i == 2:
			Input.action_release("pular")
		alto = maxf(alto, j.global_position.y - 300.0)
	conferir(alto > 0.5 and alto < 1.2, "altura do pulo %.2f" % alto)
	conferir(j.is_on_floor(), "voltou ao chão")
	_apertar("agachar")
	await quadros(30)
	conferir(j.agachado, "agachou")
	var teto := StaticBody3D.new()
	var c := CollisionShape3D.new()
	c.shape = BoxShape3D.new()
	c.shape.size = Vector3(2, 0.2, 2)
	teto.add_child(c)
	add_child(teto)
	teto.global_position = j.global_position + Vector3.UP * 1.45
	await quadros(3)
	_apertar("agachar")
	conferir(j.agachado, "não levanta debaixo de teto baixo")
	teto.free()
	await quadros(2)
	_apertar("agachar")
	conferir(not j.agachado, "levanta com espaço livre")


func teste_pulo_correndo_e_diferente() -> void:
	await _pista()
	var c: Node3D = j._corpo
	Input.action_press("pular")
	await quadros(2)
	Input.action_release("pular")
	conferir(c.preparando and j.is_on_floor(), "parado, dobra os joelhos antes de sair do chão")
	await quadros(14)
	conferir(c.no_ar and c.pulo_correndo < 0.05, "pulo parado no ar")
	conferir(await ate(func() -> bool: return j.is_on_floor(), 2.0), "desceu do pulo parado")
	await quadros(3)
	conferir(not c.no_ar and c._w.flexao > 0.2, "amortece com os joelhos, veio %.2f" % c._w.flexao)
	await quadros(40)
	conferir(c._w.flexao < 0.01, "volta a ficar em pé, veio %.2f" % c._w.flexao)
	await _em(Vector3(12, 0, 16))
	Vida.energia = 80.0
	j.folego = 1.0
	_segurar(["mover_frente", "correr"])
	await quadros(70)
	var de := j.global_position
	Input.action_press("pular")
	await quadros(2)
	Input.action_release("pular")
	conferir(not j.is_on_floor(), "correndo, sai do chão na hora")
	await quadros(6)
	conferir(c.no_ar and c.pulo_correndo > 0.9, "salto de corrida, veio %.2f" % c.pulo_correndo)
	conferir(await ate(func() -> bool: return j.is_on_floor(), 2.0), "desceu do salto")
	conferir(de.distance_to(j.global_position) > 2.5, "salto avança, veio %.2f m" % de.distance_to(j.global_position))
	conferir(_rapidez() > 4.0, "sai do salto correndo, veio %.2f" % _rapidez())
	_soltar()


func teste_camera_nao_atravessa_parede() -> void:
	await _pista()
	# De costas para a parede em z = 6: a câmera ficaria em z ≈ 8.
	await _em(Vector3(0, 0, 5))
	await quadros(40)
	var cam := get_viewport().get_camera_3d()
	conferir(cam.global_position.z < 5.85, "câmera antes da parede, z=%.2f" % cam.global_position.z)
	await _em(Vector3(0, 0, 0))
	await quadros(90)
	conferir(cam.global_position.z > 1.8, "câmera volta para trás, z=%.2f" % cam.global_position.z)
	_apertar("alternar_camera")
	await quadros(40)
	conferir(j.primeira_pessoa, "V troca a visão")
	var olhos := cam.global_position - j.global_position
	conferir(olhos.y > 1.6 and olhos.y < 1.72 and Vector2(olhos.x, olhos.z).length() < 0.25, "câmera nos olhos: %s" % olhos)
	var cabeca: MeshInstance3D = j._corpo._malhas.Cabeca
	igual(cabeca.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY, "cabeça some por dentro")


func teste_interagir() -> void:
	await _pista()
	var usados := []
	var perto := Interativo.new()
	perto.raio = 0.4
	perto.texto = "Perto"
	perto.acionado.connect(func(_j): usados.append("perto"))
	var atras := Interativo.new()
	atras.raio = 0.4
	atras.acionado.connect(func(_j): usados.append("atras"))
	add_child(perto)
	add_child(atras)
	perto.global_position = j.global_position + Vector3(0.1, 1.0, -1.2)
	atras.global_position = j.global_position + Vector3(0, 1.0, 1.0)
	await quadros(8)
	igual(j.alvo_interacao, perto, "alvo é o da frente")
	_apertar("interagir")
	igual(usados, ["perto"], "E aciona só o da frente")
	Jogo.travar("teste")
	_apertar("interagir")
	Jogo.destravar("teste")
	igual(usados.size(), 1, "travado não interage")
	perto.ativo = false
	atras.ativo = false
	await quadros(8)
	igual(j.alvo_interacao, null, "sem alvo ativo não há dica")


func teste_mira_acha_pessoa() -> void:
	await _pista()
	var npc := CharacterBody3D.new()
	npc.collision_layer = 1 << 2
	var c := CollisionShape3D.new()
	c.shape = CapsuleShape3D.new()
	c.position.y = 1.0
	npc.add_child(c)
	add_child(npc)
	npc.global_position = j.global_position + Vector3(0.6, 0, -4)
	await quadros(30)
	var i: RefCounted = j._interacao
	# No grupo só durante a busca: é um boneco de prova, sem o resto do contrato de NPC.
	igual(_alvo(i, npc), npc, "acha quem está na mira")
	npc.global_position = j.global_position + Vector3(0, 0, 4)
	await quadros(3)
	igual(_alvo(i, npc), null, "não acha quem está atrás")


func _alvo(i: RefCounted, npc: Node3D) -> Node3D:
	npc.add_to_group("npc")
	var r: Node3D = i.alvo_abordagem(j, j._camera, null)
	npc.remove_from_group("npc")
	return r


func teste_gestos_e_mira() -> void:
	await _pista()
	for g: String in ["arma_baixa", "mirar_fuzil", "fuzil_baixo", "bloquear", "radio", "algemar", "imobilizar", "caido", "sentar", "dormir", "supino", "agachamento"]:
		j.animar(g)
		await quadros(12)
	j.animar("parado")
	await quadros(40)
	igual(j._corpo.acao, "", "voltou ao normal")
	j.animar("arma_baixa")
	j.animar("soco", 0.3)
	igual(j._corpo.gesto, "soco", "gesto com tempo")
	await quadros(30)
	igual(j._corpo.gesto, "arma_baixa", "volta ao gesto fixo")
	j.animar("mirar")
	j.mirando = true
	for incl: float in [0.0, 0.7, -0.6]:
		j._camera.incl = incl
		await quadros(50)
		var cano: Vector3 = -j.ponto_mao().global_basis.z
		var dir: Vector3 = j.mira().direcao
		conferir(cano.angle_to(dir) < deg_to_rad(3.0), "cano segue a mira em %.1f: erro %.1f graus" % [incl, rad_to_deg(cano.angle_to(dir))])
		conferir(j.ponto_mao().global_basis.y.y > 0.6, "arma em pé")
	j.mirando = false
	j.animar("parado")


func teste_pe_nao_desliza() -> void:
	await _pista()
	for caso: Array in [["andar", 1.6, ["mover_frente"]], ["trote", 3.2, ["mover_frente"]]]:
		await _em(Vector3(12, 0, 16))
		j._trotando = caso[0] == "trote"
		_segurar(Array(caso[2], TYPE_STRING, "", null))
		await quadros(60)
		var e: Skeleton3D = j._corpo.esqueleto
		var osso := e.find_bone("LeftToes")
		var piores := 0.0
		var antes := Vector3.INF
		for i in 80:
			await get_tree().process_frame
			var p := e.global_transform * e.get_bone_global_pose(osso).origin
			if antes != Vector3.INF and p.y - 300.0 < 0.037 and antes.y - 300.0 < 0.037:
				piores = maxf(piores, Vector2(p.x - antes.x, p.z - antes.z).length() * 60.0)
			antes = p
		conferir(piores < 0.45 * float(caso[1]), "%s: pé apoiado a %.2f m/s" % [caso[0], piores])
	j._trotando = false


func teste_roupa_e_save() -> void:
	await _pista()
	j.vestir(true)
	conferir(j._corpo._malhas.Farda.visible and not j._corpo._malhas.Camiseta.visible, "fardado")
	j.escolher_roupa(2)
	conferir(not j.fardado and j._corpo._malhas.Camiseta.visible and not j._corpo._malhas.Bone.visible, "à paisana sem boné")
	j.primeira_pessoa = true
	j.folego = 0.5
	var d: Dictionary = JSON.parse_string(JSON.stringify(j.exportar()))
	j.escolher_roupa(0)
	j.vestir(true)
	j.primeira_pessoa = false
	j.importar(d)
	igual(j.roupa_civil, 2, "roupa volta do save")
	conferir(not j.fardado and j.primeira_pessoa, "farda e visão voltam do save")


func teste_biblioteca_serve_em_outro_esqueleto() -> void:
	# Mesmo repouso com os eixos dos ossos girados: a pose final tem de ser a mesma.
	var cena: Node = load("res://jogador/modelos/corpo.glb").instantiate()
	add_child(cena)
	var a: Skeleton3D = cena.find_children("*", "Skeleton3D", true, false)[0]
	var b := Skeleton3D.new()
	add_child(b)
	var tw := Basis(Vector3(0.3, 1, 0.2).normalized(), 0.9)
	for i in a.get_bone_count():
		b.add_bone(a.get_bone_name(i))
	for i in a.get_bone_count():
		var pai := a.get_bone_parent(i)
		b.set_bone_parent(i, pai)
		var g := a.get_bone_global_rest(i) * Transform3D(tw, Vector3.ZERO)
		b.set_bone_rest(i, (a.get_bone_global_rest(pai) * Transform3D(tw, Vector3.ZERO)).affine_inverse() * g if pai >= 0 else g)
	for osso: String in ["LeftHand", "RightFoot", "Head"]:
		var pa := Animacoes.pose_no_clipe(a, "Correr", osso, 0.3).origin
		var pb := Animacoes.pose_no_clipe(b, "Correr", osso, 0.3).origin
		conferir(pa.distance_to(pb) < 0.01, "%s diferente: %.3f" % [osso, pa.distance_to(pb)])
