extends Control
## Tela de jogo quase vazia: hora, objetivo, avisos e, só quando importam, as necessidades.

const Estilo := preload("res://interface/estilo.gd")
const MAX_AVISOS := 4

var _hora: Label
var _data: Label
var _objetivo: PanelContainer
var _objetivo_texto: Label
var _objetivo_atual := ""
var _distancia: Label
var _seta: Control
var _angulo := 0.0
var _avisos: VBoxContainer
var _fila: Array[Dictionary] = []
var _legendas: VBoxContainer
var _dica: HBoxContainer
var _dica_texto: Label
var _dica_tecla: Label
var _necessidades: VBoxContainer
var _placa: PanelContainer
var _placa_texto: Label
var _placa_mov: Tween
var _zonas := {}
var _hud := {}
var _partes: Control ## some com painel aberto; os avisos continuam.
var destino: Variant = null


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_partes = Control.new()
	_partes.set_anchors_preset(Control.PRESET_FULL_RECT)
	_partes.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_partes)

	var esq := _zona("sup_esq", Control.PRESET_TOP_LEFT)
	var rel := Estilo.moldura("Visor")
	rel.add_theme_stylebox_override("panel", _visor_pequeno())
	rel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var fr := Estilo.fileira(14)
	_hora = Estilo.texto("", "Visor")
	_hora.add_theme_font_override("font", Estilo.fonte(700, true))
	_hora.add_theme_font_size_override("font_size", 30)
	_data = Estilo.texto("", "Visor")
	_data.add_theme_font_size_override("font_size", 20)
	_data.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	fr.add_child(_hora)
	fr.add_child(_data)
	rel.add_child(fr)
	esq.add_child(rel)

	_objetivo = Estilo.moldura("Papel")
	_objetivo.add_theme_stylebox_override("panel", _papel_pequeno(14, 9))
	_objetivo.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_objetivo.visible = false
	var ob := Estilo.fileira(12)
	_seta = Control.new()
	_seta.custom_minimum_size = Vector2(44, 44)
	_seta.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_seta.draw.connect(_desenhar_seta)
	ob.add_child(_seta)
	var ot := Estilo.coluna(0)
	_objetivo_texto = Estilo.texto("", "Forte", true)
	_distancia = Estilo.texto("", "Nota")
	ot.add_child(_objetivo_texto)
	ot.add_child(_distancia)
	ob.add_child(ot)
	_objetivo.add_child(ob)
	esq.add_child(_objetivo)

	_zona("sup_dir", Control.PRESET_TOP_RIGHT)
	_necessidades = VBoxContainer.new()
	_necessidades.add_theme_constant_override("separation", 6)
	_zona("inf_esq", Control.PRESET_BOTTOM_LEFT).add_child(_necessidades)
	_zona("inf_dir", Control.PRESET_BOTTOM_RIGHT)
	var centro := CenterContainer.new()
	centro.set_anchors_preset(Control.PRESET_FULL_RECT)
	centro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_partes.add_child(centro)
	_zonas.centro = centro

	# Coluna inferior central: dica da tecla e, abaixo, as falas.
	var baixo := VBoxContainer.new()
	baixo.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	baixo.grow_horizontal = Control.GROW_DIRECTION_BOTH
	baixo.grow_vertical = Control.GROW_DIRECTION_BEGIN
	baixo.offset_top = -48
	baixo.offset_bottom = -48
	baixo.add_theme_constant_override("separation", 14)
	baixo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(baixo)
	_dica = HBoxContainer.new()
	_dica.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_dica.add_theme_constant_override("separation", 0)
	_dica.visible = false
	var tecla := PanelContainer.new()
	var ct := Estilo.Caixa.new()
	ct.cor = Estilo.AMARELO
	ct.margens(14, 10)
	tecla.add_theme_stylebox_override("panel", ct)
	_dica_tecla = Estilo.texto("E", "Mono")
	tecla.add_child(_dica_tecla)
	_dica.add_child(tecla)
	_dica_texto = Estilo.texto("", "Claro")
	_dica.add_child(Estilo.moldura("Asfalto", _dica_texto))
	baixo.add_child(_dica)
	_legendas = VBoxContainer.new()
	_legendas.add_theme_constant_override("separation", 4)
	_legendas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	baixo.add_child(_legendas)

	# Placa de rua ao trocar de bairro.
	_placa = Estilo.moldura("Placa")
	_placa.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_placa.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_placa.offset_top = 36
	_placa_texto = Estilo.texto("", "TituloClaro")
	_placa_texto.add_theme_font_size_override("font_size", 32)
	_placa.add_child(_placa_texto)
	_placa.modulate.a = 0.0
	_partes.add_child(_placa)

	_avisos = VBoxContainer.new()
	_avisos.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_avisos.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_avisos.offset_left = -36
	_avisos.offset_right = -36
	_avisos.offset_top = 32
	_avisos.add_theme_constant_override("separation", 10)
	_avisos.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_avisos)


func _visor_pequeno() -> StyleBox:
	var c: StyleBox = Estilo.tema().get_stylebox("panel", "Visor").duplicate()
	c.margens(14, 7)
	c.borda = 3.0
	return c


