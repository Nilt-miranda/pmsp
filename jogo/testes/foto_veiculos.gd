extends Node
## Foto dos modelos: jogo.py foto x.png partida=1 codigo=res://testes/foto_veiculos.gd pos=... olhar=... [tipos=a,b] [sirene=1] [dentro=D:/pasta/prefixo] [volta=D:/pasta/prefixo] [vagas=D:/pasta/prefixo] [tanque=0.1]


func preparar(_raiz: Node) -> void:
	var a := {}
	for s in OS.get_cmdline_user_args():
		a[s.get_slice("=", 0)] = s.get_slice("=", 1)
	Mundo.sair_interior()
	Veiculos.transito.ligado = a.has("transito")
	for v in Veiculos.lista():
		if v.reciclavel:
			Veiculos.remover(v)
	if a.has("vagas"):
		Interface.visible = false
		await _vagas(String(a.vagas))
		return
	Jogo.jogador.teleportar(Transform3D(Basis.IDENTITY, Vector3(-20, 0.2, 60)))
	var cores := ["azul", "vermelho", "prata", "preto", "branco", "verde", "cinza"]
	var x := -6.0
	var i := 0
	for t: String in String(a.get("tipos", "hatch,sedan,suv,pickup,van,moto")).split(","):
		var v: Node3D = Veiculos.criar(t, Transform3D(Basis.looking_at(Vector3(0, 0, 1)), Vector3(x, 0, 60)), {"cor": cores[i % 7]})
		if a.has("boneco"):
			v.tem_condutor = true
		if a.has("tanque"):
			v.combustivel = float(a.tanque)
		if a.has("sirene"):
			v.ligar_giroflex(true)
			v.ligar_farol(true)
		x += float(a.get("passo", "2.9"))
		i += 1
	Interface.visible = false
	for k in 40:
		await get_tree().physics_frame
	if a.has("dentro"):
		await _de_dentro(String(a.dentro))
	if a.has("volta"):
		await _volta(String(a.volta))


## volta=pasta/prefixo: frente, lado, trás e três quartos de cada modelo, um por vez, sem os outros na frente.
func _volta(prefixo: String) -> void:
	var cam := Camera3D.new()
	cam.fov = 38.0
	add_child(cam)
	cam.make_current()
	var todos: Array = Veiculos.lista().filter(func(v: Node3D) -> bool: return not v.reciclavel and v.global_position.distance_to(Vector3(0, 0, 60)) < 25.0)
	for v: Node3D in todos:
		for o: Node3D in todos:
			o.visible = o == v
		var k: float = v.comprimento / 4.4
		var vistas := {"frente": Vector3(0, 1.3, -7.2), "lado": Vector3(7.4, 1.2, 0), "esquerda": Vector3(-7.4, 1.2, 0), "tras": Vector3(0, 1.5, 7.2), "quina": Vector3(4.2, 1.7, -5.6), "alto": Vector3(-3.6, 4.2, 5.4)}
		for nome: String in vistas:
			cam.global_position = v.to_global(vistas[nome] * k)
			cam.look_at(v.global_position + Vector3.UP * v.altura * 0.48)
			for q in 6:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg("%s_%s_%s.jpg" % [prefixo, v.tipo, nome], 0.88)
	cam.queue_free()


## dentro=pasta/prefixo: primeira pessoa em cada banco de cada modelo, uma imagem por banco, olhando para a frente.
func _de_dentro(prefixo: String) -> void:
	var j: Node3D = Jogo.jogador
	for v in Veiculos.lista():
		if v.reciclavel or v.global_position.distance_to(Vector3(0, 0, 60)) > 25.0:
			continue
		for banco: String in ["motorista", "passageiro", "tras_esq", "tras_dir"]:
			if not v.assentos().has(banco) or not v.entrar(j, banco):
				continue
			j.primeira_pessoa = true
			for k in 60:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg("%s_%s_%s.jpg" % [prefixo, v.tipo, banco], 0.85)
			j.primeira_pessoa = false
			v.sair(j)
			for k in 20:
				await get_tree().process_frame


## vagas=pasta/prefixo: um carro estacionado perto da porta de cada lugar conhecido, visto da esquina e do alto.
func _vagas(prefixo: String) -> void:
	var cam := Camera3D.new()
	cam.fov = 60.0
	add_child(cam)
	cam.make_current()
	for id: String in Veiculos.parados.LUGARES:
		var porta := Dados.vetor(Dados.lugar(id).porta)
		Jogo.jogador.teleportar(Transform3D(Basis.IDENTITY, porta + Vector3.UP * 0.1))
		var v: Node3D = Veiculos.estacionar_perto(Veiculos.nova_ficha(["hatch", "van", "moto", "suv", "sedan", "pickup"].pick_random()), porta, 60.0)
		if v == null:
			continue
		for vista: Array in [["rua", Vector3(-6.5, 2.4, 9.0)], ["alto", Vector3(-7.0, 15.0, 9.0)]]:
			cam.global_position = v.to_global(vista[1])
			cam.look_at(v.global_position + Vector3.UP * 0.6)
			for q in 30:
				await get_tree().physics_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg("%s_%s_%s.jpg" % [prefixo, id, vista[0]], 0.88)
	cam.queue_free()
