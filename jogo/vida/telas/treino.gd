extends "res://vida/telas/tela.gd"
## Minijogos de treino numa ficha no pé da tela, com o cenário aparecendo atrás. Decide com o desempenho 0..1 ou null.
## Jogos: "ritmo" (acertar a passagem), "profundidade" (segurar e soltar), "controle" (manter na faixa), "sequencia" (teclas).

const LARGURA := 860.0
const ALTURA := 270.0
const PREPARO := 1.6
const FIM := 1.5
const TECLAS := {"A": "mover_esquerda", "D": "mover_direita", "W": "mover_frente", "S": "mover_tras"}

var jogo := ""
var feitas := 0
var notas: Array[float] = []
var acabou := false
## Estado da régua: ponteiro e faixa alvo em 0..1.
var ponteiro := 0.0
var alvo := 0.5
var meia_faixa := 0.1
var fila: Array[String] = []

var _ex: Dictionary
var _cansaco := 0.0
var _total := 1
var _tempo := -PREPARO
var _segurando := false
var _sentido := 1.0
var _subindo := false
var _espera := 0.0
var _limite := 1.2
var _dentro := 0.0
var _velocidade := 0.0
var _espera_fim := 0.0
var _clarao := 0.0
var _sorte := RandomNumberGenerator.new()


func _init(exercicio: Dictionary, fadiga: float) -> void:
	super()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ex = exercicio
	jogo = exercicio.jogo
	_cansaco = clampf(fadiga / 100.0, 0.0, 1.0)
	_total = int(exercicio.get("repeticoes", 1))
	_sorte.randomize()
	if jogo == "sequencia":
		for i in _total:
			fila.append(TECLAS.keys()[_sorte.randi() % 4])
	_nova_repeticao()


## Quanto mais cansado e mais perto do fim, mais estreita a faixa.
func _nova_repeticao() -> void:
	var andamento := feitas / float(_total)
	_espera = 0.0
	match jogo:
		"ritmo":
			alvo = _sorte.randf_range(0.3, 0.7)
			meia_faixa = lerpf(0.105, 0.065, _cansaco) * lerpf(1.0, 0.75, andamento)
			_sentido = 1.0
			_subindo = false
		"profundidade":
			alvo = _sorte.randf_range(0.6, 0.82)
			meia_faixa = lerpf(0.095, 0.06, _cansaco) * lerpf(1.0, 0.8, andamento)
			_subindo = false
		"controle":
			meia_faixa = lerpf(0.13, 0.09, _cansaco)
		"sequencia":
			_limite = lerpf(1.25, 0.8, andamento) * lerpf(1.0, 0.85, _cansaco)


func resultado() -> float:
	if jogo == "controle":
		return clampf(_dentro / float(_ex.segundos), 0.0, 1.0)
	var soma := 0.0
	for n in notas:
		soma += n
	return clampf(soma / _total, 0.0, 1.0)


func _process(delta: float) -> void:
	passo(delta)
	queue_redraw()


## Avança o jogo. Público para o teste jogar sem janela.
func passo(delta: float) -> void:
	_clarao = maxf(0.0, _clarao - delta * 4.0)
	if acabou:
		_espera_fim += delta
		if _espera_fim >= FIM:
			decidir(resultado())
		return
	_tempo += delta
	if _tempo < 0.0:
		return
	match jogo:
		"ritmo":
			_passo_ritmo(delta)
		"profundidade":
			_passo_profundidade(delta)
		"controle":
			_passo_controle(delta)
		"sequencia":
			_espera += delta
			if _espera >= _limite:
				_anotar(0.0)


## A barra sobe e desce; depois do toque volta ao peito antes da próxima.
func _passo_ritmo(delta: float) -> void:
	if _subindo:
		ponteiro = maxf(0.0, ponteiro - delta * 0.8)
		if ponteiro == 0.0:
			_nova_repeticao()
		return
	ponteiro += _sentido * delta * lerpf(0.42, 0.62, feitas / float(_total))
	if ponteiro >= 1.0:
		_sentido = -1.0
	elif ponteiro <= 0.0 and _sentido < 0.0:
		_fechar(0.0)


