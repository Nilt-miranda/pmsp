extends Control
## Recorte do guia de ruas no canto do HUD: gira com a câmera, com você, a viatura, o objetivo, a marca e o caminho.
## Barato de propósito: ruas e sinais são desenhados uma vez e só mudam de lugar; o caminho é refeito no máximo a cada INTERVALO.

const Estilo := preload("res://interface/estilo.gd")
const TAMANHO := Vector2(320, 200)
const CENTRO := Vector2(160, 122) ## você fica um pouco abaixo do meio: importa mais o que vem pela frente.
const PIXELS_A_PE := 1.45 ## por metro
const PIXELS_DIRIGINDO := 1.0
const INTERVALO := 0.4
const PASSO := 4.0 ## metros andados para o caminho mudar
const PERTO := 12.0
const PULSO := 1.8 ## segundos de cada pulsada de quem chama
const RUA := Color("#666C70")
const RUA_BORDA := Color("#0C0E10")
const CANETA := Color("#24477A") ## a mesma da marca no guia de ruas
## Lugares que são chão, não prédio: no minimapa e, mais claros, no guia de papel.
const ABERTOS := {"praca": Color("#4B5C3C"), "quadra": Color("#7C4F3A"), "estacionamento": Color("#4A5258"), "posto": Color("#4A5258")}
const PREDIO := Color("#8E8672")
const CAMINHO_MARCA := Color("#7FB2EA")
const CAMINHO_OBJETIVO := Color("#E8656D")

## Caminho mostrado agora, em metros (x, z). Vazio = nenhum.
var caminho := PackedVector2Array()
var recalculos := 0

var _chao := Node2D.new()
var _linha := Node2D.new()
var _voce := Node2D.new()
var _norte := Node2D.new()
var _viatura := Node2D.new()
var _objetivo := Node2D.new()
var _marca := Node2D.new()
var _chamado := Node2D.new() ## quem acena para a polícia na calçada
var _tempo_pulso := 0.0
var _cor := CAMINHO_MARCA
var _escala := PIXELS_A_PE
var _giro := 0.0
var _dentro := false
var _tempo := 0.0
var _calculado := [] ## [dirigindo, de, alvo, cor] do último cálculo


func _init() -> void:
	custom_minimum_size = TAMANHO
	size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chao.draw.connect(_desenhar_chao)
	_linha.draw.connect(_desenhar_caminho)
	_voce.draw.connect(_desenhar_voce)
	_norte.draw.connect(_desenhar_norte)
	_viatura.draw.connect(_desenhar_viatura)
	_objetivo.draw.connect(_desenhar_objetivo)
	_marca.draw.connect(_desenhar_marca)
	_chamado.draw.connect(_desenhar_chamado)
	_chamado.visible = false
	add_child(_chao)
	_chao.add_child(_linha)
	for s: Node2D in [_norte, _viatura, _objetivo, _marca, _chamado, _voce]:
		add_child(s)
	var moldura := Control.new()
	moldura.set_anchors_preset(Control.PRESET_FULL_RECT)
	moldura.mouse_filter = Control.MOUSE_FILTER_IGNORE
	moldura.draw.connect(func() -> void: moldura.draw_rect(Rect2(Vector2.ZERO, moldura.size).grow(-1.0), Estilo.ASFALTO, false, 3.0))
	add_child(moldura)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Estilo.ASFALTO)


func _process(delta: float) -> void:
	if not is_visible_in_tree() or not is_instance_valid(Jogo.jogador):
		return
	_dentro = Mundo.interior_atual != ""
	var carro := _carro()
	_escala = lerpf(_escala, PIXELS_DIRIGINDO if carro else PIXELS_A_PE, minf(1.0, delta * 3.0))
	var eu := _posicao()
	_girar()
	_chao.transform = Transform2D(_giro, Vector2(_escala, _escala), 0.0, CENTRO) * Transform2D(0.0, -Vector2(eu.x, eu.z))

	_voce.position = CENTRO
	var frente: Vector3 = -(carro if carro else Jogo.jogador as Node3D).global_basis.z
	_voce.rotation = 0.0 if _dentro else Vector2(frente.x, frente.z).angle() + PI / 2.0 + _giro
	_norte.position = na_borda(CENTRO + Vector2.UP.rotated(_giro) * 1000.0, 13.0)

	var v := _nossa_viatura()
	_viatura.visible = v != null and v != carro
	if _viatura.visible:
		_viatura.position = na_borda(na_tela(v.global_position))
		var f := -v.global_basis.z
		_viatura.rotation = Vector2(f.x, f.z).angle() + PI / 2.0 + _giro
	var alvo: Variant = _ponto_objetivo()
	_objetivo.visible = alvo != null
	if alvo != null:
		_objetivo.position = na_borda(na_tela(alvo))
	_marca.visible = not Interface.marca.is_empty()
	if _marca.visible:
		_marca.position = na_borda(na_tela(Interface.marca.pos))
	var quem: Variant = _quem_chama()
	_chamado.visible = quem != null
	if quem != null:
		_chamado.position = na_borda(na_tela(quem))
		_tempo_pulso = fmod(_tempo_pulso + delta, PULSO)
		_chamado.scale = Vector2.ONE * (1.05 + 0.25 * sin(_tempo_pulso / PULSO * TAU))

	_tempo -= delta
	if _tempo <= 0.0:
		_tempo = INTERVALO
		_conferir_caminho(eu, carro, alvo)


