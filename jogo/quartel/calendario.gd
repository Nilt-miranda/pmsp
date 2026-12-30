extends VBoxContainer
## Folha da escala: mês em grade, com os turnos do Relogio. Serve ao ponto `escala` e ao celular.

const Estilo := preload("res://interface/estilo.gd")
const SEMANA := ["D", "S", "T", "Q", "Q", "S", "S"]
const MARCA := {"cumprido": "ok", "falta": "falta", "abandono": "falta", "dispensado": "disp."}

var desloc := 0
var compacto := false
var _titulo: Label
var _grade: GridContainer
var _rodape: Label


func _init(estreito: bool = false) -> void:
	compacto = estreito
	add_theme_constant_override("separation", 12)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var topo := Estilo.fileira(12)
	add_child(topo)
	topo.add_child(Estilo.botao("<", func() -> void: _mudar(-1)))
	_titulo = Estilo.texto("", "Subtitulo")
	_titulo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	topo.add_child(_titulo)
	topo.add_child(Estilo.botao(">", func() -> void: _mudar(1)))
	_grade = GridContainer.new()
	_grade.columns = 7
	_grade.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grade.add_theme_constant_override("h_separation", 4)
	_grade.add_theme_constant_override("v_separation", 4)
	add_child(_grade)
	_rodape = Estilo.texto("", "Nota", true)
	add_child(_rodape)


func _ready() -> void:
	_mudar(0)


func _mudar(passo: int) -> void:
	desloc = clampi(desloc + passo, -2, 6)
	var m: Dictionary = Quartel.escala.mes(Relogio.minutos, desloc)
	_titulo.text = "%s de %d" % [m.nome.capitalize(), m.ano]
	Estilo.limpar(_grade)
	for s: String in SEMANA:
		var l := Estilo.texto(s, "Nota")
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_grade.add_child(l)
	for i in int(m.dias[0].semana):
		_grade.add_child(Control.new())
	for d: Dictionary in m.dias:
		_grade.add_child(_celula(d))
	var p: Dictionary = Quartel.proximo_turno()
	_rodape.text = "Escala %s. Próximo turno: %s." % [Quartel.tipo_escala, Quartel.escala.texto_turno(p)]


func _celula(d: Dictionary) -> Control:
	var caixa := PanelContainer.new()
	caixa.custom_minimum_size = Vector2(56 if compacto else 112, 62 if compacto else 84)
	caixa.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var fundo := StyleBoxFlat.new()
	fundo.bg_color = Estilo.PAPEL_ESCURO if d.turnos.is_empty() else Estilo.MANILA
	fundo.border_color = Estilo.TINTA if d.hoje else Estilo.LINHA
	fundo.set_border_width_all(3 if d.hoje else 1)
	fundo.set_content_margin_all(4)
	caixa.add_theme_stylebox_override("panel", fundo)
	var v := Estilo.coluna(0)
	caixa.add_child(v)
	v.add_child(Estilo.texto(str(d.dia)))
	for t: Dictionary in d.turnos:
		var horas := "%02d–%02d" % [(t.inicio % 1440) / 60, (t.fim % 1440) / 60]
		var l := Estilo.texto(MARCA.get(t.situacao, horas), "Nota")
		if t.situacao in ["falta", "abandono"]:
			l.add_theme_color_override("font_color", Estilo.VERMELHO)
		elif t.posto == "blitz" and t.situacao == "previsto":
			l.text = "blitz" if compacto else "blitz " + horas
		v.add_child(l)
	return caixa
