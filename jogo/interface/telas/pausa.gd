extends "res://interface/telas/caderno.gd"
## Pausa: a cena congela atrás e o talão abre à esquerda.

const Opcoes := preload("res://interface/telas/opcoes.gd")
const Teclas := preload("res://interface/telas/teclas.gd")
const Vagas := preload("res://interface/telas/vagas.gd")


func _ready() -> void:
	var p := pagina("Pausa", "Sd %s, %s, %s" % [Jogo.nome_guerra.capitalize(), Relogio.texto_data(), Relogio.texto_hora()])
	var c := corpo_de(p)
	c.add_child(Estilo.botao("Continuar", Interface.despausar, "BotaoLinha"))
	var motivo: String = Interface.motivo_sem_salvar()
	var s := Estilo.botao("Salvar", _salvar, "BotaoLinha")
	s.name = "salvar"
	s.disabled = motivo != ""
	s.focus_mode = Control.FOCUS_NONE if s.disabled else Control.FOCUS_ALL
	c.add_child(s)
	if motivo != "":
		var m := MarginContainer.new()
		m.add_theme_constant_override("margin_left", 12)
		m.add_theme_constant_override("margin_top", 6)
		m.add_child(Estilo.texto(motivo, "Alerta", true))
		c.add_child(m)
	c.add_child(Estilo.botao("Carregar", _carregar, "BotaoLinha"))
	c.add_child(Estilo.botao("Opções", _opcoes, "BotaoLinha"))
	c.add_child(Estilo.botao("Teclas", _teclas, "BotaoLinha"))
	c.add_child(Estilo.botao("Sair para o menu", _sair, "BotaoLinha"))
	por_versao(p)
	ir(p)


func _salvar() -> void:
	var p := pagina("Salvar", "Escolha a vaga. O que estiver nela é substituído.")
	Vagas.montar(corpo_de(p), "salvar", func(vaga: int) -> void:
		if Salvamento.existe(vaga):
			conferir_antes("Substituir a vaga %d?" % vaga, "O jogo guardado nela se perde.", "Substituir", _gravar.bind(vaga))
		else:
			_gravar(vaga))
	ir(p)


func _gravar(vaga: int) -> void:
	while voltar():
		continue
	var ok: bool = Salvamento.salvar(vaga)
	var p := pagina("Jogo salvo" if ok else "Não salvou")
	if ok:
		Interface.som("ui_carimbo")
		corpo_de(p).add_child(Estilo.carimbo("Vaga %d, %s, %s" % [vaga, Relogio.texto_data(), Relogio.texto_hora()]))
	else:
		Interface.som("ui_erro")
		corpo_de(p).add_child(Estilo.texto("O arquivo não pôde ser gravado. Veja se há espaço no disco.", "", true))
	rodape_de(p).add_child(Estilo.botao("Continuar jogando", Interface.despausar))
	ir(p)


func _carregar() -> void:
	var p := pagina("Carregar", "O que você fez depois do último salvamento se perde.")
	Vagas.montar(corpo_de(p), "carregar", Interface.carregar_vaga)
	ir(p)


func _opcoes() -> void:
	var p := pagina("Opções")
	Opcoes.montar(corpo_de(p))
	ir(p)


func _teclas() -> void:
	var p := pagina("Teclas")
	Teclas.montar(corpo_de(p))
	ir(p)


func _sair() -> void:
	conferir_antes("Sair para o menu?", "O que não foi salvo se perde.", "Sair", Interface.sair_para_menu)
