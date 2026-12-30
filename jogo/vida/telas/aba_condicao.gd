extends HBoxContainer
## Aba Condição da ficha: corpo e faixas à esquerda, atributos à direita.

const Estilo := preload("res://interface/estilo.gd")
const Barra := preload("res://vida/telas/barra.gd")
const Aulas := preload("res://vida/telas/aulas.gd")


func _init() -> void:
	add_theme_constant_override("separation", 40)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_montar()


func _montar() -> void:
	Estilo.limpar(self)
	var corpo := Estilo.coluna(8)
	add_child(corpo)
	corpo.add_child(Estilo.texto("Corpo", "Subtitulo"))
	corpo.add_child(Barra.new("Energia", Vida.energia, Vida.energia < 25.0))
	corpo.add_child(Barra.new("Alimentação", Vida.fome, Vida.fome < 30.0))
	corpo.add_child(Barra.new("Estresse", Vida.estresse, Vida.estresse > 60.0))
	corpo.add_child(Barra.new("Saúde", Vida.saude, Vida.saude < 40.0))
	corpo.add_child(Barra.new("Cansaço muscular", Vida.fadiga, Vida.fadiga > 60.0))
	if Vida.precisa_banho():
		corpo.add_child(Estilo.texto("Precisa de um banho. As pessoas notam.", "Alerta", true))
	if Vida.marmitas_na_mochila > 0:
		corpo.add_child(Estilo.botao("Comer a marmita da mochila (%d)" % Vida.marmitas_na_mochila, func() -> void:
			if Vida.comer_marmita_da_mochila():
				Audio.tocar("comer")
			_montar.call_deferred()))
	var preparo := Estilo.coluna(8)
	add_child(preparo)
	preparo.add_child(Estilo.texto("Preparo", "Subtitulo"))
	var nomes: Dictionary = Vida.regras().nomes_atributos
	for id: String in nomes:
		preparo.add_child(Barra.new(nomes[id], Vida.atributo(id), false, Vida.em_queda(id)))
	for i in Vida.faixas.size():
		var bloco := Aulas.bloco_arte(Vida.faixas.keys()[i])
		(corpo if i == 0 else preparo).add_child(bloco)
