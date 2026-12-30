extends "res://interface/telas/caderno.gd"
## Fim de jogo: o motivo por escrito e os caminhos de volta.

const Vagas := preload("res://interface/telas/vagas.gd")

var motivo := ""


func _ready() -> void:
	var p := pagina("Fim de carreira", "Sd %s, %s, %s" % [Jogo.nome_guerra.capitalize(), Relogio.texto_data(), Relogio.texto_hora()])
	var c := corpo_de(p)
	c.add_child(Estilo.texto(motivo, "", true))
	var esp := Control.new()
	esp.custom_minimum_size.y = 26
	c.add_child(esp)
	var combate: Node = Interface.sistema("Combate")
	if combate and combate.has_method("tem_inicio_do_dia") and combate.tem_inicio_do_dia():
		c.add_child(Estilo.botao("Voltar ao começo do dia", Interface.voltar_ao_dia, "BotaoLinha"))
	if Interface.vaga_mais_nova() > 0:
		c.add_child(Estilo.botao("Carregar um jogo salvo", _carregar, "BotaoLinha"))
	c.add_child(Estilo.botao("Sair para o menu", Interface.sair_para_menu, "BotaoLinha"))
	ir(p)


func _carregar() -> void:
	var p := pagina("Carregar")
	Vagas.montar(corpo_de(p), "carregar", Interface.carregar_vaga)
	ir(p)
