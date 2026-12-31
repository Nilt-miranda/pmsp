extends CanvasLayer
## Tela do rádio: HT com visor verde e, ao lado, o talão com as respostas numeradas.
## Não pausa nem trava o jogador. Só desenha e lê teclas; quem conversa é o copom.gd.

signal _respondeu(indice: int)

const TEMPO := -1
const CANCELOU := -2

const HT: Texture2D = preload("res://copom/imagens/ht.png")
const Estilo := preload("res://interface/estilo.gd")
const VISOR_TINTA := Color("#1A2415")
## Escala da imagem do HT (100 px por centímetro) e quanto dela aparece acima da borda da tela.
const ESCALA := 0.7
const ALTURA_VISIVEL := 800.0
const LARGURA_TALAO := 560.0
const LARGURA_VISOR := 371.0
const LINHAS_VISOR := 6
## Fala comprida vira páginas no visor, trocando sozinhas.
const SEGUNDOS_PAGINA := 3.2

var aberto := false
## Diz se a tela pode aparecer e ler teclas agora (sem menu por cima, sem pausa).
var pode_ler: Callable = func() -> bool: return true
## Situação mostrada no rodapé do visor.
var estado_rede := "QAP"

var _quadro := Control.new()
var _texto: Font
var _titulo: Font
var _mono: Font
var _mono_forte: Font
var _subida := 0.0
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
	_fala.width = LARGURA_VISOR
	_fala.add_string(texto, _mono, 20 if texto.length() > 110 else 22)
	_transmitindo = propria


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
	visible = _subida > 0.001 and pode_ler.call()
	if not visible:
		return
	_tempo_fala += delta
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

func _desenhar() -> void:
	var tela := _quadro.size
	var origem := Vector2(tela.x - HT.get_width() * ESCALA - 10.0, tela.y - ALTURA_VISIVEL * _subida)
	_desenhar_ht(origem)
	_linhas.clear()
	if _perguntando:
		_desenhar_talao(Vector2(origem.x + 12.0, tela.y - 36.0 + (1.0 - _subida) * 500.0))


func _desenhar_ht(o: Vector2) -> void:
	_quadro.draw_texture_rect(HT, Rect2(o, HT.get_size() * ESCALA), false)
	# Luz de transmissão: vermelha falando, verde recebendo.
	var led := o + Vector2(196, 473) * ESCALA
	var cor_led := Color("#2a0d0d")
	if _transmitindo:
		cor_led = Color("#e2382c")
	elif _quem != "":
		cor_led = Color("#5fc24e")
	_quadro.draw_circle(led, 5.0, Color("#060707"))
	_quadro.draw_circle(led, 3.6, cor_led)
	# Teclas que valem agora ficam acesas.
	for i in mini(_opcoes.size(), 9):
		var centro := o + Vector2(221 + (i % 3) * 195, 1135 + (i / 3) * 84) * ESCALA
		var cor := Estilo.AMARELO
		cor.a = 0.75 if i == _marcada else 0.22
		_quadro.draw_rect(Rect2(centro - Vector2(52, 18), Vector2(104, 36)), cor)
	_desenhar_visor(Rect2(o + Vector2(131, 556) * ESCALA, Vector2(570, 416) * ESCALA))