func _papel_pequeno(h: float, v: float) -> StyleBox:
	var c: StyleBox = Estilo.tema().get_stylebox("panel", "Papel").duplicate()
	c.margens(h, v)
	c.sombra = 4.0
	return c


func _zona(id: String, canto: Control.LayoutPreset) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.set_anchors_preset(canto)
	var dir := id.ends_with("dir")
	var inf := id.begins_with("inf")
	v.grow_horizontal = Control.GROW_DIRECTION_BEGIN if dir else Control.GROW_DIRECTION_END
	v.grow_vertical = Control.GROW_DIRECTION_BEGIN if inf else Control.GROW_DIRECTION_END
	v.offset_left = -36.0 if dir else 36.0
	v.offset_right = v.offset_left
	v.offset_top = -32.0 if inf else 32.0
	v.offset_bottom = v.offset_top
	v.add_theme_constant_override("separation", 12)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_partes.add_child(v)
	_zonas[id] = v
	return v


# ---------- Uso pela interface ----------

func mostrar_partes(sim: bool) -> void:
	_partes.visible = sim


func registrar(id: String, controle: Control, zona: String) -> void:
	remover(id)
	var alvo: Control = _zonas.get(zona, _zonas.sup_esq)
	if controle.get_parent():
		controle.reparent(alvo, false)
	else:
		alvo.add_child(controle)
	if zona.ends_with("dir"):
		controle.size_flags_horizontal = Control.SIZE_SHRINK_END
	_hud[id] = controle


func remover(id: String) -> void:
	if _hud.has(id) and is_instance_valid(_hud[id]):
		_hud[id].get_parent().remove_child(_hud[id])
		_hud[id].queue_free()
	_hud.erase(id)


func mostrar_dica(texto: String, tecla: String) -> void:
	if texto != "" and (_dica_texto.text != texto or _dica_tecla.text != tecla):
		_dica_texto.text = texto
		_dica_tecla.text = tecla
	_dica.set_meta("quer", texto != "")


func objetivo(texto: String, para: Variant) -> void:
	destino = para
	_objetivo_atual = texto
	_escrever_objetivo(texto)


func _escrever_objetivo(texto: String) -> void:
	var novo := texto != "" and texto != _objetivo_texto.text
	_objetivo_texto.text = texto
	_objetivo.visible = texto != ""
	_objetivo_texto.custom_minimum_size.x = _largura(texto, 380.0)
	_objetivo.reset_size()
	if novo and is_inside_tree():
		_objetivo.modulate.a = 0.0
		create_tween().tween_property(_objetivo, "modulate:a", 1.0, 0.4)


func texto_objetivo() -> String:
	return _objetivo_atual


func bairro(nome: String) -> void:
	_placa_texto.text = nome
	_placa.reset_size()
	if _placa_mov:
		_placa_mov.kill()
	_placa_mov = create_tween()
	_placa_mov.tween_property(_placa, "modulate:a", 1.0, 0.3)
	_placa_mov.tween_interval(2.6)
	_placa_mov.tween_property(_placa, "modulate:a", 0.0, 0.6)


func avisar(texto: String, tipo: String) -> void:
	for p in _avisos.get_children():
		if p.get_meta("texto") == texto and not p.get_meta("saindo", false):
			p.set_meta("resta", _duracao(texto))
			return
	for f in _fila:
		if f.texto == texto:
			return
	_fila.append({"texto": texto, "tipo": tipo})


func limpar() -> void:
	_fila.clear()
	Estilo.limpar(_avisos)
	Estilo.limpar(_legendas)
	objetivo("", null)
	mostrar_dica("", "E")
	if _placa_mov:
		_placa_mov.kill()
	_placa.modulate.a = 0.0


func avisos_visiveis() -> int:
	return _avisos.get_child_count()


func legenda(quem: String, texto: String, segundos: float, radio: bool) -> void:
	while _legendas.get_child_count() >= 3:
		var velha := _legendas.get_child(0)
		_legendas.remove_child(velha)
		velha.queue_free()
	var p := Estilo.moldura("Visor" if radio else "Asfalto")
	if radio:
		p.add_theme_stylebox_override("panel", _visor_pequeno())
	p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var f := Estilo.fileira(12)
	if quem != "":
		var q := Estilo.texto(quem, "Visor" if radio else "ClaroForte")
		if radio:
			q.add_theme_font_override("font", Estilo.fonte(700, true))
		q.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		f.add_child(q)
	var t := Estilo.texto(texto, "Visor" if radio else "Claro", true)
	t.custom_minimum_size.x = _largura(texto, 820.0, 500, radio)
	f.add_child(t)
	p.add_child(f)
	p.set_meta("resta", segundos)
	_legendas.add_child(p)


func _largura(texto: String, maxima: float, peso: int = 700, mono: bool = false) -> float:
	return minf(Estilo.fonte(peso, mono).get_multiline_string_size(texto, HORIZONTAL_ALIGNMENT_LEFT, -1, Estilo.T_TEXTO).x + 6.0, maxima)


