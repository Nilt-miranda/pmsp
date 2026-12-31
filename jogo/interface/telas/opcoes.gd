extends RefCounted
## Monta as linhas de opções numa página do caderno. Tudo aplica na hora e fica gravado.

const Estilo := preload("res://interface/estilo.gd")
const Prefs := preload("res://interface/preferencias.gd")


static func montar(corpo: VBoxContainer) -> void:
	_secao(corpo, "Imagem")
	_lista(corpo, "Qualidade", "qualidade", ["Baixa", "Média", "Alta"])
	var tela := DisplayServer.screen_get_size(Interface.get_window().current_screen)
	var nomes := ["Do monitor (%d × %d)" % [tela.x, tela.y]]
	var valores := [-1]
	for i in Prefs.RESOLUCOES.size():
		var r: Vector2i = Prefs.RESOLUCOES[i]
		if r.x <= tela.x and r.y <= tela.y and r != tela:
			nomes.append("%d × %d" % [r.x, r.y])
			valores.append(i)
	_lista(corpo, "Resolução", "resolucao", nomes, valores)
	_marca(corpo, "Tela cheia", "tela_cheia")
	_marca(corpo, "Sincronizar com o monitor (vsync)", "vsync")
	_lista(corpo, "Tamanho do texto", "texto", ["Normal", "Grande", "Maior"])
	_secao(corpo, "Som")
	var porcento := func(v: float) -> String: return "%d%%" % roundi(v * 100)
	_regua(corpo, "Geral", "vol_geral", 0.0, 1.0, 0.05, porcento)
	_regua(corpo, "Efeitos", "vol_efeitos", 0.0, 1.0, 0.05, porcento)
	_regua(corpo, "Rua e ambiente", "vol_ambiente", 0.0, 1.0, 0.05, porcento)
	_regua(corpo, "Rádio", "vol_radio", 0.0, 1.0, 0.05, porcento)
	_secao(corpo, "Controle")
	_regua(corpo, "Sensibilidade do mouse", "sensibilidade", 0.2, 3.0, 0.1, func(v: float) -> String: return ("%.1f" % v).replace(".", ","))
	_marca(corpo, "Inverter o eixo vertical", "inverter_y")
	_secao(corpo, "Jogo")
	_lista(corpo, "Duração do dia", "tempo", ["96 minutos", "48 minutos", "32 minutos"])
	_marca(corpo, "Rádio completo: escolher cada fala e código Q", "radio_completo")


static func _secao(c: VBoxContainer, nome: String) -> void:
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_top", 0 if c.get_child_count() == 0 else 18)
	m.add_child(Estilo.texto(nome, "Subtitulo"))
	c.add_child(m)


static func _linha(c: VBoxContainer, nome: String) -> HBoxContainer:
	var p := Estilo.moldura("Campo")
	var cx: StyleBox = Estilo.tema().get_stylebox("panel", "Campo").duplicate()
	cx.content_margin_right = 14
	p.add_theme_stylebox_override("panel", cx)
	var f := Estilo.fileira(12)
	var l := Estilo.texto(nome, "", true)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	f.add_child(l)
	p.add_child(f)
	p.custom_minimum_size.y = 52
	c.add_child(p)
	return f


## Valor entre setas: esquerda/direita no teclado, clique avança.
static func _lista(c: VBoxContainer, nome: String, chave: String, nomes: Array, valores: Array = []) -> void:
	if valores.is_empty():
		valores = range(nomes.size())
	var b := Button.new()
	b.theme_type_variation = "BotaoValor"
	b.name = chave
	var andar := func(passo: int) -> void:
		var i := posmod(maxi(0, valores.find(Interface.opcao(chave))) + passo, valores.size())
		if passo != 0:
			Interface.definir_opcao(chave, valores[i])
		b.text = "‹ %s ›" % nomes[i]
	andar.call(0)
	b.pressed.connect(andar.bind(1))
	b.gui_input.connect(func(e: InputEvent) -> void:
		if e.is_action_pressed("ui_left") or e.is_action_pressed("ui_right"):
			andar.call(-1 if e.is_action("ui_left") else 1)
			b.accept_event())
	_linha(c, nome).add_child(b)


static func _marca(c: VBoxContainer, nome: String, chave: String) -> void:
	var b := CheckBox.new()
	b.button_pressed = Interface.opcao(chave)
	b.name = chave
	b.toggled.connect(func(v: bool) -> void: Interface.definir_opcao(chave, v))
	_linha(c, nome).add_child(b)


static func _regua(c: VBoxContainer, nome: String, chave: String, de: float, ate: float, passo: float, formato: Callable) -> void:
	var f := _linha(c, nome)
	var s := HSlider.new()
	s.name = chave
	s.min_value = de
	s.max_value = ate
	s.step = passo
	s.value = Interface.opcao(chave)
	s.custom_minimum_size = Vector2(170, 34)
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var v := Estilo.texto(formato.call(s.value), "Mono")
	v.custom_minimum_size.x = 72
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.value_changed.connect(func(x: float) -> void:
		v.text = formato.call(x)
		Interface.definir_opcao(chave, x))
	f.add_child(s)
	f.add_child(v)
