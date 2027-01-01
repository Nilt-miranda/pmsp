extends Node3D
## A pelada da quadra: dois times, uma bola e regras de rua. Vive em pessoas/, então congela junto quando o jogador entra num lugar.
## A bola tem física própria (chão, alambrado e gol); ninguém procura caminho, porque dentro da quadra não há o que contornar.
## Para e olha quando a viatura encosta, quando alguém fardado chega a pé e enquanto houver confusão por perto.

const RAIO := 0.11
const MEIA_LARGURA := 7.3
const FUNDO := 1.6 ## da linha do gol até o alambrado
const GOL := 1.5 ## metade da largura
const TRAVE := 2.0
const ENCOSTOU := 37.0 ## do centro da quadra até a viatura
const ALCANCE := 0.75
const GRITOS := ["Gol!", "É gol!", "Golaço!", "Ê, zagueiro!"]

var gols := [0, 0]
var parado_por_policia := false

var _gente := [[], []] ## por time
var _bola: MeshInstance3D
var _vel := Vector3.ZERO
var _com: Node3D ## quem está com a bola
var _ultimo: Node3D
var _t_ultimo := 0.0 ## quanto falta para quem chutou poder pegar de novo
var _t_posse := 0.0
var _t_pensar := 0.0
var _t_pausa := 0.0
var _ja_olhou := false
var _centro: Vector3
var _eixo: Vector3 ## do gol A para o gol B
var _lado: Vector3
var _meio: float ## do centro até a linha do gol


func preparar(p: Dictionary) -> void:
	_centro = ((p.gol_a as Vector3) + (p.gol_b as Vector3)) / 2.0
	var v := ((p.gol_b as Vector3) - (p.gol_a as Vector3)).slide(Vector3.UP)
	_meio = v.length() / 2.0
	_eixo = v.normalized()
	_lado = _eixo.cross(Vector3.UP)
	_bola = MeshInstance3D.new()
	_bola.name = "Bola"
	var m := SphereMesh.new()
	m.radius = RAIO
	m.height = RAIO * 2.0
	m.radial_segments = 16
	m.rings = 8
	var tinta := StandardMaterial3D.new()
	tinta.albedo_texture = _gomos()
	tinta.roughness = 0.6
	m.material = tinta
	_bola.mesh = m
	_bola.visibility_range_end = 110.0
	add_child(_bola)
	_bola.global_position = _centro + Vector3.UP * RAIO


static func _gomos() -> ImageTexture:
	var im := Image.create(32, 16, false, Image.FORMAT_RGB8)
	for y in 16:
		for x in 32:
			im.set_pixel(x, y, Color("2b3a6b") if (x >> 2) % 3 == (y >> 2) % 3 else Color("ece7da"))
	return ImageTexture.create_from_image(im)


## Lugar de cada um no seu campo: o primeiro é o goleiro, os outros se espalham.
func posto(time: int, qual: int) -> Vector3:
	var s := -1.0 if time == 0 else 1.0
	return ponto(s * (_meio - 0.8 if qual == 0 else _meio * 0.35), 0.0 if qual == 0 else (2.6 if qual == 1 else -2.6) * s)


func ponto(x: float, z: float) -> Vector3:
	return _centro + _eixo * x + _lado * z


func entrar(n: Node3D, time: int) -> void:
	_gente[time].append(n)


func bola() -> Vector3:
	return _bola.global_position


func jogando() -> bool:
	return _t_pausa <= 0.0


## Ainda há gente para jogar?
func da_jogo() -> bool:
	return _time(0).size() + _time(1).size() >= 2


func _physics_process(delta: float) -> void:
	_t_pausa -= delta
	_t_ultimo -= delta
	_t_pensar -= delta
	if _com != null and not _joga(_com):
		_com = null
	if _t_pensar <= 0.0:
		_t_pensar = 0.25
		_olhar_em_volta()
		if jogando():
			parado_por_policia = false
			_pensar()
	_mover_bola(delta)


func _joga(n: Variant) -> bool:
	return is_instance_valid(n) and not n.is_queued_for_deletion() and n.dono == "lugar" and n.estado in ["parado", "andando"] and not n.ficha.has("saindo")


func _time(t: int) -> Array:
	return _gente[t].filter(_joga)


# --- Parar para olhar -----------------------------------------------------

