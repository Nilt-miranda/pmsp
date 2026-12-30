extends RefCounted
## As três vagas de salvamento como fichas de arquivo. modo: "salvar" ou "carregar".

const Estilo := preload("res://interface/estilo.gd")


static func montar(corpo: VBoxContainer, modo: String, ao_escolher: Callable) -> void:
	for vaga: int in Interface.VAGAS:
		var r := Salvamento.resumo(vaga)
		var b := Estilo.botao("", ao_escolher.bind(vaga), "BotaoLinha")
		b.custom_minimum_size.y = 112
		b.name = "vaga_%d" % vaga
		b.disabled = modo == "carregar" and r.is_empty()
		b.focus_mode = Control.FOCUS_NONE if b.disabled else Control.FOCUS_ALL
		var f := Estilo.fileira(18)
		f.set_anchors_preset(Control.PRESET_FULL_RECT)
		f.offset_left = 14
		f.offset_right = -14
		f.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var n := Estilo.texto(str(vaga), "Titulo")
		n.custom_minimum_size.x = 34
		n.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		f.add_child(n)
		var v := Estilo.coluna(0)
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if r.is_empty():
			v.add_child(Estilo.texto("Vaga livre", "Nota"))
		else:
			v.add_child(Estilo.texto("Sd %s, %dº dia" % [str(r.get("nome", "")).capitalize(), int(r.get("dia", 1))], "Forte"))
			v.add_child(Estilo.texto("%s, %s" % [r.get("data", ""), r.get("hora", "")]))
			v.add_child(Estilo.texto("Salvo em " + _data_real(str(r.get("real", ""))), "Nota"))
		f.add_child(v)
		b.add_child(f)
		corpo.add_child(b)


## "2026-12-28 22:10:03" vira "28/12/2026 às 22:10".
static func _data_real(s: String) -> String:
	var p := s.replace("T", " ").split(" ")
	var d := p[0].split("-")
	if d.size() != 3 or p.size() < 2:
		return s
	return "%s/%s/%s às %s" % [d[2], d[1], d[0], p[1].left(5)]
