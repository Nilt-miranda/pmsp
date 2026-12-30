extends Control
## Pasta funcional do policial: orelhas de papel manila, uma por aba registrada em Interface.registrar_aba_ficha().

const Estilo := preload("res://interface/estilo.gd")

var _pasta: VBoxContainer
var _abas: HBoxContainer
var _miolo: ScrollContainer
var _atual := "identificacao"


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)


func _ready() -> void:
	_pasta = Estilo.coluna(-8)
	add_child(_pasta)
	var rolo := ScrollContainer.new()
	rolo.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	rolo.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	rolo.follow_focus = true
	rolo.custom_minimum_size.y = 58
	_pasta.add_child(rolo)
	_abas = Estilo.fileira(4)
	rolo.add_child(_abas)
	var papel := Estilo.moldura("Papel")
	papel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_pasta.add_child(papel)
	_miolo = ScrollContainer.new()
	_miolo.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_miolo.follow_focus = true
	papel.add_child(_miolo)
	_mostrar(_atual)
	_pasta.minimum_size_changed.connect(_acomodar, CONNECT_DEFERRED)
	_acomodar()


func _notification(o_que: int) -> void:
	if o_que == NOTIFICATION_RESIZED and _pasta:
		_acomodar()


func _acomodar() -> void:
	_pasta.size = Vector2(minf(1110.0, size.x - 48.0), minf(790.0, size.y - 48.0))
	_pasta.position = ((size - _pasta.size) / 2.0).round()


func _lista() -> Dictionary:
	var d := {"identificacao": {"nome": "Identificação", "criar": _identificacao}}
	d.merge(Interface.abas_ficha())
	return d


func _mostrar(id: String) -> void:
	_atual = id
	Estilo.limpar(_abas)
	Estilo.limpar(_miolo)
	var lista := _lista()
	var botao: Button
	for chave: String in lista:
		var b := Estilo.botao(lista[chave].nome, _mostrar.bind(chave), "AbaAtual" if chave == id else "Aba")
		b.name = chave
		_abas.add_child(b)
		if chave == id:
			botao = b
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_right", 14)
	m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var c: Control = lista[id].criar.call()
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m.add_child(c)
	_miolo.add_child(m)
	await get_tree().process_frame
	if is_instance_valid(botao) and botao.is_inside_tree():
		botao.grab_focus()


func _identificacao() -> Control:
	var h := Estilo.fileira(32)
	var esq := Estilo.coluna(10)
	esq.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	esq.add_child(_retrato())
	esq.add_child(Estilo.etiqueta("RE 57%04d" % (absi(Jogo.nome_guerra.hash()) % 10000)))
	h.add_child(esq)
	var c := Estilo.coluna(10)
	h.add_child(c)
	c.add_child(Estilo.texto("Sd PM %s" % Jogo.nome_guerra.capitalize(), "Titulo", true))
	c.add_child(Estilo.texto("Polícia Militar do Estado de São Paulo", "Nota", true))
	var carreira: Node = Interface.sistema("Carreira")
	var quartel: Node = Interface.sistema("Quartel")
	var vida: Node = Interface.sistema("Vida")
	var l1 := Estilo.fileira(24)
	l1.add_child(Estilo.campo("Unidade", Dados.lugar("batalhao").nome))
	if carreira:
		l1.add_child(Estilo.campo("Função", {"P3": "3º homem", "P2": "2º homem", "motorista": "Motorista", "encarregado": "Encarregado", "rocam": "ROCAM"}.get(carreira.funcao, carreira.funcao)))
	c.add_child(l1)
	var l2 := Estilo.fileira(24)
	if quartel:
		l2.add_child(Estilo.campo("Escala", quartel.tipo_escala))
		var t: Dictionary = quartel.turno_atual if quartel.em_servico else quartel.proximo_turno()
		if t.has("inicio"):
			l2.add_child(Estilo.campo("Em serviço até" if quartel.em_servico else "Próximo serviço", _quando(int(t.fim if quartel.em_servico else t.inicio))))
	c.add_child(l2)
	var l3 := Estilo.fileira(24)
	l3.add_child(Estilo.campo("Dias desde a apresentação", str(Relogio.dia() + 1)))
	if carreira:
		l3.add_child(Estilo.campo("Ocorrências atendidas", str(carreira.ocorrencias_atendidas)))
	c.add_child(l3)
	var situacao := str(carreira.get("situacao")) if carreira else ""
	if situacao in ["detido", "afastado"]:
		c.add_child(Estilo.carimbo(situacao.capitalize()))
	if vida:
		c.add_child(Estilo.campo("Dinheiro", ("R$ %.2f" % vida.dinheiro).replace(".", ",")))
	return h


func _quando(minutos: int) -> String:
	var d := Time.get_datetime_dict_from_unix_time(Relogio.INICIO_UNIX + minutos * 60)
	return "%s, %02d/%02d, %02d:%02d" % [Relogio.DIAS_SEMANA[d.weekday], d.day, d.month, d.hour, d.minute]


## Foto 3x4 tirada do próprio modelo.
func _retrato() -> Control:
	var caixa := SubViewportContainer.new()
	caixa.custom_minimum_size = Vector2(222, 296)
	caixa.stretch = true
	caixa.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var v := SubViewport.new()
	v.own_world_3d = true
	v.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	v.msaa_3d = Viewport.MSAA_4X
	caixa.add_child(v)
	var amb := WorldEnvironment.new()
	amb.environment = Environment.new()
	amb.environment.background_mode = Environment.BG_COLOR
	amb.environment.background_color = Color("#C9CDCB")
	amb.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	amb.environment.ambient_light_color = Color.WHITE
	amb.environment.ambient_light_energy = 0.55
	v.add_child(amb)
	var luz := DirectionalLight3D.new()
	luz.rotation_degrees = Vector3(-35, 25, 0)
	luz.light_energy = 0.9
	v.add_child(luz)
	var corpo: Node3D = load("res://jogador/modelos/policial.glb").instantiate()
	v.add_child(corpo)
	Interface.por_tarja(corpo, Jogo.nome_guerra)
	var anim: AnimationPlayer = corpo.find_child("AnimationPlayer", true, false)
	if anim and anim.has_animation("Parado"):
		anim.play("Parado")
		anim.seek(0.0, true)
		anim.pause()
	var cam := Camera3D.new()
	cam.fov = 22.0
	v.add_child(cam)
	cam.position = Vector3(0, 1.62, 1.75)
	cam.rotation_degrees.x = -2.0
	var moldura := PanelContainer.new()
	var c := Estilo.Caixa.new()
	c.cor = Color.WHITE
	c.sombra = 3.0
	c.margens(8, 8)
	moldura.add_theme_stylebox_override("panel", c)
	moldura.add_child(caixa)
	return moldura