func _passo_profundidade(delta: float) -> void:
	if _subindo:
		ponteiro = maxf(0.0, ponteiro - delta * 0.7)
		if ponteiro == 0.0:
			_nova_repeticao()
	elif _segurando:
		_espera = 0.0
		ponteiro += delta * lerpf(0.42, 0.55, _cansaco)
		if ponteiro >= 1.0:
			ponteiro = 1.0
			_fechar(0.0)
	else:
		_espera += delta
		if _espera > 4.0:
			_fechar(0.0)


## Encerra a repetição e devolve o ponteiro ao começo.
func _fechar(valor: float) -> void:
	_subindo = true
	_anotar(valor)


func _passo_controle(delta: float) -> void:
	_velocidade += (0.95 if _segurando else -0.85) * delta
	_velocidade = clampf(_velocidade, -0.5, 0.5)
	ponteiro = clampf(ponteiro + _velocidade * delta, 0.0, 1.0)
	if ponteiro == 0.0 or ponteiro == 1.0:
		_velocidade = 0.0
	alvo = 0.5 + 0.2 * sin(_tempo * 0.7) + 0.1 * sin(_tempo * 1.57 + 1.0)
	if absf(ponteiro - alvo) <= meia_faixa:
		_dentro += delta
	if _tempo >= float(_ex.segundos):
		acabou = true


## Espaço apertado ou solto.
func espaco(apertou: bool) -> void:
	_segurando = apertou
	if acabou or _tempo < 0.0:
		return
	if jogo == "ritmo" and apertou and not _subindo and ponteiro > 0.05:
		_fechar(_precisao())
	elif jogo == "profundidade" and not apertou and not _subindo and ponteiro > 0.05:
		_fechar(_precisao())


func tecla(letra: String) -> void:
	if acabou or _tempo < 0.0 or jogo != "sequencia":
		return
	_anotar(0.65 + 0.35 * (1.0 - _espera / _limite) if letra == fila[feitas] else 0.0)


func _precisao() -> float:
	var d := absf(ponteiro - alvo) / meia_faixa
	return 1.0 - 0.35 * d if d <= 1.0 else 0.0


func _anotar(valor: float) -> void:
	notas.append(valor)
	feitas += 1
	if valor > 0.0:
		_clarao = 1.0
		if is_inside_tree():
			Audio.tocar("ferro_academia" if jogo in ["ritmo", "profundidade"] else "soco", null, -8.0)
	if feitas >= _total:
		acabou = true
	elif jogo == "sequencia":
		_nova_repeticao()


func _input(evento: InputEvent) -> void:
	if evento.is_echo() or not evento is InputEventKey:
		return
	if evento.is_action("pular"):
		get_viewport().set_input_as_handled()
		espaco(evento.is_pressed())
		return
	if evento.is_pressed():
		for letra: String in TECLAS:
			if evento.is_action(TECLAS[letra]):
				get_viewport().set_input_as_handled()
				tecla(letra)
				return


# --- Desenho ---

func _draw() -> void:
	var r := Rect2((size.x - LARGURA) / 2.0, size.y - ALTURA - 56.0, LARGURA, ALTURA)
	draw_style_box(theme.get_stylebox("panel", "Talao"), r)
	var x := r.position.x + 36.0
	var larg := LARGURA - 72.0
	_escrever(_ex.nome, Vector2(x, r.position.y + 48), 32, 800)
	if acabou:
		_escrever("%d%%" % int(roundf(resultado() * 100.0)), Vector2(x, r.position.y + 160), 72, 800)
		_escrever("Rendimento %s." % Vida.academia.nota(resultado()), Vector2(x + 200, r.position.y + 152), 28, 700)
		return
	draw_string(Estilo.fonte(500), Vector2(x, r.position.y + 48), "Esc larga o treino", HORIZONTAL_ALIGNMENT_RIGHT, larg, 20, Estilo.TINTA_FRACA)
	_escrever(_ex.ajuda, Vector2(x, r.position.y + 82), 22, 500, Estilo.TINTA_FRACA)
	if jogo == "sequencia":
		_desenhar_fila(Vector2(x, r.position.y + 100), larg)
	else:
		_desenhar_regua(Rect2(x, r.position.y + 118, larg, 44))
	_desenhar_contagem(Vector2(x, r.end.y - 62), larg)


