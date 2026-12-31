extends PanelContainer
## Tira do rádio no canto inferior direito, com o HT guardado: a placa que a câmera pegou ou o convite para comunicar.
## Não prende tecla nenhuma além da que mostra. Quem liga e desliga é o copom.gd.

const Estilo := preload("res://interface/estilo.gd")
const LARGURA := 340.0

var _titulo := Estilo.texto("", "Visor")
var _nota := Estilo.texto("", "Visor", true)


## tecla = "" quando é só lembrete.
func _init(tecla: String = "") -> void:
	theme_type_variation = "Visor"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fundo: StyleBox = Estilo.tema().get_stylebox("panel", "Visor").duplicate()
	fundo.margens(14, 9)
	fundo.borda = 3.0
	add_theme_stylebox_override("panel", fundo)
	var fileira := Estilo.fileira(12)
	if tecla != "":
		var ficha := PanelContainer.new()
		var amarelo := Estilo.Caixa.new()
		amarelo.cor = Estilo.AMARELO
		amarelo.margens(12, 6)
		ficha.add_theme_stylebox_override("panel", amarelo)
		ficha.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ficha.add_child(Estilo.texto(tecla, "Mono"))
		fileira.add_child(ficha)
	var coluna := Estilo.coluna(0)
	_titulo.add_theme_font_override("font", Estilo.fonte(700, true))
	_nota.add_theme_font_override("font", Estilo.fonte(500))
	_nota.add_theme_font_size_override("font_size", 20)
	_nota.custom_minimum_size.x = LARGURA
	coluna.add_child(_titulo)
	coluna.add_child(_nota)
	fileira.add_child(coluna)
	add_child(fileira)
	visible = false


func mostrar(titulo: String, nota: String) -> void:
	_titulo.text = titulo
	_nota.text = nota
	visible = true
	reset_size()
