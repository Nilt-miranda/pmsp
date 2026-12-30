extends "res://vida/telas/tela.gd"
## Rádio-relógio: acerta a hora de acordar. Decide com o minuto total (int) ou null.

const PASSO := 15

var _alvo := 0
var _inicio := -1
var _hora: Label
var _nota: Label
var _aviso: Label


func _init(alvo: int, inicio_turno: int) -> void:
	super()
	_alvo = alvo
	_inicio = inicio_turno
	var f := Folha.new("Despertador", "", 720, 540)
	add_child(f)
	var visor := Estilo.moldura("Visor")
	_hora = Estilo.texto("", "Visor")
	_hora.add_theme_font_size_override("font_size", 120)
	_hora.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	visor.add_child(_hora)
	f.corpo.add_child(visor)
	var linha := Estilo.fileira(12)
	linha.alignment = BoxContainer.ALIGNMENT_CENTER
	for p: Array in [["− 1 h", -60], ["− 15 min", -PASSO], ["+ 15 min", PASSO], ["+ 1 h", 60]]:
		linha.add_child(Estilo.botao(p[0], mudar.bind(p[1])))
	f.corpo.add_child(linha)
	_nota = Estilo.texto("", "", true)
	f.corpo.add_child(_nota)
	_aviso = Estilo.texto("", "Alerta", true)
	f.corpo.add_child(_aviso)
	var dormir := Estilo.botao("Dormir", func() -> void: decidir(_alvo))
	f.rodape.add_child(dormir)
	f.rodape.add_child(Estilo.botao("Voltar", func() -> void: decidir(null)))
	dormir.ready.connect(dormir.grab_focus)
	mudar(0)


func mudar(minutos: int) -> void:
	var agora := Relogio.minutos
	var novo := _alvo + minutos
	# Os botões param no quarto de hora cheio.
	if minutos != 0:
		novo = int(roundf(novo / float(PASSO))) * PASSO
	_alvo = clampi(novo, agora + PASSO, agora + 14 * 60)
	_hora.text = "%02d:%02d" % [_alvo % 1440 / 60, _alvo % 60]
	var sono := _alvo - agora
	var chega := minf(100.0, Vida.energia + Vida.regras().por_hora.energia_sono * Vida.qualidade_sono() * sono / 60.0)
	_nota.text = "São %s. %s de sono, energia por volta de %d." % [Relogio.texto_hora(), Vida.texto_duracao(sono), int(chega)]
	_aviso.text = ""
	if _inicio >= 0:
		var folga := _inicio - _alvo
		if folga <= 0:
			_aviso.text = "O turno já terá começado."
		elif folga < 60:
			_aviso.text = "Só %d min até o turno. Aperta." % folga
