extends Node
## Várias fotos do jogador numa execução só: capturas/jogador/j_<nome>.png
## jogo.py foto D:/pmsp/capturas/jogador/fim.png partida=1 hora=15 codigo=res://testes/foto_jogador.gd [quais=civil,andar,...] [arma=1]

var j: CharacterBody3D
var _fora: Camera3D
var _raiz: Node


func preparar(raiz: Node) -> void:
	_raiz = raiz
	var quais := ""
	for s in OS.get_cmdline_user_args():
		if s.begins_with("quais="):
			quais = s.trim_prefix("quais=")
	Mundo.sair_interior()
	j = Jogo.jogador
	_fora = Camera3D.new()
	_fora.fov = 40
	_fora.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	raiz.add_child(_fora)
	j.vestir(true)
	await _esperar(40)
	for m in (get_script() as GDScript).get_script_method_list():
		if m.name.begins_with("f_") and (quais == "" or m.name.trim_prefix("f_") in quais.split(",")):
			await call(m.name)
			_limpar()


func _limpar() -> void:
	for a in ["mover_frente", "mover_tras", "mover_esquerda", "mover_direita", "correr"]:
		Input.action_release(a)
	j.animar("parado")
	j.mirando = false
	j.primeira_pessoa = false
	j.vestir(true)


