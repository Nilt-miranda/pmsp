extends VBoxContainer
## App "190" do celular: o jogador de folga chama a PM ou avisa de um carro suspeito.

const Estilo := preload("res://interface/estilo.gd")
const MOTIVOS := [
	["Roubo ou assalto agora", "roubo em andamento", 3],
	["Alguém está me ameaçando", "ameaça a policial de folga", 3],
	["Briga ou agressão", "briga em via pública", 2],
	["Som alto ou bagunça", "perturbação de sossego", 1],
]


func _ready() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 12)
	_inicio()


func _limpar() -> void:
	for f in get_children():
		f.queue_free()


func _inicio() -> void:
	_limpar()
	add_child(Estilo.texto("Polícia Militar", "Titulo"))
	if Quartel.em_servico:
		add_child(Estilo.texto("De serviço, fale com o COPOM pelo rádio (Q).", "", true))
		return
	add_child(Estilo.texto("Você está em %s." % Mundo.endereco_em(Copom.posicao_jogador()), "", true))
	for m in MOTIVOS:
		add_child(Estilo.botao(m[0], _chamar.bind(m[1], m[2]), "BotaoLinha"))
	var carros := _carros_perto()
	if not carros.is_empty():
		add_child(Estilo.texto("Consultar placa", "Subtitulo"))
	for c in carros:
		add_child(Estilo.botao("%s, %s" % [str(c.ficha.placa), Copom.descrever(c.ficha)], _placa.bind(str(c.ficha.placa)), "BotaoLinha"))


func _carros_perto() -> Array:
	if Jogo.jogador == null or Mundo.em_interior():
		return []
	var aqui: Vector3 = Jogo.jogador.global_position
	var lista: Array = Veiculos.perto(aqui, 18.0).filter(func(v: Node3D) -> bool:
		return v != Jogo.jogador.veiculo and v.get("ficha") is Dictionary and str(v.ficha.get("placa", "")) != "")
	lista.sort_custom(func(x: Node3D, y: Node3D) -> bool: return x.global_position.distance_to(aqui) < y.global_position.distance_to(aqui))
	return lista.slice(0, 3)


func _chamar(motivo: String, prioridade: int) -> void:
	_aguardar("Chamando...")
	var p: Dictionary = await Copom.ligar_190(motivo, Copom.posicao_jogador(), prioridade)
	if not is_inside_tree() or p.is_empty():
		return
	var texto := "Viatura a caminho. Uns %d minutos." % Copom.apoio.falta(p)
	if p.estado == "espera":
		texto = "Chamado registrado. Sem viatura livre agora."
	elif p.estado == "negado":
		texto = "Chamado registrado, sem previsão de viatura."
	_resultado(texto)


func _placa(placa: String) -> void:
	_aguardar("Verificando %s..." % placa)
	var r: Dictionary = await Copom.consultar_placa(placa)
	if not is_inside_tree() or r.is_empty():
		return
	if not r.consta:
		_resultado("%s não consta no sistema." % placa)
	elif r.get("situacao") in ["roubado", "furtado"]:
		_resultado("%s tem queixa de %s. Não aborde sozinho." % [placa, "roubo" if r.situacao == "roubado" else "furto"])
	else:
		_resultado("%s sem queixa." % placa)


func _aguardar(texto: String) -> void:
	_limpar()
	add_child(Estilo.texto("190", "Titulo"))
	add_child(Estilo.texto(texto, "", true))


func _resultado(texto: String) -> void:
	_aguardar(texto)
	add_child(Estilo.botao("Voltar", _inicio))
