extends Node
## Trânsito leve em volta do jogador e a vez de cada um nos cruzamentos.

const MAXIMO := 14
const PERTO := 72.0
const LONGE := 135.0
const SUMIR := 165.0
## Fração do máximo por hora do dia (0h..23h).
const MOVIMENTO := [0.3, 0.2, 0.15, 0.15, 0.25, 0.45, 0.75, 1.0, 1.0, 0.85, 0.8, 0.85, 1.0, 0.9, 0.8, 0.8, 0.9, 1.0, 1.0, 0.95, 0.8, 0.7, 0.6, 0.45]
## Chance de um veículo novo do trânsito ser um dos roubados/furtados do dia.
const CHANCE_ROUBADO := 0.09

var ligado := true
var _ocupados := {} ## nó -> [{"v", "de", "para"}]
var _filas := {} ## nó -> [{"v", "de", "para", "ate"}] por ordem de chegada
var _tempo := 0.0


func limpar() -> void:
	_ocupados.clear()
	_filas.clear()


func _physics_process(delta: float) -> void:
	if not ligado or Jogo.jogador == null or Jogo.estado != Jogo.Estado.JOGANDO or Mundo.em_interior():
		return
	_tempo -= delta
	if _tempo > 0.0:
		return
	_tempo = 0.4
	_retirar()
	if _comuns().size() < desejado():
		_nascer()


func _comuns() -> Array:
	return Veiculos.lista().filter(func(v): return is_instance_valid(v) and v.reciclavel)


func desejado() -> int:
	return int(round(MAXIMO * MOVIMENTO[Relogio.hora()]))


func _retirar() -> void:
	var foco := Jogo.jogador.global_position
	for v: Node3D in _comuns():
		if v.abordado() or not v.ocupantes.is_empty():
			continue
		var d := v.global_position.distance_to(foco)
		var preso: bool = v.ia != null and v.ia.preso_de_vez()
		if d > SUMIR or v.global_position.y < -5.0 or ((d > LONGE or (preso and d > 14.0)) and not Veiculos.a_vista(v.global_position)) \
				or (preso and v.ia.parado_ha > 40.0 and d > 30.0):
			Veiculos.remover(v)


## Enche a rua de uma vez (começo da partida, saída de um interior).
func encher() -> void:
	if not ligado or Jogo.jogador == null or Mundo.em_interior():
		return
	_retirar()
	for i in MAXIMO * 2:
		if _comuns().size() >= desejado():
			return
		_nascer()


func _nascer() -> void:
	var malha := Veiculos.malha
	var foco := Jogo.jogador.global_position
	for tentativa in 10:
		var de := Vector2i(randi() % malha.xs.size(), randi() % malha.zs.size())
		var rumo := randi() % 4
		var para := malha.vizinho(de, rumo)
		if para == malha.NENHUM or malha.interditado(de, para):
			continue
		var a := malha.centro(de)
		var pos := a + malha.RUMOS[rumo] * randf_range(20.0, a.distance_to(malha.centro(para)) - 24.0) + malha.faixa(de, rumo)
		var estacionado := malha.largura(de, rumo) > 12.0 and randf() < 0.22
		if estacionado:
			pos += malha.direita(rumo) * 2.85
		var d := pos.distance_to(foco)
		if d < PERTO or d > LONGE or (d < 105.0 and Veiculos.a_vista(pos)) or not Veiculos.lugar_livre(pos, 11.0):
			continue
		var ficha := {}
		if randf() < CHANCE_ROUBADO:
			ficha = Veiculos.roubado_fora_de_cena()
		if ficha.is_empty():
			ficha = Veiculos.nova_ficha(_sortear_modelo())
		var v: Node3D = Veiculos.criar(ficha.modelo, Transform3D(Basis.looking_at(malha.RUMOS[rumo]), pos), ficha)
		v.reciclavel = true
		if not estacionado:
			v.linear_velocity = malha.RUMOS[rumo] * 7.0
			v.circular(randf_range(34.0, 48.0))
		return


## Ver Veiculos.soltar_perto. Percorre todos os trechos em vez de sortear: se couber, acha.
func soltar(ficha: Dictionary, pos: Vector3, minimo: float, maximo: float) -> Node3D:
	var malha := Veiculos.malha
	var foco: Vector3 = Jogo.jogador.global_position if Jogo.jogador and not Mundo.em_interior() else pos
	var escondidos: Array[Transform3D] = []
	var longe: Array[Transform3D] = []
	for ix in malha.xs.size():
		for iz in malha.zs.size():
			for rumo in 4:
				var de := Vector2i(ix, iz)
				var para := malha.vizinho(de, rumo)
				if para == malha.NENHUM or malha.interditado(de, para):
					continue
				var a := malha.centro(de) + malha.faixa(de, rumo)
				var t := 20.0
				while t < malha.centro(de).distance_to(malha.centro(para)) - 24.0:
					var p: Vector3 = a + malha.RUMOS[rumo] * t
					t += 6.0
					var d := Vector2(p.x - pos.x, p.z - pos.z).length()
					if d < minimo or d > maximo or not Veiculos.lugar_livre(p, 11.0) or p.distance_to(foco) < 15.0:
						continue
					var onde := Transform3D(Basis.looking_at(malha.RUMOS[rumo]), p)
					if not Veiculos.a_vista(p):
						escondidos.append(onde)
					elif p.distance_to(foco) > 80.0:
						longe.append(onde)
	var opcoes := longe if escondidos.is_empty() else escondidos
	if opcoes.is_empty():
		return null
	var onde: Transform3D = opcoes.pick_random()
	var v: Node3D = Veiculos.criar(ficha.get("modelo", "hatch"), onde, ficha)
	v.linear_velocity = -onde.basis.z * 7.0
	v.circular(randf_range(34.0, 48.0))
	return v


