extends CanvasLayer
## Tela do rádio: visor com a última fala e, embaixo, o talão com as respostas numeradas.
## Ocupa só a faixa direita da tela, do rodapé para cima: a esquerda é do minimapa e o centro é das falas.
## A pé, o HT aparece atrás do visor; na viatura o rádio é o do painel e fica só o visor, para não tampar a rua.
## Não pausa nem trava o jogador. Só desenha e lê teclas; quem conversa é o copom.gd.

signal _respondeu(indice: int)

const TEMPO := -1
const CANCELOU := -2

const HT: Texture2D = preload("res://copom/imagens/ht.png")
const Estilo := preload("res://interface/estilo.gd")
const LARGURA := 440.0
const MARGEM := Vector2(36, 32)
const VAO := 12.0
const LARGURA_FALA := LARGURA - 40.0
const LINHAS_VISOR := 5
const ALTURA_LINHA := 27.0
## HT miúdo atrás do visor: escala da imagem e quanto dele passa da borda de cima.
const ESCALA_HT := 0.24
const ALTURA_HT := 128.0
## Dali para cima ficam os avisos da interface.
const TETO := 400.0
## Fala comprida vira páginas no visor, trocando sozinhas.
const SEGUNDOS_PAGINA := 3.2

var aberto := false
## Diz se a tela pode aparecer e ler teclas agora (sem menu por cima, sem pausa).
var pode_ler: Callable = func() -> bool: return true
## Situação da viatura, mostrada com o canal livre.
var estado_rede := "QAP"
## Linha fixa no pé do visor (a placa da câmera). "" = nenhuma.
var lembrete := ""

var _quadro := Control.new()
var _texto: Font
var _titulo: Font
var _mono: Font
var _mono_forte: Font
var _fundo: StyleBox
var _subida := 0.0
## Altura do talão já à mostra: ele sobe do rodapé e empurra o visor.
var _talao := 0.0
var _anim: Tween
var _quem := ""
var _fala := TextParagraph.new()
var _tempo_fala := 0.0
var _transmitindo := false
var _perguntando := false
var _cancelavel := false
var _opcoes: Array = []
var _linhas: Array[Rect2] = []
var _cabecalho := ""
var _destaque := ""
var _cola: Array = []
var _marcada := -1
var _limite := 0.0
var _resta := 0.0
var _pular := false


func _ready() -> void:
	layer = 9
	_texto = Estilo.fonte(500)
	_titulo = Estilo.fonte(800)
	_mono = Estilo.fonte(500, true)
	_mono_forte = Estilo.fonte(700, true)
	_fundo = Estilo.tema().get_stylebox("panel", "Visor")
	_quadro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_quadro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_quadro.draw.connect(_desenhar)
	add_child(_quadro)
	visible = false


func abrir() -> void:
	_pular = false
	if aberto:
		return
	aberto = true
	_animar(1.0, 0.16)


func fechar() -> void:
	if not aberto:
		return
	aberto = false
	cancelar()
	_animar(0.0, 0.14)


## Solta a pergunta pendente, como se o jogador tivesse desistido.
func cancelar() -> void:
	if _perguntando:
		_responder(CANCELOU)


func _animar(alvo: float, tempo: float) -> void:
	if _anim:
		_anim.kill()
	_anim = create_tween()
	_anim.tween_property(self, "_subida", alvo, tempo).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)


## Última fala da rede no visor.
func mostrar_fala(quem: String, texto: String, propria: bool) -> void:
	_quem = quem
	_tempo_fala = 0.0
	_fala.clear()
	_fala.width = LARGURA_FALA
	_fala.add_string(texto, _mono, 20 if texto.length() > 90 else 22)
	_transmitindo = propria


## Há quantos segundos a última fala está no ar.
func tempo_fala() -> float:
	return _tempo_fala


## Mostra as opções e espera. cabecalho: título e, depois de \n, uma nota miúda. Devolve o índice, TEMPO ou CANCELOU. segundos = 0: sem limite.
func perguntar(cabecalho: String, opcoes: Array, segundos: float, cancelavel: bool, destaque: String = "", cola: Array = []) -> int:
	cancelar()
	_cabecalho = cabecalho
	_opcoes = opcoes
	_destaque = destaque
	_cola = cola
	_cancelavel = cancelavel
	_limite = segundos
	_resta = segundos
	_marcada = -1
	_perguntando = true
	return await _respondeu