func _olhar_em_volta() -> void:
	for f: Dictionary in Populacao._focos:
		if (f.pos as Vector3).distance_to(_centro) < 45.0:
			if jogando():
				_parar(f.pos)
			_t_pausa = 1.5 # enquanto durar a confusão, ninguém volta a jogar
			return
	var visita := _policia()
	if visita == Vector3.INF:
		_ja_olhou = false
	elif not _ja_olhou:
		_ja_olhou = true
		parado_por_policia = true
		_parar(visita)
		_t_pausa = randf_range(7.0, 11.0)
		if da_jogo():
			Populacao.cumprimentar((_time(0) + _time(1)).pick_random())
	elif parado_por_policia and not jogando():
		for n: Node3D in _time(0) + _time(1):
			n.olhar_para(visita)


func _parar(olha: Vector3) -> void:
	for n: Node3D in _time(0) + _time(1):
		n.parar()
		n.animar(["", "", "bracos_cruzados", "olhar_em_volta"].pick_random())
		n.olhar_para(olha)


## De onde vem a polícia: viatura que encostou ou farda a pé. INF se ninguém. Depois de vista, conta até ir embora.
func _policia() -> Vector3:
	for v: Node3D in Veiculos.perto(_centro, ENCOSTOU):
		if v.eh_viatura() and (_ja_olhou or v.velocidade_kmh() < 7.0):
			return v.global_position
	var j := Jogo.jogador
	if j.fardado and j.veiculo == null and j.global_position.distance_to(_centro) < _meio + (14.0 if _ja_olhou else 6.0):
		return j.global_position
	return Vector3.INF


# --- Jogo -----------------------------------------------------------------

func _pensar() -> void:
	var b := _local(bola())
	_t_posse += 0.25
	for t in 2:
		var time := _time(t)
		if time.is_empty():
			continue
		var s := 1.0 if t == 0 else -1.0 # para onde ataca
		var goleiro: Node3D = time[0] if time.size() >= 3 else null
		var livres := time.filter(func(n: Node3D) -> bool: return n != goleiro and n != _com)
		livres.sort_custom(func(a: Node3D, c: Node3D) -> bool:
			return a.global_position.distance_squared_to(bola()) < c.global_position.distance_squared_to(bola()))
		if goleiro and goleiro != _com:
			var gol := ponto(-s * (_meio - 0.7), clampf(b.y * 0.35, -1.1, 1.1))
			if gol.distance_to(goleiro.global_position) > 0.45:
				goleiro.correr_ate(gol, 2.3 if absf(b.x + s * _meio) < 7.0 else 1.4)
			goleiro.olhar_para(bola())
		var nossa: bool = _com != null and _com in time
		for k in livres.size():
			var n: Node3D = livres[k]
			n.olhar_para(bola())
			if k == 0 and not nossa:
				var la := _dentro(bola() + _vel.slide(Vector3.UP) * 0.35)
				n.correr_ate(la, 3.9 if la.distance_to(n.global_position) > 2.0 else 2.6)
				continue
			# Acompanha a jogada aberto de um lado, sem amontoar.
			var aberto := (2.8 + k) * (1.0 if (k + t) % 2 == 0 else -1.0)
			var x := clampf(b.x + s * (3.0 if nossa else -3.5), -_meio + 2.0, _meio - 2.0)
			var vai := ponto(x, clampf(b.y * 0.3 + aberto, -MEIA_LARGURA + 1.0, MEIA_LARGURA - 1.0))
			if vai.distance_to(n.global_position) > 1.2:
				n.correr_ate(vai, 3.2 if vai.distance_to(n.global_position) > 5.0 else 2.1)
		if nossa:
			_conduzir(_com, time, s)


func _conduzir(n: Node3D, time: Array, s: float) -> void:
	var p := _local(n.global_position)
	var marcador: Node3D = null
	for a: Node3D in _time(1 if s > 0.0 else 0):
		if marcador == null or a.global_position.distance_to(n.global_position) < marcador.global_position.distance_to(n.global_position):
			marcador = a
	var apertado: bool = marcador != null and marcador.global_position.distance_to(n.global_position) < 1.3
	if apertado and _t_posse > 0.8 and randf() < 0.22:
		_pegar(marcador)
		return
	if _meio - p.x * s < 8.0 and _t_posse > 0.5 and randf() < 0.4:
		_chutar(n, ponto(s * (_meio + 0.5), randf_range(-2.2, 2.2)), randf_range(10.0, 14.0), randf_range(0.4, 3.2))
		return
	if _t_posse > (0.8 if apertado else 2.2) and randf() < 0.5:
		var amigos := time.filter(func(a: Node3D) -> bool: return a != n and a.global_position.distance_to(n.global_position) > 2.5)
		if not amigos.is_empty():
			var a: Node3D = amigos.pick_random()
			_chutar(n, a.global_position + a.velocity * 0.5, clampf(a.global_position.distance_to(n.global_position) * 1.25, 5.0, 11.0), 0.5)
			return
	n.correr_ate(ponto(clampf(p.x + s * 4.0, -_meio + 1.5, _meio - 1.5), clampf(p.y * 0.8 + sin(_t_posse * 2.0) * 1.5, -MEIA_LARGURA + 1.0, MEIA_LARGURA - 1.0)), 2.9)


