extends "res://interface/telas/caderno.gd"
## Menu principal: talão à esquerda, o policial na calçada ao amanhecer à direita (telas/fundo_menu.gd).

const Opcoes := preload("res://interface/telas/opcoes.gd")
const Vagas := preload("res://interface/telas/vagas.gd")
const MAX_NOME := 12

## Chamado com o nome a cada letra, para o fundo trocar a tarja.
var ao_digitar := Callable()
var _nome: LineEdit
var _tarja: Label
var _comecar: Button


func _ready() -> void:
	var p := pagina("")
	var c := corpo_de(p)
	var alto := Estilo.texto("Operação:", "Subtitulo")
	alto.add_theme_font_size_override("font_size", 38)
	c.add_child(alto)
	var nome := Estilo.texto("Rotina", "Titulo")
	nome.add_theme_font_override("font", Estilo.fonte(900))
	nome.add_theme_font_size_override("font_size", 112)
	nome.add_theme_constant_override("line_spacing", -20)
	c.add_child(nome)
	c.add_child(Estilo.texto("57º BPM/M, Distrito de Vila Aurora, São Paulo", "Nota", true))
	var traco := MarginContainer.new()
	traco.add_theme_constant_override("margin_top", 16)
	var risco := ColorRect.new()
	risco.color = Estilo.TINTA
	risco.custom_minimum_size.y = 3
	traco.add_child(risco)
	c.add_child(traco)
	var nova: int = Interface.vaga_mais_nova()
	if nova > 0:
		var r := Salvamento.resumo(nova)
		c.add_child(Estilo.botao("Continuar", Interface.carregar_vaga.bind(nova), "BotaoLinha"))
		var m := MarginContainer.new()
		m.add_theme_constant_override("margin_left", 12)
		m.add_theme_constant_override("margin_bottom", 10)
		m.add_child(Estilo.texto("Sd %s, %dº dia, %s" % [str(r.get("nome", "")).capitalize(), int(r.get("dia", 1)), r.get("hora", "")], "Nota"))
		c.add_child(m)
	c.add_child(Estilo.botao("Novo jogo", _novo, "BotaoLinha"))
	if nova > 0:
		c.add_child(Estilo.botao("Carregar", _carregar, "BotaoLinha"))
	c.add_child(Estilo.botao("Opções", _opcoes, "BotaoLinha"))
	c.add_child(Estilo.botao("Sair", Interface.encerrar, "BotaoLinha"))
	rodape_de(p).add_child(Estilo.texto("Versão %s" % ProjectSettings.get_setting("application/config/version"), "Nota"))
	ir(p)


func _novo() -> void:
	var p := pagina("Novo jogo", "Ficha do policial")
	var c := corpo_de(p)
	c.add_theme_constant_override("separation", 14)
	c.add_child(Estilo.texto("Nome de guerra", "Nota"))
	_nome = LineEdit.new()
	_nome.max_length = MAX_NOME
	_nome.text = "SOUZA"
	_nome.name = "nome"
	_nome.add_theme_font_size_override("font_size", 36)
	_nome.context_menu_enabled = false
	_nome.text_changed.connect(_digitou)
	_nome.text_submitted.connect(func(_t: String) -> void: _iniciar())
	c.add_child(_nome)
	c.add_child(Estilo.texto("É o nome da tarja do colete e o que vão chamar no rádio. Até %d letras." % MAX_NOME, "Nota", true))
	# Tarja de velcro como fica no colete.
	var velcro := PanelContainer.new()
	var cx := Estilo.Caixa.new()
	cx.cor = Color("#17191B")
	cx.borda = 2.0
	cx.recuo = 4.0
	cx.cor_borda = Color(1, 1, 1, 0.12)
	cx.margens(26, 10)
	velcro.add_theme_stylebox_override("panel", cx)
	velcro.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_tarja = Estilo.texto("", "TituloClaro")
	velcro.add_child(_tarja)
	c.add_child(velcro)
	_comecar = Estilo.botao("Começar", _iniciar)
	_comecar.name = "comecar"
	rodape_de(p).add_child(_comecar)
	ir(p)
	_digitou(_nome.text)
	await get_tree().process_frame
	if is_instance_valid(_nome) and _nome.is_inside_tree():
		_nome.grab_focus()
		_nome.edit()
		_nome.select_all()


func _digitou(t: String) -> void:
	var limpo := ""
	for letra in t.to_upper():
		if letra == " " or letra.to_lower() != letra:
			limpo += letra
	limpo = limpo.lstrip(" ")
	if limpo != t:
		var onde := _nome.caret_column
		_nome.text = limpo
		_nome.caret_column = mini(onde, limpo.length())
	var nome := limpo.strip_edges()
	_tarja.text = "SD " + nome
	_comecar.disabled = nome.length() < 2
	if ao_digitar.is_valid():
		ao_digitar.call(nome)


func _iniciar() -> void:
	var nome := _nome.text.strip_edges()
	if nome.length() >= 2:
		Interface.comecar_jogo(nome)


func voltar() -> bool:
	var sim := super()
	if sim and ao_digitar.is_valid():
		ao_digitar.call("SOUZA")
	return sim


func _carregar() -> void:
	var p := pagina("Carregar")
	Vagas.montar(corpo_de(p), "carregar", Interface.carregar_vaga)
	ir(p)


func _opcoes() -> void:
	var p := pagina("Opções")
	Opcoes.montar(corpo_de(p))
	ir(p)
