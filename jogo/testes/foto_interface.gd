extends Node3D
## Várias telas numa rodada só: telas=escolha,hud,folha pasta=D:/pmsp/capturas/interface/ l=1280 a=720


var _fundo: Node3D
var veiculos: Node3D ## faz o papel de principal.veiculos (null no menu)


func _v(s: String) -> Vector3:
	var p := s.split_floats(",")
	return Vector3(p[0], p[1], p[2])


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
	if not a.has("partida") and not a.telas.contains("menu") and not a.telas.contains("novo"):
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
	# "tela+" fotografa com o texto no maior tamanho.
	for nome: String in a.telas.split(","):
		var t := nome.trim_suffix("+")
		get_window().content_scale_factor = Interface.Preferencias.TEXTOS[2 if nome.ends_with("+") else 0]
		Interface._fechar_tela()
		Interface._zerar()
		get_tree().paused = false
		Jogo.estado = Jogo.Estado.JOGANDO
		await call("_" + t)
		# vistas=policial|de|para;... : ângulos do menu, um arquivo para cada.
		var k := 0
		for vista: String in (a.get("vistas", "") if t == "menu" else "").split(";", false):
			var p := vista.split("|")
			_fundo.enquadrar(_v(p[0]), _v(p[1]), _v(p[2]))
			if p.size() > 3 and _fundo._viatura:
				_fundo._viatura.global_position = _v(p[3])
				_fundo._viatura.reset_physics_interpolation()
			for i in 60:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%svista_%d.png" % [a.pasta, k])
			k += 1
		for i in (90 if t in ["menu", "novo"] else 25):
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(a.pasta + nome.replace("+", "_g") + ".png")


func _escolha() -> void:
	_objetivo()
	Interface.escolher("Rapaz de moletom cinza", "“Tá me parando por quê, senhor? Eu só tava esperando o ônibus, saí do serviço agora. Pode ver aí, tenho crachá e tudo.”", [
		{"texto": "Explicar o motivo da abordagem", "dica": "Denúncia de pessoa rondando o comércio."},
		{"texto": "Pedir o documento"},
		{"texto": "Mandar virar de costas para a busca pessoal, com as mãos na cabeça e os dedos entrelaçados"},
		{"texto": "Consultar o nome no COPOM", "bloqueada": "Precisa do documento primeiro."},
		{"texto": "Liberar"}], 20.0)


func _menu() -> void:
	Jogo.estado = Jogo.Estado.MENU
	Jogo.principal = self
	Interface.abrir_menu_principal()
	_fundo = get_child(-1)
	await get_tree().process_frame


func _novo() -> void:
	await _menu()
	Interface._tela._novo()
	await get_tree().process_frame
	Interface._tela._nome.text = "CARVALHO"
	Interface._tela._digitou("CARVALHO")


func _pausa() -> void:
	Interface.pausar()


func _bloqueada() -> void:
	Ocorrencias.ativa = {"id": 1}
	Interface.pausar()
	Ocorrencias.ativa = {}


func _opcoes() -> void:
	Interface.pausar()
	Interface._tela._opcoes()


func _teclas() -> void:
	Interface.pausar()
	Interface._tela._teclas()


func _vagas() -> void:
	Salvamento.salvar(1)
	Relogio.avancar(3000)
	Salvamento.salvar(3)
	Interface.pausar()
	Interface._tela._salvar()


func _salvo() -> void:
	Interface.pausar()
	Interface._tela._gravar(1)


func _fim() -> void:
	Jogo.terminar("Você atirou em uma pessoa que não oferecia risco a ninguém. Foi preso em flagrante e entregue ao Presídio Militar Romão Gomes.")


func _mapa() -> void:
	_objetivo()
	Interface.marcar("Bar do Tonhão", Vector3(60, 0, 128))
	Interface.abrir_proprio("mapa")


func _celular() -> void:
	Interface.registrar_app("teste", "Banco", func() -> Control: return Interface.Estilo.texto("Conteúdo do aplicativo registrado por outro sistema, com quebra de linha.", "", true))
	Interface.abrir_proprio("celular")


func _app() -> void:
	_celular()
	Interface._painel._abrir("teste")


func _ficha() -> void:
	Interface.abrir_proprio("ficha")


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
	var f: Control = Interface.folha("Cautela de armamento", "57º BPM/M, Reserva de armas")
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


# ---------- Com partida=1: telas=pe,pe_objetivo,dirigindo,dirigindo_marca,mapa_partida,operacao ----------