func _esperar(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _salvar(nome: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("D:/pmsp/capturas/jogador/j_%s.png" % nome)


## Câmera externa: `de` no espaço do corpo (x direita, y cima, z atrás).
func _de_fora(nome: String, de: Vector3, alvo: Vector3 = Vector3(0, 1.0, 0)) -> void:
	var t: Transform3D = j._corpo.global_transform
	_fora.global_position = t * de
	_fora.look_at(t * alvo)
	_fora.make_current()
	await _salvar(nome)
	j._camera.make_current()


func f_terceira() -> void:
	await _salvar("3a_parado")
	Input.action_press("mover_frente")
	await _esperar(50)
	await _salvar("3a_andando")
	await _de_fora("andar_lado", Vector3(3.2, 1.2, -0.8))
	Input.action_press("correr")
	await _esperar(70)
	await _salvar("3a_correndo")
	await _de_fora("correr_lado", Vector3(3.2, 1.2, -0.8))


func f_civil() -> void:
	j.escolher_roupa(0)
	await _esperar(20)
	await _de_fora("civil_frente", Vector3(-0.9, 1.5, -2.6))
	await _de_fora("civil_costas", Vector3(0.9, 1.6, 2.4), Vector3(0, 1.1, 0))
	j.escolher_roupa(2)
	await _esperar(5)
	await _de_fora("civil2_frente", Vector3(0.9, 1.4, -2.6))


## Pista vazia no céu: nada na frente da câmera.
func _pista() -> void:
	if _raiz.has_node("Pista"):
		return
	var p := StaticBody3D.new()
	p.name = "Pista"
	p.position = Vector3(0, 299.5, 0)
	var c := CollisionShape3D.new()
	c.shape = BoxShape3D.new()
	c.shape.size = Vector3(160, 1, 160)
	p.add_child(c)
	var m := MeshInstance3D.new()
	m.mesh = BoxMesh.new()
	m.mesh.size = Vector3(160, 1, 160)
	p.add_child(m)
	_raiz.add_child(p)


func _na_pista() -> void:
	_pista()
	j.teleportar(Transform3D(Basis.IDENTITY, Vector3(0, 300.05, 60)))
	await _esperar(30)


## Camiseta de perto: manga e nuca, parado, andando e correndo.
func f_camiseta() -> void:
	await _de_perto("cam")


## Outra roupa civil: camiseta verde e calça preta.
func f_verde() -> void:
	await _de_perto("verde", 3)


## Os mesmos ângulos com a farda, que usa os mesmos braços e o mesmo pescoço.
func f_farda() -> void:
	await _de_perto("farda")


func _de_perto(nome: String, roupa: int = 1) -> void:
	for passo: Array in [["parado", [], 40], ["andando", ["mover_frente"], 60], ["correndo", ["mover_frente", "correr"], 80]]:
		await _na_pista()
		if nome != "farda":
			j.escolher_roupa(roupa)
		for t: String in passo[1]:
			Input.action_press(t)
		await _esperar(passo[2])
		for v: Array in [["frente", Vector3(0.25, 1.45, -1.9)], ["lado", Vector3(1.9, 1.45, 0)], ["costas", Vector3(-0.35, 1.65, 1.8)], ["nuca", Vector3(0.15, 1.85, 0.9)], ["barra", Vector3(0.3, 1.1, -1.3)]]:
			await _de_fora("%s_%s_%s" % [nome, passo[0], v[0]], v[1], Vector3(0, {"nuca": 1.45, "barra": 0.95}.get(v[0], 1.2), 0))
			await _esperar(9)
		for t: String in passo[1]:
			Input.action_release(t)


## Pulo parado e correndo, de lado, uma foto a cada 0,11 s. A câmera acompanha na horizontal e fica na altura do chão.
func f_pulo() -> void:
	for passo: Array in [["parado", []], ["correndo", ["mover_frente", "correr"]]]:
		await _na_pista()
		for t: String in passo[1]:
			Input.action_press(t)
		await _esperar(70)
		Input.action_press("pular")
		var t0 := Time.get_ticks_msec()
		for i in 10:
			while Time.get_ticks_msec() - t0 < i * 110:
				await get_tree().process_frame
			var chao: float = 300.0 - j._corpo.global_position.y
			await _de_fora("pulo_%s_%d" % [passo[0], i], Vector3(4.6, 1.3 + chao, -0.8), Vector3(0, 1.1 + chao, 0))
			Input.action_release("pular")
		for t: String in passo[1]:
			Input.action_release(t)
		await _esperar(60)


func f_primeira() -> void:
	j.primeira_pessoa = true
	await _esperar(40)
	await _salvar("1a_reto")
	j._camera.incl = -1.2
	await _esperar(20)
	await _salvar("1a_baixo")
	j.escolher_roupa(0)
	await _esperar(5)
	await _salvar("1a_baixo_civil")
	j._camera.incl = -0.08


func _armar(arma: String) -> void:
	Combate.receber_arma(arma, 10, 20)
	Combate.sacar(arma)


func f_arma() -> void:
	for arma: String in ["pistola", "fuzil"]:
		_armar(arma)
		await _esperar(80)
		await _de_fora(arma + "_baixa", Vector3(-1.0, 1.5, -2.2), Vector3(0, 1.2, 0))
		Input.action_press("mirar")
		await _esperar(60)
		await _de_fora(arma + "_mira_lado", Vector3(2.2, 1.5, -0.5), Vector3(0, 1.35, -0.2))
		await _de_fora(arma + "_mira_frente", Vector3(-0.8, 1.6, -2.0), Vector3(0, 1.4, 0))
		await _salvar(arma + "_3a")
		j.primeira_pessoa = true
		await _esperar(40)
		await _salvar(arma + "_1a")
		j._camera.incl = 0.5
		await _esperar(20)
		await _de_fora(arma + "_cima", Vector3(2.2, 1.5, -0.5), Vector3(0, 1.35, -0.2))
		j._camera.incl = -0.08
		j.primeira_pessoa = false
		Input.action_release("mirar")
		Combate.guardar()
		await _esperar(40)


func f_gestos() -> void:
	for g: String in ["radio", "algemar", "soco", "bloquear", "imobilizar", "sentar", "caido"]:
		j.animar(g)
		await _esperar(100)
		await _de_fora("g_" + g, Vector3(-1.4, 1.5, -2.4), Vector3(0, 0.9, 0))
	j.animar("parado")
	await _esperar(40)


func f_agachado() -> void:
	j.agachado = true
	await _esperar(40)
	await _de_fora("agachado", Vector3(2.0, 1.3, -2.0), Vector3(0, 0.7, 0))
	await _salvar("3a_agachado")
	j.agachado = false
	await _esperar(30)


func f_veiculo() -> void:
	for tipo: String in ["moto_rocam", "viatura_sw4", "hatch"]:
		# O hatch fica de costas para a parede de propósito; os outros, ao longo da rua.
		var frente := -j.global_basis.z if tipo == "hatch" else j.global_basis.x
		var v: Node3D = Veiculos.criar(tipo, Transform3D(Basis.looking_at(frente), Mundo.calcada_perto(j.global_position) + Vector3(0, 0.3, 0)))
		if v == null:
			continue
		await _esperar(60)
		v.entrar(j, "motorista")
		await _esperar(60)
		await _salvar("v_%s_3a" % tipo)
		await _de_fora("v_%s_lado" % tipo, Vector3(-2.4, 0.9, -1.2), Vector3(0, 0.3, -0.2))
		j.primeira_pessoa = true
		await _esperar(50)
		await _salvar("v_%s_1a" % tipo)
		j._camera.giro += 0.9
		await _esperar(4)
		await _salvar("v_%s_1a_esq" % tipo)
		j._camera.giro -= 0.9
		j.primeira_pessoa = false
		if tipo == "viatura_sw4":
			Input.action_press("mover_frente")
			await _esperar(90)
			await _salvar("v_andando_3a")
			j.primeira_pessoa = true
			await _esperar(40)
			await _salvar("v_andando_1a")
			j.primeira_pessoa = false
			Input.action_release("mover_frente")
			Input.action_press("pular")
			await _esperar(120)
			Input.action_release("pular")
		v.sair(j)
		await _esperar(20)
		Veiculos.remover(v)
		await _esperar(10)


func f_interior() -> void:
	Mundo.entrar_interior("casa")
	await _esperar(60)
	await _salvar("casa_3a")
	j.primeira_pessoa = true
	await _esperar(40)
	await _salvar("casa_1a")