func _escrever(t: String, p: Vector2, tam: int, peso: int, cor: Color = Estilo.TINTA) -> void:
	draw_string(Estilo.fonte(peso), p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, cor)


func _desenhar_regua(r: Rect2) -> void:
	draw_rect(Rect2(r.position.x + r.size.x * (alvo - meia_faixa), r.position.y, r.size.x * meia_faixa * 2.0, r.size.y), Estilo.AMARELO)
	draw_rect(r, Estilo.TINTA, false, 2.0)
	for i in 21:
		var mx := lerpf(r.position.x, r.end.x, i / 20.0)
		draw_line(Vector2(mx, r.end.y), Vector2(mx, r.end.y - (14.0 if i % 5 == 0 else 8.0)), Color(Estilo.TINTA, 0.55), 1.5)
	var px := lerpf(r.position.x, r.end.x, ponteiro)
	draw_rect(Rect2(px - 4.0, r.position.y - 9.0, 8.0, r.size.y + 18.0), Estilo.TINTA)


func _desenhar_fila(p: Vector2, larg: float) -> void:
	for i in 5:
		if feitas + i >= fila.size():
			break
		var lado := 74.0 if i == 0 else 52.0
		var q := Rect2(p.x + (0.0 if i == 0 else 190.0 + (i - 1) * 150.0), p.y + (74.0 - lado) / 2.0, lado, lado)
		draw_rect(q, Estilo.AMARELO if i == 0 else Color(Estilo.TINTA, 0.08))
		draw_rect(q, Estilo.TINTA, false, 2.0)
		var letra := fila[feitas + i]
		draw_string(Estilo.fonte(700, true), q.position + Vector2(0, lado * 0.7), letra, HORIZONTAL_ALIGNMENT_CENTER, lado, int(lado * 0.6), Estilo.TINTA)
		_escrever(_ex.golpes[letra], Vector2(q.end.x + 8.0, q.get_center().y + 7.0), 20, 700 if i == 0 else 500)
	draw_rect(Rect2(p.x, p.y + 82.0, larg * clampf(1.0 - _espera / _limite, 0.0, 1.0), 6.0), Estilo.TINTA)


## Repetições em pauzinhos, como se marca treino na ficha; no controle, o tempo que falta.
func _desenhar_contagem(p: Vector2, larg: float) -> void:
	if _tempo < 0.0:
		_escrever("Prepare-se", p + Vector2(0, 28), 28, 700)
		return
	if jogo == "controle":
		_escrever("Faltam %d s" % ceili(_ex.segundos - _tempo), p + Vector2(0, 28), 26, 700)
		draw_string(Estilo.fonte(600, true), p + Vector2(0, 28), "%d%% na faixa" % int(100.0 * _dentro / maxf(_tempo, 0.1)), HORIZONTAL_ALIGNMENT_RIGHT, larg, 24, Estilo.TINTA)
		return
	for i in _total:
		var x := p.x + i * 24.0 + (i / 5) * 10.0
		if i >= notas.size():
			draw_line(Vector2(x, p.y + 32), Vector2(x + 10, p.y + 32), Color(Estilo.TINTA, 0.35), 2.0)
			continue
		var cor := Estilo.VERMELHO if notas[i] == 0.0 else Estilo.TINTA
		var grosso := 4.0 + (3.0 * _clarao if i == notas.size() - 1 else 0.0)
		if notas[i] == 0.0:
			draw_line(Vector2(x, p.y + 10), Vector2(x + 14, p.y + 28), cor, 3.0, true)
			draw_line(Vector2(x + 14, p.y + 10), Vector2(x, p.y + 28), cor, 3.0, true)
		else:
			draw_line(Vector2(x + 7, p.y + 2), Vector2(x + 4, p.y + 32), cor, grosso, true)
