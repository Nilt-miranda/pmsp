extends Control
## Tela de jogo: hora, objetivo e marca em cima; minimapa e condição do policial embaixo, à esquerda; avisos à direita.

const Estilo := preload("res://interface/estilo.gd")
const Faixa := preload("res://interface/faixa.gd")
const Minimapa := preload("res://interface/minimapa.gd")
const Barras := preload("res://interface/barras.gd")
const Medidor := preload("res://interface/medidor.gd")
const MAX_AVISOS := 4
## Distância em que a marca do mapa se dá por alcançada (de carro, para-se na rua, longe da porta).
const CHEGOU_A_PE := 6.0
const CHEGOU_DE_CARRO := 18.0
const PE_DAS_FALAS := 48.0

var _hora: Label
var _data: Label
var _objetivo: Faixa
var _marca: Faixa
var _canto: VBoxContainer ## minimapa e barras
var _minimapa := Minimapa.new()
var _barras := Barras.new()
var _medidor := Medidor.new()
var _avisos: VBoxContainer
var _fila: Array[Dictionary] = []
var _legendas: VBoxContainer
var _dica: HBoxContainer
var _dica_texto: Label
var _dica_tecla: Label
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

	_objetivo = Faixa.new(Estilo.TINTA)
	esq.add_child(_objetivo)
	_marca = Faixa.new(Minimapa.CANETA, "Sua marca")
	esq.add_child(_marca)

	_zona("sup_dir", Control.PRESET_TOP_RIGHT)
	_canto = VBoxContainer.new()
	_canto.add_theme_constant_override("separation", 0)
	_canto.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_canto.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canto.add_child(_medidor)
	_canto.add_child(_minimapa)
	_canto.add_child(_barras)
	_zona("inf_esq", Control.PRESET_BOTTOM_LEFT).add_child(_canto)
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
	baixo.offset_top = -PE_DAS_FALAS
	baixo.offset_bottom = -PE_DAS_FALAS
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


## Os avisos moram numa camada acima dos painéis: folha larga não cobre o texto deles.
func por_avisos_em(camada: Control) -> void:
	_avisos.reparent(camada, false)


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
	if zona == "inf_esq":
		alvo.move_child(_canto, -1) # o minimapa não sai do lugar: o resto empilha em cima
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
	_objetivo.escrever(texto)


func texto_objetivo() -> String:
	return _objetivo.texto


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
	# Fala comprida não entra por cima do minimapa (esquerda) nem do rádio (direita), nem com o texto grande.
	var livre := minf(get_viewport_rect().size.x - 2.0 * (Minimapa.TAMANHO.x + 60.0), 940.0)
	livre -= 50.0 + (_largura(quem, 400.0, 700, radio) if quem != "" else 0.0)
	t.custom_minimum_size.x = _largura(texto, maxf(livre, 300.0), 500, radio)
	f.add_child(t)
	p.add_child(f)
	p.set_meta("resta", segundos)
	_legendas.add_child(p)


## Da borda de baixo da tela ao topo das falas (e da dica de tecla, se houver). 0 = nada ali.
func altura_das_falas() -> float:
	var h := _legendas.get_combined_minimum_size().y
	if _dica.visible:
		h += _dica.get_combined_minimum_size().y + 14.0
	return h + PE_DAS_FALAS if h > 0.0 else 0.0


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
	_avisos.visible = is_visible_in_tree()
	# Com folha ou pergunta aberta, um aviso por vez: aparece por cima sem tapar a leitura. Os outros esperam.
	var maximo := 1 if Interface.painel_aberto() else MAX_AVISOS
	while not _fila.is_empty() and _avisos.get_child_count() < maximo:
		_novo_aviso(_fila.pop_front())
	for p in _avisos.get_children() + _legendas.get_children():
		if p.get_parent() == _avisos:
			p.visible = p.get_index() < maximo
			if not p.visible:
				continue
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
	_apontar_faixas()
	var v: Variant = Jogo.jogador.get("veiculo") if is_instance_valid(Jogo.jogador) else null
	_medidor.atualizar(v if is_instance_valid(v) else null, delta)


## Posição atual do destino: Vector3 ou null.
func ponto_destino() -> Variant:
	if typeof(destino) == TYPE_OBJECT:
		return destino.global_position if is_instance_valid(destino) and destino is Node3D and destino.is_inside_tree() else null
	return destino if destino is Vector3 else null


func _apontar_faixas() -> void:
	var m: Dictionary = Interface.marca
	_marca.escrever(m.get("nome", ""))
	var alvo: Variant = ponto_destino()
	var cam := get_viewport().get_camera_3d()
	if not is_instance_valid(Jogo.jogador) or cam == null or Mundo.interior_atual != "":
		_objetivo.apontar(null)
		_marca.apontar(null)
		return
	var eu: Vector3 = Jogo.jogador.global_position
	var frente := -cam.global_basis.z
	_objetivo.apontar(alvo - eu if alvo != null else null, frente)
	if m.is_empty():
		return
	_marca.apontar(m.pos - eu, frente)
	var perto := CHEGOU_DE_CARRO if is_instance_valid(Jogo.jogador.get("veiculo")) else CHEGOU_A_PE
	for p: Vector3 in [m.pos, m.chegada]:
		if Vector2(p.x - eu.x, p.z - eu.z).length() < perto:
			Interface.notificar("Você chegou: " + m.nome)
			Interface.marcar("", null)
			return