func _desenhar_visor(r: Rect2) -> void:
	_quadro.draw_rect(r, Estilo.VERDE)
	for y in range(0, int(r.size.y), 3):
		_quadro.draw_line(r.position + Vector2(0, y), r.position + Vector2(r.size.x, y), Color(0, 0, 0, 0.045), 1.0)
	for i in 6:  # sombra da moldura sobre o vidro
		_quadro.draw_line(r.position + Vector2(0, i), r.position + Vector2(r.size.x, i), Color(0, 0, 0, 0.22 - i * 0.035), 1.0)
		_quadro.draw_line(r.position + Vector2(i, 0), r.position + Vector2(i, r.size.y), Color(0, 0, 0, 0.16 - i * 0.026), 1.0)
	var x := r.position.x + 14.0
	var larg := r.size.x - 28.0
	var y := r.position.y + 29.0
	_quadro.draw_string(_mono, Vector2(x, y), "57M CANAL 2", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, VISOR_TINTA)
	_quadro.draw_string(_mono_forte, Vector2(x, y), Relogio.texto_hora(), HORIZONTAL_ALIGNMENT_RIGHT, larg, 20, VISOR_TINTA)
	for i in 4:
		_quadro.draw_rect(Rect2(x + 168 + i * 8, y - 3 - i * 4, 5, 3 + i * 4), VISOR_TINTA)
	_quadro.draw_line(Vector2(x, y + 9), Vector2(x + larg, y + 9), VISOR_TINTA, 1.5)
	if _quem != "":
		var l := _mono_forte.get_string_size(_quem, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x + 14.0
		if _transmitindo:
			_quadro.draw_rect(Rect2(x, y + 19, l, 27), VISOR_TINTA, false, 1.5)
		else:
			_quadro.draw_rect(Rect2(x, y + 19, l, 27), VISOR_TINTA)
		_quadro.draw_string(_mono_forte, Vector2(x + 7, y + 39), _quem, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, VISOR_TINTA if _transmitindo else Estilo.VERDE)
		var paginas := maxi(1, ceili(_fala.get_line_count() / float(LINHAS_VISOR)))
		var primeira := int(_tempo_fala / SEGUNDOS_PAGINA) % paginas * LINHAS_VISOR
		for i in mini(LINHAS_VISOR, _fala.get_line_count() - primeira):
			_fala.draw_line(_quadro.get_canvas_item(), Vector2(x, y + 52 + i * 25), primeira + i, VISOR_TINTA)
		if paginas > 1:
			_quadro.draw_string(_mono, Vector2(x, y + 39), "%d/%d" % [primeira / LINHAS_VISOR + 1, paginas], HORIZONTAL_ALIGNMENT_RIGHT, larg, 20, VISOR_TINTA)
	else:
		_quadro.draw_string(_mono, Vector2(x, y + 44), "Canal livre.", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, VISOR_TINTA)
	var base := r.end.y - 14.0
	if _perguntando and _limite > 0.0:
		var blocos := 26
		var acesos := ceili(blocos * clampf(_resta / _limite, 0.0, 1.0))
		for i in blocos:
			var bloco := Rect2(x + i * (larg / blocos), base - 14, larg / blocos - 4.0, 14)
			_quadro.draw_rect(bloco, VISOR_TINTA if i < acesos else Color(VISOR_TINTA, 0.12))
	else:
		_quadro.draw_string(_mono, Vector2(x, base), estado_rede, HORIZONTAL_ALIGNMENT_LEFT, larg, 20, VISOR_TINTA)


## `canto` = canto inferior direito do talão.
func _desenhar_talao(canto: Vector2) -> void:
	var larg_texto := LARGURA_TALAO - 92.0
	var alturas: Array[float] = []
	var titulo := _cabecalho.get_slice("\n", 0)
	var nota := _cabecalho.get_slice("\n", 1) if "\n" in _cabecalho else ""
	var alt_nota := 0.0 if nota == "" else _texto.get_multiline_string_size(nota, HORIZONTAL_ALIGNMENT_LEFT, LARGURA_TALAO - 48.0, 21).y + 4.0
	var total := 58.0 + alt_nota + (46.0 if _destaque != "" else 0.0)
	for t in _opcoes:
		var h := maxf(48.0, _texto.get_multiline_string_size(str(t), HORIZONTAL_ALIGNMENT_LEFT, larg_texto, 24).y + 18.0)
		alturas.append(h)
		total += h
	var r := Rect2(canto.x - LARGURA_TALAO, canto.y - total - 10.0, LARGURA_TALAO, total + 10.0)
	_folha(r)
	var x := r.position.x + 24.0
	var y := r.position.y + 38.0
	_quadro.draw_string(_titulo, Vector2(x, y), titulo, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Estilo.TINTA)
	if _cancelavel:
		_quadro.draw_string(_texto, Vector2(x, y), "Q guarda o rádio", HORIZONTAL_ALIGNMENT_RIGHT, LARGURA_TALAO - 48.0, 20, Color(Estilo.TINTA, 0.7))
	if nota != "":
		_quadro.draw_multiline_string(_texto, Vector2(x, y + 27.0), nota, HORIZONTAL_ALIGNMENT_LEFT, LARGURA_TALAO - 48.0, 21, -1, Estilo.TINTA)
	y += 12.0 + alt_nota
	if _destaque != "":
		_quadro.draw_string(_mono_forte, Vector2(x, y + 34), _destaque, HORIZONTAL_ALIGNMENT_LEFT, -1, 32, Estilo.TINTA)
		y += 46.0
	for i in _opcoes.size():
		var linha := Rect2(r.position.x + 12.0, y, LARGURA_TALAO - 24.0, alturas[i])
		_linhas.append(linha)
		if i == _marcada:
			_quadro.draw_rect(linha, Color(Estilo.AMARELO, 0.45))
		_quadro.draw_line(linha.position, linha.position + Vector2(linha.size.x, 0), Color(Estilo.TINTA, 0.28), 1.0)
		var ficha := Rect2(x, y + 8.0, 32, 32)
		_quadro.draw_rect(ficha, Estilo.AMARELO)
		_quadro.draw_string(_mono_forte, ficha.position + Vector2(0, 24), str(i + 1), HORIZONTAL_ALIGNMENT_CENTER, 32, 22, Estilo.TINTA)
		_quadro.draw_multiline_string(_texto, Vector2(x + 46.0, y + 32.0), str(_opcoes[i]), HORIZONTAL_ALIGNMENT_LEFT, larg_texto, 24, -1, Estilo.TINTA)
		y += alturas[i]
	if not _cola.is_empty():
		_desenhar_cola(Vector2(r.position.x, r.position.y - 14.0))


## Cola dos códigos Q, para quem está começando. `canto` = canto inferior esquerdo.
func _desenhar_cola(canto: Vector2) -> void:
	var meia := ceili(_cola.size() / 2.0)
	var h := 26.0 + meia * 29.0
	_folha(Rect2(canto.x, canto.y - h, LARGURA_TALAO, h))
	for i in _cola.size():
		var p := Vector2(canto.x + 24.0 + (i / meia) * 262.0, canto.y - h + 35.0 + (i % meia) * 29.0)
		_quadro.draw_string(_mono_forte, p, str(_cola[i][0]), HORIZONTAL_ALIGNMENT_LEFT, -1, 21, Estilo.VERMELHO)
		_quadro.draw_string(_texto, p + Vector2(54, 0), str(_cola[i][1]), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Estilo.TINTA)


## Folha destacada do talão: borda de cima serrilhada pelo picote.
func _folha(r: Rect2) -> void:
	var pontos := PackedVector2Array()
	var dentes := 56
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