func _duracao(texto: String) -> float:
	return clampf(2.5 + texto.length() * 0.05, 3.5, 9.0)


func _novo_aviso(a: Dictionary) -> void:
	var radio: bool = a.tipo == "radio"
	var p := Estilo.moldura("Visor" if radio else "Papel")
	var c := _visor_pequeno() if radio else _papel_pequeno(20, 11)
	if not radio:
		c.tarja = 8.0
		c.cor_tarja = {"bom": Color("#4F7A3A"), "ruim": Estilo.VERMELHO}.get(a.tipo, Estilo.TINTA)
		c.content_margin_left = 26
	p.add_theme_stylebox_override("panel", c)
	p.size_flags_horizontal = Control.SIZE_SHRINK_END
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var t := Estilo.texto(a.texto, "Visor" if radio else "Forte", true)
	t.custom_minimum_size.x = _largura(a.texto, 440.0, 700, radio)
	p.add_child(t)
	p.set_meta("texto", a.texto)
	p.set_meta("resta", _duracao(a.texto))
	p.modulate.a = 0.0
	_avisos.add_child(p)
	create_tween().tween_property(p, "modulate:a", 1.0, 0.18)
	if not radio:
		Interface.som("notificacao_ruim" if a.tipo == "ruim" else "notificacao")


func _process(delta: float) -> void:
	while not _fila.is_empty() and _avisos.get_child_count() < MAX_AVISOS:
		_novo_aviso(_fila.pop_front())
	for p in _avisos.get_children() + _legendas.get_children():
		if p.get_meta("saindo", false):
			continue
		var r := float(p.get_meta("resta")) - delta
		p.set_meta("resta", r)
		if r <= 0.0:
			p.set_meta("saindo", true)
			var tw := create_tween()
			tw.tween_property(p, "modulate:a", 0.0, 0.25)
			tw.tween_callback(p.queue_free)
	_dica.visible = _dica.get_meta("quer", false) and Jogo.controle_livre()
	if not _partes.is_visible_in_tree():
		return
	_hora.text = Relogio.texto_hora()
	_data.text = Relogio.texto_data()
	_zonas.inf_dir.visible = not Interface.radio_na_tela()
	_atualizar_necessidades()
	_atualizar_seta()


## Só o que está ruim agora, com o texto que a Vida manda.
func _atualizar_necessidades() -> void:
	var vida := get_node_or_null("/root/Vida")
	var lista: Array = vida.alertas() if vida and vida.has_method("alertas") else []
	if _necessidades.get_meta("lista", []) == lista:
		return
	_necessidades.set_meta("lista", lista.duplicate(true))
	Estilo.limpar(_necessidades)
	for a in lista:
		var p := Estilo.moldura("Asfalto")
		p.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		if a.get("grave", false):
			var c: StyleBox = Estilo.tema().get_stylebox("panel", "Asfalto").duplicate()
			c.tarja = 8.0
			c.cor_tarja = Estilo.VERMELHO
			c.content_margin_left = 24
			p.add_theme_stylebox_override("panel", c)
		p.add_child(Estilo.texto(a.texto, "ClaroForte" if a.get("grave", false) else "Claro"))
		_necessidades.add_child(p)


## Posição atual do destino: Vector3 ou null.
func ponto_destino() -> Variant:
	if typeof(destino) == TYPE_OBJECT:
		return destino.global_position if is_instance_valid(destino) and destino is Node3D and destino.is_inside_tree() else null
	return destino if destino is Vector3 else null


func _atualizar_seta() -> void:
	var p: Variant = ponto_destino()
	# Sem objetivo, vale a marca que o jogador fez no mapa.
	if _objetivo_atual == "":
		var m: Dictionary = Interface.marca
		if _objetivo_texto.text != m.get("nome", ""):
			_escrever_objetivo(m.get("nome", ""))
		p = m.get("pos")
	var cam := get_viewport().get_camera_3d()
	var tem: bool = p != null and is_instance_valid(Jogo.jogador) and cam != null and Mundo.interior_atual == ""
	_seta.visible = tem
	_distancia.visible = tem
	if not tem:
		return
	var d: Vector3 = p - Jogo.jogador.global_position
	d.y = 0.0
	var frente := -cam.global_basis.z
	_angulo = Vector2(d.x, d.z).angle() - Vector2(frente.x, frente.z).angle()
	_seta.queue_redraw()
	var metros := d.length()
	_distancia.text = "No local" if metros < 8.0 else "%d m" % (int(metros / 5.0) * 5)
	if _objetivo_atual == "" and metros < 6.0:
		Interface.marcar("", null)


func _desenhar_seta() -> void:
	var c := _seta.size / 2.0
	_seta.draw_arc(c, 20.0, 0, TAU, 32, Estilo.TINTA, 2.0, true)
	var pts := PackedVector2Array()
	for v in [Vector2(0, -15), Vector2(9, 9), Vector2(0, 4), Vector2(-9, 9)]:
		pts.append(c + v.rotated(_angulo))
	_seta.draw_colored_polygon(pts, Estilo.TINTA)
