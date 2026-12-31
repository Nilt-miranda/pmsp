extends Control
## Folha de talão à esquerda da tela com páginas empilhadas. Base do menu principal, da pausa e do fim de jogo.

const Estilo := preload("res://interface/estilo.gd")
const LARGURA := 600.0

var largura := LARGURA
var _folha: PanelContainer
var _pilha: Array[Control] = []
var _alto := 0.0


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_folha = Estilo.moldura("Talao")
	add_child(_folha)


func _notification(o_que: int) -> void:
	if o_que == NOTIFICATION_RESIZED and _folha:
		_acomodar()


func _acomodar() -> void:
	# A folha tem a altura do que está escrito nela, até o limite da tela.
	var cheia := size.y - 108.0
	if not _pilha.is_empty():
		cheia = minf(cheia, maxf(300.0, _folha.get_combined_minimum_size().y + corpo_de(_pilha[-1]).get_combined_minimum_size().y + 30.0))
	_folha.size = Vector2(minf(largura, size.x - 96.0), cheia)
	_folha.position = Vector2(minf(96.0, (size.x - _folha.size.x) / 2.0), 54.0)


func _process(_delta: float) -> void:
	if _pilha.is_empty():
		return
	var h := corpo_de(_pilha[-1]).get_combined_minimum_size().y + _folha.get_combined_minimum_size().y
	if absf(h - _alto) > 0.5:
		_alto = h
		_acomodar()


## Página nova: título e nota no alto, corpo que rola, rodapé de botões. Mostra com ir().
func pagina(titulo: String, nota: String = "") -> VBoxContainer:
	var v := Estilo.coluna(12)
	v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	if titulo != "":
		var cab := Estilo.coluna(0)
		cab.add_child(Estilo.texto(titulo, "Titulo", true))
		if nota != "":
			cab.add_child(Estilo.texto(nota, "Nota", true))
		v.add_child(cab)
		var traco := ColorRect.new()
		traco.color = Estilo.TINTA
		traco.custom_minimum_size.y = 3
		v.add_child(traco)
	var r := ScrollContainer.new()
	r.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	r.size_flags_vertical = Control.SIZE_EXPAND_FILL
	r.follow_focus = true
	v.add_child(r)
	var corpo := Estilo.coluna(0)
	corpo.size_flags_vertical = Control.SIZE_EXPAND_FILL
	r.add_child(corpo)
	var rodape := Estilo.fileira(14)
	v.add_child(rodape)
	v.set_meta("corpo", corpo)
	v.set_meta("rodape", rodape)
	return v


func corpo_de(p: Control) -> VBoxContainer:
	return p.get_meta("corpo")


func rodape_de(p: Control) -> HBoxContainer:
	return p.get_meta("rodape")


## Número da versão no rodapé: o mesmo do project.godot, no menu e na pausa.
func por_versao(p: Control) -> void:
	rodape_de(p).add_child(Estilo.texto("Versão %s" % ProjectSettings.get_setting("application/config/version"), "Nota"))


func ir(p: Control) -> void:
	if not _pilha.is_empty():
		_pilha[-1].visible = false
		rodape_de(p).add_child(Estilo.botao("Voltar", func(): voltar()))
	_pilha.append(p)
	_folha.add_child(p)
	_acomodar()
	Interface.som("ui_papel")
	Interface.focar_primeiro(p)


## Volta uma página. false = já estava na primeira.
func voltar() -> bool:
	if na_primeira():
		return false
	var p: Control = _pilha.pop_back()
	_folha.remove_child(p)
	p.queue_free()
	_pilha[-1].visible = true
	Interface.som("ui_papel")
	Interface.focar_primeiro(_pilha[-1])
	return true


func na_primeira() -> bool:
	return _pilha.size() <= 1


## Pergunta simples dentro do próprio caderno.
func conferir_antes(titulo: String, texto: String, rotulo: String, acao: Callable) -> void:
	var p := pagina(titulo)
	corpo_de(p).add_child(Estilo.texto(texto, "", true))
	rodape_de(p).add_child(Estilo.botao(rotulo, acao))
	ir(p)