func _na_rua(onde: Vector3, olhar: Vector3) -> void:
	if Mundo.interior_atual != "":
		Mundo.sair_interior()
	Relogio.correndo = false
	Jogo.jogador.teleportar(Transform3D(Basis.looking_at(olhar), onde))
	if is_instance_valid(Quartel.patrulha.viatura):
		Veiculos.remover(Quartel.patrulha.viatura)
	for i in 20: # a câmera vem do interior, lá embaixo: só mira depois de chegar
		await get_tree().process_frame
	Jogo.jogador.virar_para(onde + olhar * 10.0 + Vector3.UP * 1.5)
	for i in 60:
		await get_tree().process_frame


func _pe() -> void:
	await _na_rua(Vector3(-40, 0.15, 11), Vector3.RIGHT)


func _pe_objetivo() -> void:
	await _pe()
	Vida.fome = 12.0
	Vida.estresse = 90.0
	_objetivo()
	Interface.marcar("Bar do Tonhão", Vector3(60, 0.15, 128))
	Quartel.patrulha.viatura = Veiculos.criar("viatura_sw4", Transform3D(Basis.looking_at(Vector3.RIGHT), Vector3(-15, 0.1, 6)))
	Interface.legenda("Cb Moreira", "Vai devagar que essa esquina é ruim de noite. Semana passada um motoqueiro caiu bem ali na frente do mercado e ficou meia hora esperando.", 30)
	for i in 40:
		await get_tree().process_frame


func _dirigindo() -> void:
	await _pe()
	Vida.fome = 70.0
	Vida.estresse = 20.0
	Quartel.patrulha.viatura = Veiculos.criar("viatura_sw4", Transform3D(Basis.looking_at(Vector3.RIGHT), Vector3(-60, 0.1, 4)))
	Quartel.viatura.entrar(Jogo.jogador, "motorista")
	_objetivo()
	for i in 90:
		await get_tree().process_frame


func _dirigindo_marca() -> void:
	await _dirigindo()
	Interface.marcar("Rua Sabará, nº 80", Vector3(-120, 0, -170))
	for i in 40:
		await get_tree().process_frame


func _mapa_partida() -> void:
	await _pe()
	_objetivo()
	Interface.abrir_proprio("mapa")
	for i in 5:
		await get_tree().process_frame
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = true
	e.position = Interface._painel._p(-60, -170)
	Interface._painel._mapa.gui_input.emit(e)


func _operacao() -> void:
	await _dirigindo_marca()
	var p: Control = load("res://operacoes/painel.gd").new()
	Interface.registrar_hud("operacao", p, "inf_esq")
	p.set_process(false)
	p.visible = true
	p._barra.value = 60.0
	p._titulo.text = "Risco para terceiros: médio"
	p._linhas.text = "muita gente na calçada\nCerco a caminho"
	p._teclas.text = "1 passar QTH   2 pedir cerco   3 interromper"


func _aviso_folha() -> void:
	Interface.abrir_painel(Interface.folha("Boletim de ocorrência", "Polícia Militar do Estado de São Paulo · 57º BPM/M", 1640.0, 900.0))
	Interface.notificar("O BO voltou para correção. O que não bate com a caderneta está em vermelho.", "ruim")
	Interface.notificar("Este espera a vez.")


## Alguém na calçada chama a viatura: ponto amarelo no minimapa.
func _denuncia() -> void:
	await _dirigindo()
	Interface.definir_objetivo("")
	Quartel.iniciar_servico()
	Quartel.turno_atual.fim = Relogio.minutos + 1400
	Ocorrencias.adiar_radio(1 << 30)
	print("denúncia: ", Ocorrencias.rua.forcar("denuncia"))
	for i in 20:
		await get_tree().process_frame
	print("fase: ", Ocorrencias.rua.atual().get("fase", "nada"))


## O mesmo, com quem chama fora do recorte.
func _denuncia_longe() -> void:
	await _denuncia()
	var n: Node3D = Ocorrencias.rua.atual().get("npc")
	if n:
		n.global_position = Mundo.calcada_perto(Jogo.jogador.global_position + Vector3(100, 0, 8))


## Viatura andando perto do posto, com o tanque quase no fim.
func _reserva() -> void:
	await _dirigindo()
	Quartel.viatura.combustivel = 0.1
	Quartel.viatura.linear_velocity = Vector3.RIGHT * 9.0
	await get_tree().create_timer(0.3).timeout


func _tanque() -> void:
	await _dirigindo()
	Quartel.viatura.combustivel = 0.7


## Rua Itapuã para o norte: quadra à direita, farmácia e pronto-socorro adiante. Na moto da ROCAM.
func _lugares() -> void:
	await _na_rua(Vector3(128, 0.15, 90), Vector3.FORWARD)
	Quartel.patrulha.viatura = Veiculos.criar("moto_rocam", Transform3D(Basis.looking_at(Vector3.FORWARD), Vector3(122.5, 0.1, 70)))
	Quartel.viatura.entrar(Jogo.jogador, "motorista")
	for i in 90:
		await get_tree().process_frame