func _pegar(n: Node3D) -> void:
	_com = n
	_t_posse = 0.0
	_vel = Vector3.ZERO


func _chutar(n: Node3D, para: Vector3, forca: float, alto: float) -> void:
	_com = null
	_ultimo = n
	_t_ultimo = 0.6
	_vel = (para - bola()).slide(Vector3.UP).normalized() * forca + Vector3.UP * alto
	n.gesto("chutar", 0.5)
	if bola().distance_to(Jogo.jogador.global_position) < 40.0:
		Audio.tocar("bloqueio", bola(), -9.0)


func _mover_bola(delta: float) -> void:
	var antes := bola()
	if _com != null:
		var frente: Vector3 = (_com.velocity as Vector3).slide(Vector3.UP)
		frente = frente.normalized() if frente.length() > 0.5 else -_com.global_basis.z
		var pe := _dentro(_com.global_position + frente * (0.45 + 0.12 * sin(Time.get_ticks_msec() * 0.011)))
		pe.y = _centro.y + RAIO
		_bola.global_position = antes.lerp(pe, minf(1.0, delta * 14.0))
	elif not _voar(antes, delta):
		return
	var andou := (bola() - antes).slide(Vector3.UP)
	if andou.length_squared() > 0.000001:
		_bola.global_rotate(Vector3.UP.cross(andou.normalized()), andou.length() / RAIO)


## Bola solta. false se foi gol (ela já voltou ao meio).
func _voar(antes: Vector3, delta: float) -> bool:
	_vel.y -= 9.8 * delta
	var p := antes + _vel * delta
	if p.y < _centro.y + RAIO:
		p.y = _centro.y + RAIO
		_vel.y = -_vel.y * 0.55 if _vel.y < -0.8 else 0.0
		_vel = _vel.move_toward(Vector3(0, _vel.y, 0), (3.5 if jogando() else 7.0) * delta)
	var l := _local(p)
	if absf(l.x) > _meio and absf(_local(antes).x) <= _meio and absf(l.y) < GOL and p.y < _centro.y + TRAVE and jogando():
		_gol(0 if l.x > 0.0 else 1)
		return false
	if absf(l.x) > _meio + FUNDO and _vel.dot(_eixo) * l.x > 0.0:
		_vel = _vel.bounce(_eixo) * 0.5
		p = antes
	if absf(l.y) > MEIA_LARGURA and _vel.dot(_lado) * l.y > 0.0:
		_vel = _vel.bounce(_lado) * 0.5
		p = antes
	_bola.global_position = p
	if jogando() and p.y < _centro.y + 1.3:
		_dominar(p)
	return true


func _dominar(p: Vector3) -> void:
	for n: Node3D in _time(0) + _time(1):
		if n == _ultimo and _t_ultimo > 0.0:
			continue
		if n.global_position.slide(Vector3.UP).distance_to(p.slide(Vector3.UP)) < ALCANCE and (_vel.length() < 9.0 or randf() < 0.06):
			_pegar(n)
			return


func _gol(time: int) -> void:
	gols[time] += 1
	_t_pausa = 4.0
	_vel = Vector3.ZERO
	_com = null
	var autor: Node3D = _ultimo if _joga(_ultimo) else null
	_ultimo = null
	for t in 2:
		for n: Node3D in _time(t):
			n.parar()
			n.animar("maos_ao_alto" if t == time and (n == autor or randf() < 0.5) else "")
			n.olhar_para(autor.global_position if autor and n != autor else _centro)
	if autor and autor in _gente[time] and randf() < 0.6 and autor.global_position.distance_to(Jogo.jogador.global_position) < 25.0:
		Interface.legenda(autor._como_aparece(), GRITOS.pick_random(), 2.0)
	_bola.global_position = _centro + Vector3.UP * RAIO


func _local(p: Vector3) -> Vector2:
	return Vector2((p - _centro).dot(_eixo), (p - _centro).dot(_lado))


## Jogador não sai da quadra, mas alcança a bola que ficou atrás do gol.
func _dentro(p: Vector3) -> Vector3:
	var l := _local(p)
	return ponto(clampf(l.x, -_meio - FUNDO + 0.4, _meio + FUNDO - 0.4), clampf(l.y, -MEIA_LARGURA + 0.3, MEIA_LARGURA - 0.3))
