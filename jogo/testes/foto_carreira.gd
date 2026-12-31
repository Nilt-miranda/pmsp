extends Node
## Situações da carreira para foto: situacao=ficha|sinuca|padaria|bar|ouvida|cela|carro, ou situacao=todas
## (uma ida só à fila: grava todas em capturas/carreira/).

const TODAS := ["mesa", "amigos", "padaria", "bar", "sinuca", "ouvida", "cela", "carro", "ficha"]
const PASTA := "D:/pmsp/capturas/carreira/"


func preparar(_raiz: Node) -> void:
	var qual := "ficha"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("situacao="):
			qual = a.get_slice("=", 1)
	await get_tree().create_timer(0.5).timeout
	if qual != "todas":
		call("_" + qual)
		await get_tree().create_timer(1.6).timeout
		return
	for q: String in TODAS:
		call("_" + q)
		await get_tree().create_timer(2.0).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(PASTA + q + ".png")
		print("foto ", q)
		await _limpar()


func _limpar() -> void:
	Carreira.geracao += 1 # conversa interrompida não continua
	Interface.fechar_painel()
	Interface.cancelar_escolha()
	await get_tree().create_timer(0.4).timeout
	Jogo.destravar("detencao")
	Jogo.destravar("carreira_lugar")
	Carreira.liberar()
	Carreira.disciplina.novo_jogo()


func _encher_ficha() -> void:
	for i in 7:
		Relogio.minutos += 700
		Eventos.ocorrencia_encerrada.emit({"id": i, "tipo": "furto", "bairro": Carreira.BAIRROS[i % 4],
			"natureza": ["Furto em comércio", "Perturbação do sossego", "Briga em bar", "Acidente de trânsito"][i % 4]},
			{"exito": i % 3 != 0, "nota": 48 + i * 7, "detidos": i % 2, "resumo": ""})
	Carreira.verificar_promocao()
	Carreira.verificar_promocao()
	Carreira.mudar_reputacao("centro", 34.0)
	Carreira.mudar_exposicao("vila_operaria", 40.0)
	Carreira.punir("leve", "Atraso de 20 minutos")


func _ficha() -> void:
	_encher_ficha()
	Interface.definir_objetivo("")
	var f: Control = Interface.folha("Ficha funcional", "57º BPM/M", 1100.0, 780.0)
	var rolo := ScrollContainer.new()
	rolo.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rolo.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	rolo.add_child(load("res://carreira/aba_carreira.gd").new())
	f.corpo.add_child(rolo)
	Interface.abrir_painel(f)


func _sinuca() -> void:
	var s: Control = load("res://carreira/sinuca.gd").new("Beto", 0.5)
	Interface.abrir_painel(s)
	Input.warp_mouse(Vector2(820, 380))


func _padaria() -> void:
	Relogio.minutos = 8 * 60
	Mundo.sair_interior()
	Mundo.entrar_interior("padaria")
	Carreira.mudar_relacao("joaquim", 40.0)
	Carreira.padaria._balcao()


func _bar() -> void:
	Relogio.minutos = 20 * 60
	Mundo.sair_interior()
	Mundo.entrar_interior("bar")


## Jogador sentado comendo, visto de fora.
func _mesa() -> void:
	_padaria()
	Interface.cancelar_escolha()
	var j := Jogo.jogador
	j.primeira_pessoa = false
	j.teleportar(Carreira.padaria.assento("mesa_1"))
	j.animar("sentar")
	_olhar("padaria", Vector3(-0.4, 1.6, 0.6), Vector3(-3.2, 0.8, 2.4))


func _amigos() -> void:
	_bar()
	_olhar("bar", Vector3(-0.6, 1.6, 2.6), Vector3(-3.4, 0.8, 0.7))


func _olhar(_id: String, de: Vector3, para: Vector3) -> void:
	var raiz: Node3D = Carreira.get(_id).marcador("mesa_1").get_parent()
	var cam := Camera3D.new()
	cam.fov = 60
	raiz.add_child(cam)
	cam.global_position = raiz.global_transform * de
	cam.look_at(raiz.global_transform * para)
	cam.make_current()


func _ouvida() -> void:
	Mundo.sair_interior()
	Carreira.punir("media", "Atropelou uma pessoa, que ficou ferida")
	Mundo.entrar_interior("batalhao")
	Quartel.equipe = [{"id": "prado", "nome": "Cb Prado"}, {"id": "luz", "nome": "Sd Luz"}]
	Carreira.mudar_relacao("colega_prado", 55.0)
	Carreira.mudar_relacao("colega_luz", -30.0)
	Carreira.disciplina.processos[0].equipe = ["prado", "luz"]
	Carreira.disciplina.ouvir(Carreira.disciplina.processos[0], Carreira.geracao)


func _cela() -> void:
	Carreira.impedir("detido", Relogio.minutos + 3 * 1440)
	Carreira.disciplina.cumprir(Carreira.geracao)


func _carro() -> void:
	Relogio.minutos = 10 * 60
	Mundo.sair_interior()
	Mundo.entrar_interior("casa")
	Mundo.sair_interior()
	Carreira.rua.pendente = "carro"
	Carreira.rua._por_carro()
	Carreira.rua.disparar(Carreira.geracao)
