extends Node
## foto ... partida=1 codigo=res://testes/foto_ocorrencias.gd tipo=furto_comercio variacao=contido tela=cena|conversa|bo|devolvido|nota|talao
## Posto, estacionamento, quadra e farmácia: pos= e olhar= escolhem a câmera. de=x,z: onde fica o jogador.
## conversa: quem=<id do ator> feitos=<ator:opção,...> ; bo e devolvido: rolar=1 mostra o fim da folha


func preparar(_raiz: Node) -> void:
	var a := {"tipo": "perturbacao", "variacao": "", "tela": "cena", "quem": "", "feitos": "", "rolar": "", "de": ""}
	for s in OS.get_cmdline_user_args():
		if s.contains("="):
			a[s.get_slice("=", 0)] = s.substr(s.find("=") + 1)
	Copom.automatico = true
	Interface.responder_teste = func(_t: String, _x: String, _o: Array) -> int: return 0
	Mundo.sair_interior()
	if not Quartel.em_servico:
		Quartel.iniciar_servico()
	Jogo.jogador.vestir(true)
	Relogio.correndo = false
	var pos: Vector3 = Mundo.calcada_perto(Vector3(-60, 0, -60))
	pos = Ocorrencias.criar(a.tipo, pos, a.variacao).pos # casos de lugar certo acontecem lá
	await _quadros(4)
	Jogo.jogador.teleportar(Transform3D(Basis.IDENTITY, Mundo.calcada_perto(pos + Vector3(3, 0, 3)) + Vector3.UP * 0.1))
	if a.de != "":
		Jogo.jogador.teleportar(Transform3D(Basis.IDENTITY, Vector3(float(a.de.get_slice(",", 0)), 0.3, float(a.de.get_slice(",", 1)))))
	await _quadros(90)
	if a.tela == "cena":
		_camera()
		return
	if a.tela == "talao":
		Interface.abrir_celular("ocorrencia")
		return
	var rot: RefCounted = Ocorrencias.roteiro
	if a.tela == "conversa":
		for par: String in a.feitos.split(",", false):
			await rot.escolheu(par.get_slice(":", 0), par.get_slice(":", 1))
			rot.atores[par.get_slice(":", 0)].feitos[par.get_slice(":", 1)] = true
		rot.indicar()
		Interface.responder_teste = Callable()
		rot.atores[a.quem].alca.interagir(Jogo.jogador)
		await _quadros(60)
		return
	for i in 40:
		if Ocorrencias.roteiro == null:
			break
		for id in rot.atores:
			if not rot.opcoes_de(id).is_empty() and is_instance_valid(rot.atores[id].alca):
				Interface.responder_teste = func(_t: String, _x: String, o: Array) -> int: return i % maxi(1, o.size())
				rot.atores[id].alca.interagir(Jogo.jogador)
				await _quadros(20)
	if Ocorrencias.conducao != null:
		Ocorrencias.conducao.entregar()
	Interface.responder_teste = Callable()
	if a.tela in ["bo", "devolvido"]:
		Ocorrencias.abrir_bo()
		if a.tela == "devolvido":
			var torto: Dictionary = Ocorrencias.Bo.respostas_certas(Ocorrencias._campos)
			torto.chegada = (int(torto.chegada) + 1) % 4
			Ocorrencias._ao_assinar(torto)
		await _quadros(20)
		if a.rolar != "":
			var rolagem: ScrollContainer = Ocorrencias._tela.corpo.get_parent().get_parent()
			rolagem.scroll_vertical = 9999
	else:
		Ocorrencias.assinar_bo()
	await _quadros(60)


func _camera() -> void:
	var centro := Vector3.ZERO
	var n := 0
	for id in Ocorrencias.roteiro.atores:
		var no: Variant = Ocorrencias.roteiro.atores[id].no
		if is_instance_valid(no):
			centro += no.global_position
			n += 1
	if n == 0:
		return
	centro /= n
	var cam := Camera3D.new()
	cam.fov = 60.0
	add_child(cam)
	cam.global_position = Jogo.jogador.global_position + (Jogo.jogador.global_position - centro).normalized() * 5.0 + Vector3.UP * 2.6
	cam.look_at(centro + Vector3.UP)
	cam.make_current()


func _quadros(n: int) -> void:
	for i in n:
		await get_tree().process_frame
