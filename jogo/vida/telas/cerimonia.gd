extends "res://vida/telas/tela.gd"
## Troca de faixa: o certificado assinado pelo professor.

const Faixa := preload("res://vida/telas/faixa.gd")


func _init(arte: String, nivel: int) -> void:
	super()
	var r: Dictionary = Vida.academia.regras()
	var f := Folha.new("Faixa %s" % r.faixas[arte][nivel].nome, "%s, Academia Ferro Velho" % r.artes[arte].nome, 760, 540)
	add_child(f)
	var faixa := Faixa.new(arte, nivel, 84.0)
	faixa.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	f.corpo.add_child(faixa)
	f.corpo.add_child(Estilo.texto(r.faixas[arte][nivel].frase, "Subtitulo", true))
	var h := Estilo.fileira(20)
	h.add_child(Estilo.campo("Aluno", Jogo.nome_guerra))
	h.add_child(Estilo.campo("Data", Vida.contas.texto_dia(Relogio.dia()), true))
	h.add_child(Estilo.campo("Bônus na luta", Vida.academia.texto_bonus(arte, nivel), true))
	f.corpo.add_child(h)
	f.corpo.add_child(Estilo.campo("Professor", "Mestre Nakamura" if arte == "judo" else "Mestre Dirceu"))
	var b := Estilo.botao("Amarrar a faixa", func() -> void: decidir(true))
	f.rodape.add_child(b)
	b.ready.connect(b.grab_focus)
