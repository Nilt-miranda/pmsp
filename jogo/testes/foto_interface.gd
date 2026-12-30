extends Node
## Monta cada tela para foto: tela=escolha|hud|folha|... l=1280 a=720


func preparar(_raiz: Node) -> void:
	var a := {}
	for s in OS.get_cmdline_user_args():
		if s.contains("="):
			a[s.get_slice("=", 0)] = s.substr(s.find("=") + 1)
	get_window().mode = Window.MODE_WINDOWED
	get_window().size = Vector2i(int(a.get("l", "1280")), int(a.get("a", "720")))
	# Sem partida real: a foto da interface não depende de os outros sistemas compilarem.
	if not a.has("partida"):
		Jogo.estado = Jogo.Estado.JOGANDO
		Relogio.reiniciar(int(a.get("hora", "14")), 20)
		var boneco := Node3D.new()
		add_child(boneco)
		boneco.position = Vector3(20, 0, 100)
		Jogo.jogador = boneco
		var amb := WorldEnvironment.new()
		amb.environment = Environment.new()
		amb.environment.background_mode = Environment.BG_COLOR
		amb.environment.background_color = Color("#8FA0A8")
		add_child(amb)
		var cam := Camera3D.new()
		add_child(cam)
		cam.position = Vector3(20, 2, 103)
		cam.make_current()
		var chao := MeshInstance3D.new()
		chao.mesh = PlaneMesh.new()
		chao.mesh.size = Vector2(300, 300)
		add_child(chao)
	await get_tree().process_frame
	await call("_" + a.tela)


func _escolha() -> void:
	_objetivo()
	Interface.escolher("Rapaz de moletom cinza", "“Tá me parando por quê, senhor? Eu só tava esperando o ônibus, saí do serviço agora. Pode ver aí, tenho crachá e tudo.”", [
		{"texto": "Explicar o motivo da abordagem", "dica": "Denúncia de pessoa rondando o comércio."},
		{"texto": "Pedir o documento"},
		{"texto": "Mandar virar de costas para a busca pessoal, com as mãos na cabeça e os dedos entrelaçados"},
		{"texto": "Consultar o nome no COPOM", "bloqueada": "Precisa do documento primeiro."},
		{"texto": "Liberar"}], 20.0)


func _objetivo() -> void:
	Interface.definir_objetivo("Atender furto em comércio na Rua das Palmeiras", Vector3(120, 0, 60))


func _hud() -> void:
	Vida.fome = 12.0
	Vida.estresse = 78.0
	_objetivo()
	Interface.notificar("Dona Cleide agradeceu na base. Vila Aurora lembra disso.", "bom")
	Interface.notificar("Atraso de 12 minutos registrado na escala.", "ruim")
	Interface.notificar("Porta trancada.")
	Interface.mostrar_dica("Entrar: Padaria Estrela da Manhã")
	Interface.legenda("Cb Moreira", "Vai devagar que essa esquina é ruim de noite.", 30)
	Eventos.radio_transmitido.emit("COPOM", "VTR 57012, furto em comércio, Rua das Palmeiras com Rua Itapuã. QSL?")
	Eventos.bairro_mudou.emit("vila_operaria")


func _folha() -> void:
	const E := preload("res://interface/estilo.gd")
	var f: Control = Interface.folha("Cautela de armamento", "57º BPM/M · Reserva de armas")
	var fr := E.fileira(24)
	fr.add_child(E.campo("Nome de guerra", "Sd Souza"))
	fr.add_child(E.campo("Turno", "07:00 às 19:00", true))
	f.corpo.add_child(fr)
	f.corpo.add_child(E.campo("Observação", "Pistola .40 com um carregador na arma e dois de reserva. Conferir a munição na frente do armeiro e assinar antes de sair."))
	f.corpo.add_child(E.etiqueta("PT 0412"))
	f.corpo.add_child(E.botao("Pistola .40", Interface.fechar_painel, "BotaoLinha"))
	f.corpo.add_child(E.botao("Fuzil 5,56", Interface.fechar_painel, "BotaoLinha"))
	var s := HSlider.new()
	s.value = 60
	f.corpo.add_child(s)
	var c := CheckBox.new()
	c.text = "Conferi a munição"
	c.button_pressed = true
	f.corpo.add_child(c)
	f.corpo.add_child(E.carimbo("CONFERIDO"))
	f.corpo.add_child(E.moldura("Visor", E.texto("COPOM  QAP, VTR 57012", "Visor")))
	f.rodape.add_child(E.botao("Assinar", Interface.fechar_painel))
	f.rodape.add_child(E.botao("Voltar", Interface.fechar_painel))
	Interface.abrir_painel(f)