func _sortear_modelo() -> String:
	var tipos: Dictionary = Dados.ler("res://veiculos/dados/tipos.json")
	var total := 0.0
	for t: String in tipos:
		total += float(tipos[t].peso)
	var r := randf() * total
	for t: String in tipos:
		r -= float(tipos[t].peso)
		if r < 0.0:
			return t
	return "hatch"


# --- Cruzamentos -----------------------------------------------------------------------------

## True se o veículo pode entrar agora. `forcar`: já está dentro ou é urgente (só registra a presença).
func pedir_cruzamento(no: Vector2i, v: Node3D, de: int, para: int, forcar: bool) -> bool:
	var dentro: Array = _ocupados.get_or_add(no, [])
	for k in range(dentro.size() - 1, -1, -1):
		if not is_instance_valid(dentro[k].v):
			dentro.remove_at(k)
		elif dentro[k].v == v:
			return true
	var agora := Engine.get_physics_frames()
	var fila: Array = _filas.get(no, []).filter(func(f): return is_instance_valid(f.v) and f.ate > agora)
	_filas[no] = fila
	var meu := fila.find_custom(func(f): return f.v == v)
	if not forcar:
		if meu < 0:
			fila.append({"v": v, "de": de, "para": para})
			meu = fila.size() - 1
		fila[meu].ate = agora + 90
		for o: Dictionary in dentro:
			if _conflito(de, para, o.de, o.para):
				return false
		for k in meu:
			if _conflito(de, para, fila[k].de, fila[k].para) and not _saida_cheia(no, fila[k].para, fila[k].v):
				return false
		if _saida_cheia(no, para, v) or _alguem_atravessando(no, v):
			return false
	if meu >= 0:
		fila.remove_at(meu)
	dentro.append({"v": v, "de": de, "para": para})
	return true


func sair_do_cruzamento(no: Vector2i, v: Node3D) -> void:
	var dentro: Array = _ocupados.get(no, [])
	for k in range(dentro.size() - 1, -1, -1):
		if not is_instance_valid(dentro[k].v) or dentro[k].v == v:
			dentro.remove_at(k)


func _conflito(de_a: int, para_a: int, de_b: int, para_b: int) -> bool:
	if de_a == de_b:
		return false
	if para_a == para_b:
		return true
	# Quem vira à direita só disputa a rua de saída.
	if para_a == (de_a + 1) % 4 or para_b == (de_b + 1) % 4:
		return false
	# Sentidos opostos só não se cruzam se ambos seguem reto.
	return not (de_a == (de_b + 2) % 4 and para_a == de_a and para_b == de_b)


## Não entra se não couber do outro lado: é o que evita fechar o cruzamento.
func _saida_cheia(no: Vector2i, para: int, v: Node3D) -> bool:
	var malha := Veiculos.malha
	var m := malha.meias(no)
	var p := malha.centro(no) + malha.faixa(no, para) + malha.RUMOS[para] * ((m.x if para % 2 == 0 else m.y) + 5.0)
	for o: Node3D in Veiculos.lista():
		if not is_instance_valid(o) or o == v or o.linear_velocity.length_squared() >= 2.0 or o.global_position.distance_squared_to(p) >= 20.0:
			continue
		# Carro largado ali não vai sair: esperar por ele fecharia a rua para sempre. Passa e contorna.
		if o.ia != null and o.ia.modo != "":
			return true
	return false


## Alguém que não segue as regras (jogador, fugitivo) cruzando agora ou no próximo segundo.
func _alguem_atravessando(no: Vector2i, v: Node3D) -> bool:
	var c := Veiculos.malha.centro(no)
	var m := Veiculos.malha.meias(no)
	for o: Node3D in Veiculos.lista():
		if not is_instance_valid(o) or o == v or o.linear_velocity.length_squared() < 4.0:
			continue
		if o.ia != null and o.ia.modo in ["circular", "rota", "encostar"]:
			continue
		for t: float in [0.0, 1.0]:
			var p: Vector3 = o.global_position + o.linear_velocity * t
			if absf(p.x - c.x) < m.x + 1.0 and absf(p.z - c.z) < m.y + 1.0:
				return true
	return false
