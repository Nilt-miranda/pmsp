extends PanelContainer
## Peça do HUD: prancheta da blitz ou situação da perseguição. Só aparece durante a operação.

const Estilo := preload("res://interface/estilo.gd")
const CORES := {"baixo": Color("#9BC27E"), "medio": Color("#E3B23C"), "alto": Color("#B3202A")}

var _titulo: Label
var _linhas: Label
var _teclas: Label
var _barra: ProgressBar
var _cheio: StyleBoxFlat
var _t := 0.0


func _init() -> void:
	theme = Estilo.tema()
	theme_type_variation = "Asfalto"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var col := Estilo.coluna(4)
	add_child(col)
	_titulo = Estilo.texto("", "ClaroForte")
	col.add_child(_titulo)
	_barra = ProgressBar.new()
	_barra.show_percentage = false
	_barra.custom_minimum_size = Vector2(300, 12)
	_cheio = StyleBoxFlat.new()
	_barra.add_theme_stylebox_override("fill", _cheio)
	var fundo := StyleBoxFlat.new()
	fundo.bg_color = Color(1, 1, 1, 0.14)
	_barra.add_theme_stylebox_override("background", fundo)
	col.add_child(_barra)
	_linhas = Estilo.texto("", "MonoClaro")
	_linhas.add_theme_font_size_override("font_size", 20)
	col.add_child(_linhas)
	_teclas = Estilo.texto("", "NotaClara")
	col.add_child(_teclas)
	visible = false


func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.15
	var p: Node = Operacoes.perseguicao()
	var b: Node = Operacoes.controle()
	if p and p.fase == "fuga":
		_mostrar_perseguicao(p)
	elif Operacoes.atual == "blitz" and b and b.fase == "fluxo":
		_mostrar_blitz(b)
	else:
		visible = false


func _mostrar_perseguicao(p: Node) -> void:
	visible = true
	_barra.visible = true
	_barra.value = p.risco.valor
	_cheio.bg_color = CORES[p.risco.nivel]
	_titulo.text = "Risco para terceiros: %s" % {"baixo": "baixo", "medio": "médio", "alto": "alto"}[p.risco.nivel]
	var extra := {"": "", "pedido": "Cerco a caminho", "armado": "Cerco montado à frente"}
	var linhas: Array[String] = []
	if not p.risco.motivos.is_empty():
		linhas.append(", ".join(p.risco.motivos))
	if extra.get(p.cerco, "") != "":
		linhas.append(extra[p.cerco])
	_linhas.text = "\n".join(linhas)
	_linhas.visible = not linhas.is_empty()
	_teclas.text = "1 passar QTH   2 pedir cerco   3 interromper"


func _mostrar_blitz(b: Node) -> void:
	visible = true
	_barra.visible = false
	_titulo.text = "Prancheta: queixa de roubo"
	_linhas.visible = true
	_linhas.text = "\n".join(b.prancheta)
	if not b.candidato.is_empty() and b.na_baia.is_empty() and not b.ocupado:
		_teclas.text = "F  mandar encostar"
	else:
		_teclas.text = "Blitz até 01h"