# ---------- Onde está cada coisa ----------

func na_tela(p: Vector3) -> Vector2:
	return _chao.transform * Vector2(p.x, p.z)


## Traz para a beirada, na direção certa, o que ficou fora do recorte.
func na_borda(p: Vector2, folga: float = 15.0) -> Vector2:
	var r := Rect2(Vector2.ZERO, TAMANHO).grow(-folga)
	if r.has_point(p):
		return p
	var d := p - CENTRO
	var t := 1.0
	if absf(d.x) > 0.001:
		t = minf(t, ((r.end.x if d.x > 0.0 else r.position.x) - CENTRO.x) / d.x)
	if absf(d.y) > 0.001:
		t = minf(t, ((r.end.y if d.y > 0.0 else r.position.y) - CENTRO.y) / d.y)
	return CENTRO + d * t


## Dentro de um prédio (que fica fora do mapa) vale a porta dele.
func _posicao() -> Vector3:
	return Dados.vetor(Dados.lugar(Mundo.interior_atual).porta) if _dentro else Jogo.jogador.global_position


func _girar() -> void:
	var cam := get_viewport().get_camera_3d()
	if _dentro or cam == null:
		_giro = 0.0
		return
	var f := Vector2(-cam.global_basis.z.x, -cam.global_basis.z.z)
	if f.length() > 0.05:
		_giro = -PI / 2.0 - f.angle()


func _carro() -> Node3D:
	var v: Variant = Jogo.jogador.get("veiculo")
	return v if is_instance_valid(v) else null


func _nossa_viatura() -> Node3D:
	var quartel := Interface.sistema("Quartel")
	var v: Variant = quartel.viatura if quartel else null
	return v if is_instance_valid(v) and v.is_inside_tree() else null


## Objetivo dentro de prédio não tem lugar na rua.
func _ponto_objetivo() -> Variant:
	var p: Variant = Interface.ponto_objetivo()
	return p if p != null and p.y > -100.0 else null


## Onde está quem denuncia na calçada, enquanto ainda espera a polícia; senão null. Lê o estado em vez dos sinais,
## porque carregar ou voltar ao menu descarta o acontecimento sem avisar. Flagrante e roubado parado não aparecem de propósito.
func _quem_chama() -> Variant:
	var oc := Interface.sistema("Ocorrencias")
	if oc == null or _dentro:
		return null
	var ev: Dictionary = oc.rua.atual()
	if ev.get("tipo", "") != "denuncia" or ev.fase != "espera":
		return null
	return ev.npc.global_position if is_instance_valid(ev.npc) and ev.npc.is_inside_tree() else ev.pos


# ---------- Caminho ----------

## A marca que o jogador fez vale mais que o objetivo.
func _conferir_caminho(eu: Vector3, carro: Node3D, objetivo: Variant) -> void:
	var tem_marca: bool = not Interface.marca.is_empty()
	var alvo: Variant = Interface.marca.pos if tem_marca else objetivo
	if alvo == null or Vector2(alvo.x - eu.x, alvo.z - eu.z).length() < PERTO:
		_calculado = []
		_mostrar(PackedVector2Array())
		return
	var dirigindo := carro != null
	var cor := CAMINHO_MARCA if tem_marca else CAMINHO_OBJETIVO
	if not _calculado.is_empty() and _calculado[0] == dirigindo and _calculado[3] == cor \
			and eu.distance_to(_calculado[1]) < PASSO and alvo.distance_to(_calculado[2]) < PASSO:
		return
	_calculado = [dirigindo, eu, alvo, cor]
	_cor = cor
	recalculos += 1
	var r: PackedVector3Array = Veiculos.rota(eu, alvo, -carro.global_basis.z) if dirigindo else Mundo.rota_a_pe(eu, alvo)
	var de := Vector2(eu.x, eu.z)
	var pts := PackedVector2Array()
	for p in r:
		pts.append(Vector2(p.x, p.z))
	# O primeiro ponto pode ter ficado para trás.
	if pts.size() >= 2 and (de - pts[0]).dot(pts[1] - pts[0]) > 0.0:
		pts.remove_at(0)
	pts.insert(0, de)
	pts.append(Vector2(alvo.x, alvo.z))
	_mostrar(pts)


