extends "res://vida/telas/tela.gd"
## Troca de faixa: o certificado assinado pelo professor.

const Faixa := preload("res://vida/telas/faixa.gd")
const FRASES := {1: "Primeira aula feita. Agora é aparecer.", 2: "Você já cai certo e levanta rápido.",
	3: "Menos força, mais hora certa.", 4: "Os novatos já olham para você antes de tentar.", 5: "Agora começa de verdade."}


func _init(arte: String, nivel: int) -> void:
	super()
	var r: Dictionary = Vida.academia.regras()
	var f := Folha.new("Faixa %s" % r.faixas[nivel].nome, "%s, Academia Ferro Velho" % r.artes[arte].nome, 760, 540)
	add_child(f)
	var faixa := Faixa.new(nivel, 84.0)
	faixa.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	f.corpo.add_child(faixa)
	f.corpo.add_child(Estilo.texto(FRASES[nivel], "Subtitulo", true))
	var h := Estilo.fileira(20)
	h.add_child(Estilo.campo("Aluno", Jogo.nome_guerra))
	h.add_child(Estilo.campo("Data", Vida.contas.texto_dia(Relogio.dia()), true))
	h.add_child(Estilo.campo("Bônus na luta", "+%d" % nivel, true))
	f.corpo.add_child(h)
	f.corpo.add_child(Estilo.campo("Professor", "Mestre Nakamura" if arte == "judo" else "Mestre Dirceu"))
	var b := Estilo.botao("Amarrar a faixa", func() -> void: decidir(true))
	f.rodape.add_child(b)
	b.ready.connect(b.grab_focus)