## Tempo para ler a última fala; Q pula.
func pausa(segundos: float) -> void:
	_pular = false
	var falta := segundos
	while falta > 0.0 and not _pular and aberto:
		await get_tree().process_frame
		if not get_tree().paused:
			falta -= get_process_delta_time()


func _responder(indice: int) -> void:
	_perguntando = false
	_opcoes = []
	_cola = []
	_marcada = -1
	_respondeu.emit(indice)


func _process(delta: float) -> void:
	_tempo_fala += delta
	visible = _subida > 0.001 and pode_ler.call()
	if not visible:
		_talao = 0.0
		return
	var alvo := _altura_talao() + VAO if _perguntando else 0.0
	_talao = lerpf(_talao, alvo, 1.0 - exp(-22.0 * delta)) if absf(_talao - alvo) > 1.0 else alvo
	if _perguntando and _marcada < 0 and _limite > 0.0:
		_resta -= delta
		if _resta <= 0.0:
			_responder(TEMPO)
	_quadro.queue_redraw()


func _input(evento: InputEvent) -> void:
	if not aberto or not visible:
		return
	if evento is InputEventMouseButton and evento.pressed and evento.button_index == MOUSE_BUTTON_LEFT:
		if Input.mouse_mode == Input.MOUSE_MODE_VISIBLE and _perguntando:
			for i in _linhas.size():
				if _linhas[i].has_point(evento.position):
					get_viewport().set_input_as_handled()
					_escolher(i)
					return
		return
	if not evento is InputEventKey or not evento.pressed:
		return
	var tecla: int = evento.physical_keycode
	var indice := -1
	if tecla >= KEY_1 and tecla <= KEY_9:
		indice = tecla - KEY_1
	elif tecla >= KEY_KP_1 and tecla <= KEY_KP_9:
		indice = tecla - KEY_KP_1
	if indice >= 0:
		get_viewport().set_input_as_handled()
		if not evento.echo:
			_escolher(indice)
	elif evento.is_action("radio") or (tecla == KEY_ESCAPE and _cancelavel):
		get_viewport().set_input_as_handled()
		_pular = true
		if _perguntando and _cancelavel and _marcada < 0 and not evento.echo:
			_responder(CANCELOU)


func _escolher(indice: int) -> void:
	if not _perguntando or _marcada >= 0 or indice >= _opcoes.size():
		return
	_marcada = indice
	Audio.tocar("radio_tecla")
	await get_tree().create_timer(0.12, false).timeout
	if _perguntando and _marcada == indice:
		_responder(indice)


# ---------- desenho ----------

## Pedaço da tela que o rádio ocupa agora, com o HT.
func area() -> Rect2:
	var r := _area_visor()
	if _mostra_ht():
		r = r.grow_side(SIDE_TOP, ALTURA_HT)
	r.end.y = _quadro.size.y - MARGEM.y
	return r


func _area_visor() -> Rect2:
	var h := 50.0 + _linhas_a_vista() * ALTURA_LINHA + (24.0 if _perguntando and _limite > 0.0 else 0.0) + (ALTURA_LINHA if lembrete != "" else 0.0) + 8.0
	var base := _quadro.size.y - MARGEM.y - _talao + (1.0 - _subida) * 420.0
	return Rect2(_quadro.size.x - MARGEM.x - LARGURA, base - h, LARGURA, h)


func _linhas_a_vista() -> int:
	return 1 if _quem == "" else clampi(_fala.get_line_count(), 1, LINHAS_VISOR)


## Só a pé e onde sobra altura (com o texto grande a tela lógica encolhe).
func _mostra_ht() -> bool:
	return is_instance_valid(Jogo.jogador) and Jogo.jogador.veiculo == null and _quadro.size.y > 1000.0


func _desenhar() -> void:
	_linhas.clear()
	var visor := _area_visor()
	if _mostra_ht():
		_desenhar_ht(Vector2(visor.end.x - 204.0, visor.position.y - ALTURA_HT))
	_desenhar_visor(visor)
	if _perguntando:
		_desenhar_talao(visor.end.y + VAO)


