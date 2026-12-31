extends VBoxContainer
## App da academia: plano, próximas aulas e caminho das faixas.

const Estilo := preload("res://interface/estilo.gd")
const Faixa := preload("res://vida/telas/faixa.gd")
const Barra := preload("res://vida/telas/barra.gd")


func _init() -> void:
	add_theme_constant_override("separation", 12)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var a := Vida.academia
	var plano := "Sem plano. Fale na recepção."
	if a.tem_plano():
		plano = "%s até %s" % ["Musculação e luta" if a.plano_luta else "Musculação", Vida.contas.texto_dia(a.plano_ate / 1440)]
	add_child(Estilo.campo("Academia Ferro Velho", plano))
	for arte: String in a.regras().artes:
		add_child(bloco_arte(arte))


static func bloco_arte(arte: String) -> Control:
	var a := Vida.academia
	var nivel := int(Vida.faixas[arte])
	var v := Estilo.coluna(6)
	var h := Estilo.fileira(12)
	h.add_child(Estilo.texto(a.regras().artes[arte].nome, "Subtitulo", true))
	h.add_child(Faixa.new(arte, nivel))
	v.add_child(h)
	if nivel > 0:
		v.add_child(Estilo.texto("Faixa %s, %s na luta" % [a.regras().faixas[arte][nivel].nome, a.texto_bonus(arte, nivel)], "Nota"))
	var n := int(a.aulas[arte])
	v.add_child(Estilo.texto("Próxima aula: %s. %s." % [a.texto_aula(a.proxima_aula(arte)),
		"Nenhuma aula feita" if n == 0 else ("1 aula feita" if n == 1 else "%d aulas feitas" % n)], "Nota", true))
	if nivel > 0 and nivel < a.faixa_maxima(arte):
		v.add_child(Barra.new("Até a %s" % a.regras().faixas[arte][nivel + 1].nome, a.progresso(arte) * 100.0))
	return v