func _mostrar(pts: PackedVector2Array) -> void:
	if pts.is_empty() and caminho.is_empty():
		return
	caminho = pts
	_linha.queue_redraw()


# ---------- Desenho (uma vez cada) ----------

func _desenhar_chao() -> void:
	var m := Dados.mapa()
	var l := float(m.limite)
	_chao.draw_rect(Rect2(-l, -l, 2.0 * l, 2.0 * l), Color("#23282B"))
	for id: String in m.lugares:
		var t: Dictionary = m.lugares[id].terreno
		var r := Rect2(t.x[0], t.z[0], t.x[1] - t.x[0], t.z[1] - t.z[0])
		_chao.draw_rect(r, ABERTOS.get(id, PREDIO))
		_chao.draw_rect(r, RUA_BORDA, false, 1.5) # vizinhos colados não viram um bloco só
	var a: float = m.ruas.extensao[0]
	var z: float = m.ruas.extensao[1]
	for passo in 2:
		var cor := RUA_BORDA if passo == 0 else RUA
		var extra := 3.0 if passo == 0 else 0.0
		for r: Dictionary in m.ruas.norte_sul:
			_chao.draw_line(Vector2(r.x, a), Vector2(r.x, z), cor, r.largura + extra, true)
		for r: Dictionary in m.ruas.leste_oeste:
			_chao.draw_line(Vector2(a, r.z), Vector2(z, r.z), cor, r.largura + extra, true)


func _desenhar_caminho() -> void:
	if caminho.size() >= 2:
		_linha.draw_polyline(caminho, _cor, 4.0, true)


func _desenhar_voce() -> void:
	var pts := PackedVector2Array([Vector2(0, -14), Vector2(10, 11), Vector2(0, 6), Vector2(-10, 11)])
	_voce.draw_colored_polygon(pts, Estilo.PAPEL)
	pts.append(pts[0])
	_voce.draw_polyline(pts, Estilo.ASFALTO, 2.0, true)


func _desenhar_norte() -> void:
	_norte.draw_rect(Rect2(-10, -11, 20, 22), Estilo.ASFALTO)
	_norte.draw_string(Estilo.fonte(800), Vector2(-9, 8), "N", HORIZONTAL_ALIGNMENT_CENTER, 18, 20, Estilo.PAPEL)


## Viatura vista de cima, com a barra de luz.
func _desenhar_viatura() -> void:
	_viatura.draw_rect(Rect2(-8, -13, 16, 26), Estilo.ASFALTO)
	_viatura.draw_rect(Rect2(-6, -11, 12, 22), Estilo.PAPEL)
	_viatura.draw_rect(Rect2(-6, -2, 12, 5), Estilo.VERMELHO)


func _desenhar_objetivo() -> void:
	_disco(_objetivo)
	_objetivo.draw_arc(Vector2.ZERO, 7.0, 0.0, TAU, 24, Estilo.VERMELHO, 3.5, true)


func _desenhar_marca() -> void:
	_disco(_marca)
	for s: float in [-1.0, 1.0]:
		_marca.draw_line(Vector2(-6, -6 * s), Vector2(6, 6 * s), CANETA, 3.5, true)


func _desenhar_chamado() -> void:
	_chamado.draw_circle(Vector2.ZERO, 10.0, Estilo.ASFALTO, true, -1.0, true)
	_chamado.draw_circle(Vector2.ZERO, 7.5, Estilo.AMARELO, true, -1.0, true)


func _disco(no: Node2D) -> void:
	no.draw_circle(Vector2.ZERO, 14.0, Estilo.ASFALTO, true, -1.0, true)
	no.draw_circle(Vector2.ZERO, 12.0, Estilo.PAPEL, true, -1.0, true)