func _desenhar_ht(o: Vector2) -> void:
	var recorte := Rect2(0, 0, HT.get_width(), (ALTURA_HT + 4.0) / ESCALA_HT)
	_quadro.draw_texture_rect_region(HT, Rect2(o, recorte.size * ESCALA_HT), recorte)
	# Luz de transmissão: vermelha falando, verde recebendo.
	var led := o + Vector2(196, 473) * ESCALA_HT
	var cor_led := Color("#2a0d0d")
	if _transmitindo:
		cor_led = Color("#e2382c")
	elif _quem != "":
		cor_led = Color("#5fc24e")
	_quadro.draw_circle(led, 4.0, Color("#060707"))
	_quadro.draw_circle(led, 3.0, cor_led)


func _desenhar_visor(r: Rect2) -> void:
	_quadro.draw_style_box(_fundo, r)
	var x := r.position.x + 20.0
	var y := r.position.y + 31.0
	_quadro.draw_string(_mono_forte, Vector2(x, y), Relogio.texto_hora(), HORIZONTAL_ALIGNMENT_RIGHT, LARGURA_FALA, 20, Estilo.VERDE)
	if _quem == "":
		_quadro.draw_string(_mono_forte, Vector2(x, y), "Canal livre", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Estilo.VERDE)
		_quadro.draw_string(_mono, Vector2(x, y + 30.0), estado_rede, HORIZONTAL_ALIGNMENT_LEFT, LARGURA_FALA, 22, Estilo.VERDE)
	else:
		# Quem recebe vem com o fundo cheio; a própria viatura, só com o contorno.
		var etiqueta := Rect2(x, y - 20.0, _mono_forte.get_string_size(_quem, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x + 14.0, 27)
		_quadro.draw_rect(etiqueta, Estilo.VERDE, not _transmitindo, 1.5 if _transmitindo else -1.0)
		_quadro.draw_string(_mono_forte, Vector2(x + 7, y), _quem, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Estilo.VERDE if _transmitindo else Estilo.VISOR)
		var paginas := maxi(1, ceili(_fala.get_line_count() / float(LINHAS_VISOR)))
		var primeira := int(_tempo_fala / SEGUNDOS_PAGINA) % paginas * LINHAS_VISOR
		for i in mini(LINHAS_VISOR, _fala.get_line_count() - primeira):
			_fala.draw_line(_quadro.get_canvas_item(), Vector2(x, y + 14.0 + i * ALTURA_LINHA), primeira + i, Estilo.VERDE)
		if paginas > 1:
			_quadro.draw_string(_mono, Vector2(x, y), "%d/%d" % [primeira / LINHAS_VISOR + 1, paginas], HORIZONTAL_ALIGNMENT_CENTER, LARGURA_FALA, 20, Estilo.VERDE)
	if lembrete != "":
		var pe := y + 8.0 + _linhas_a_vista() * ALTURA_LINHA
		_quadro.draw_line(Vector2(x, pe + 7.0), Vector2(x + LARGURA_FALA, pe + 7.0), Color(Estilo.VERDE, 0.4), 1.0)
		_quadro.draw_string(_mono_forte, Vector2(x, pe + 28.0), lembrete, HORIZONTAL_ALIGNMENT_LEFT, LARGURA_FALA, 20, Estilo.VERDE)
	if _perguntando and _limite > 0.0:
		var blocos := 26
		var passo := LARGURA_FALA / blocos
		var acesos := ceili(blocos * clampf(_resta / _limite, 0.0, 1.0))
		for i in blocos:
			_quadro.draw_rect(Rect2(x + i * passo, r.end.y - 24.0, passo - 4.0, 10), Color(Estilo.VERDE, 1.0 if i < acesos else 0.15))


func _nota() -> String:
	return _cabecalho.get_slice("\n", 1) if "\n" in _cabecalho else ""


func _altura_nota() -> float:
	return 0.0 if _nota() == "" else _texto.get_multiline_string_size(_nota(), HORIZONTAL_ALIGNMENT_LEFT, LARGURA - 40.0, 21).y + 4.0


func _altura_opcao(i: int) -> float:
	return maxf(42.0, _texto.get_multiline_string_size(str(_opcoes[i]), HORIZONTAL_ALIGNMENT_LEFT, LARGURA - 82.0, 22).y + 14.0)


func _altura_talao() -> float:
	var h := 56.0 + _altura_nota() + (42.0 if _destaque != "" else 0.0)
	for i in _opcoes.size():
		h += _altura_opcao(i)
	return h


func _desenhar_talao(topo: float) -> void:
	var r := Rect2(_quadro.size.x - MARGEM.x - LARGURA, topo, LARGURA, _altura_talao())
	_folha(r)
	var x := r.position.x + 20.0
	var y := topo + 34.0
	var larg := LARGURA - 40.0
	_quadro.draw_string(_titulo, Vector2(x, y), _cabecalho.get_slice("\n", 0), HORIZONTAL_ALIGNMENT_LEFT, larg - (100.0 if _cancelavel else 0.0), 22, Estilo.TINTA)
	if _cancelavel:
		_quadro.draw_string(_texto, Vector2(x, y), "Q guarda", HORIZONTAL_ALIGNMENT_RIGHT, larg, 20, Color(Estilo.TINTA, 0.7))
	if _nota() != "":
		_quadro.draw_multiline_string(_texto, Vector2(x, y + 27.0), _nota(), HORIZONTAL_ALIGNMENT_LEFT, larg, 21, -1, Estilo.TINTA)
	y += 12.0 + _altura_nota()
	if _destaque != "":
		_quadro.draw_string(_mono_forte, Vector2(x, y + 31), _destaque, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Estilo.TINTA)
		y += 42.0
	for i in _opcoes.size():
		var linha := Rect2(r.position.x + 10.0, y, LARGURA - 20.0, _altura_opcao(i))
		_linhas.append(linha)
		if i == _marcada:
			_quadro.draw_rect(linha, Color(Estilo.AMARELO, 0.45))
		_quadro.draw_line(linha.position, linha.position + Vector2(linha.size.x, 0), Color(Estilo.TINTA, 0.28), 1.0)
		var ficha := Rect2(x, y + 7.0, 28, 28)
		_quadro.draw_rect(ficha, Estilo.AMARELO)
		_quadro.draw_string(_mono_forte, ficha.position + Vector2(0, 21), str(i + 1), HORIZONTAL_ALIGNMENT_CENTER, 28, 20, Estilo.TINTA)
		_quadro.draw_multiline_string(_texto, Vector2(x + 42.0, y + 28.0), str(_opcoes[i]), HORIZONTAL_ALIGNMENT_LEFT, LARGURA - 82.0, 22, -1, Estilo.TINTA)
		y += linha.size.y
	if not _cola.is_empty():
		_desenhar_cola(r)


## Cola dos códigos Q, para quem está começando: em cima do visor ou, sem altura para isso, à esquerda do talão.
func _desenhar_cola(talao: Rect2) -> void:
	var meia := ceili(_cola.size() / 2.0)
	var r := Rect2(talao.position.x, area().position.y - VAO, LARGURA, 22.0 + meia * 27.0)
	r.position.y -= r.size.y
	if r.position.y < TETO:
		r.position = talao.position - Vector2(LARGURA + VAO, 0)
	_folha(r)
	for i in _cola.size():
		var p := r.position + Vector2(20.0 + (i / meia) * 200.0, 32.0 + (i % meia) * 27.0)
		_quadro.draw_string(_mono_forte, p, str(_cola[i][0]), HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Estilo.VERMELHO)
		_quadro.draw_string(_texto, p + Vector2(50, 0), str(_cola[i][1]), HORIZONTAL_ALIGNMENT_LEFT, -1, 21, Estilo.TINTA)


## Folha destacada do talão: borda de cima serrilhada pelo picote.
func _folha(r: Rect2) -> void:
	var pontos := PackedVector2Array()
	var dentes := 44
	for i in dentes + 1:
		pontos.append(r.position + Vector2(r.size.x * i / dentes, 3.0 if i % 2 == 0 else 0.0))
	pontos.append(r.end)
	pontos.append(Vector2(r.position.x, r.end.y))
	var sombra := PackedVector2Array()
	for p in pontos:
		sombra.append(p + Vector2(4, 5))
	_quadro.draw_colored_polygon(sombra, Color(0, 0, 0, 0.35))
	_quadro.draw_colored_polygon(pontos, Estilo.PAPEL)
	_quadro.draw_line(r.position + Vector2(14, 6), Vector2(r.position.x + 14, r.end.y), Color(Estilo.VERMELHO, 0.45), 1.0)
