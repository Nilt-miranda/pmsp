extends Node
## Roubados do dia que não circulam: 1 ou 2 ficam estacionados perto da porta de um lugar conhecido.
## O carro só existe com o jogador por perto, sempre na mesma vaga, e nasce e some fora da vista.

const LUGARES := ["padaria", "academia", "bar", "mercado", "hospital", "praca"]
const RAIO_LUGAR := 60.0
const CRIAR := 125.0
const NA_VISTA := 80.0 ## daqui para longe pode aparecer mesmo à vista
const LONGE := 135.0
const SUMIR := 165.0

## [{"placa", "lugar", "x", "z", "rumo"}]; rumo -1 = vaga ainda não escolhida.
var lista: Array[Dictionary] = []
var _nos := {} ## placa -> veículo em cena
var _falhas := {} ## placa -> quantas vezes a vaga estava ocupada na hora de criar
var _saindo: Array = [] ## recuperados que somem quando ninguém olha
var _tempo := 0.0


func limpar() -> void:
	lista.clear()
	_nos.clear()
	_saindo.clear()
	_falhas.clear()


func tem(placa: String) -> bool:
	return lista.any(func(e: Dictionary) -> bool: return e.placa == placa)


## Escolhe 1 ou 2 entre as placas do dia. Quem está em cena continua onde está.
func sortear(placas: Array) -> void:
	lista = lista.filter(func(e: Dictionary) -> bool: return placas.has(e.placa) and is_instance_valid(_nos.get(e.placa)))
	var quantos := randi_range(1, 2)
	var fora: Array = placas.filter(func(p: String) -> bool: return not tem(p) and Veiculos.por_placa(p) == null)
	fora.shuffle()
	var lugares := LUGARES.filter(func(l: String) -> bool: return not lista.any(func(e: Dictionary) -> bool: return e.lugar == l))
	lugares.shuffle()
	while lista.size() < quantos and not fora.is_empty() and not lugares.is_empty():
		var e := {"placa": fora.pop_back(), "lugar": lugares.pop_back(), "x": 0.0, "z": 0.0, "rumo": -1}
		if _escolher_vaga(e):
			lista.append(e)


func _escolher_vaga(e: Dictionary) -> bool:
	var m: Dictionary = Veiculos.medidas(Veiculos.registro[e.placa].modelo)
	var vagas: Array = Veiculos.vagas().perto(Dados.vetor(Dados.lugar(e.lugar).porta), m.comprimento, m.largura, RAIO_LUGAR) \
		.filter(func(v: Dictionary) -> bool: return Veiculos.vagas().livre(v.t, m.comprimento, m.largura))
	if vagas.is_empty():
		return false
	# Entre as mais próximas da porta, não sempre a mesma.
	var perto := vagas.filter(func(v: Dictionary) -> bool: return v.d < vagas[0].d + 14.0)
	var t: Transform3D = perto.pick_random().t
	# Em centímetros, para voltar do save exatamente igual.
	e.x = float("%.2f" % t.origin.x)
	e.z = float("%.2f" % t.origin.z)
	e.rumo = Veiculos.malha.rumo_de(-t.basis.z)
	return true


## Recuperado: sai da lista já e da rua assim que ninguém estiver olhando.
func recuperar(placa: String) -> void:
	lista = lista.filter(func(e: Dictionary) -> bool: return e.placa != placa)
	if is_instance_valid(_nos.get(placa)):
		_saindo.append(_nos[placa])
	_nos.erase(placa)


func _physics_process(delta: float) -> void:
	_tempo -= delta
	if _tempo > 0.0:
		return
	_tempo = 0.7
	atualizar()


## `cena_nova`: o jogador acabou de chegar (começo da partida, saída de um interior) e nada apareceu diante dele.
func atualizar(cena_nova := false) -> void:
	if Jogo.jogador == null or Jogo.estado != Jogo.Estado.JOGANDO or Mundo.em_interior():
		return
	var foco: Vector3 = Jogo.jogador.global_position
	for v: Variant in _saindo.duplicate():
		if not is_instance_valid(v):
			_saindo.erase(v)
		elif _pode_sumir(v) and v.global_position.distance_to(foco) > 25.0 and not Veiculos.a_vista(v.global_position):
			_saindo.erase(v)
			Veiculos.remover(v)
	for e in lista:
		var v: Variant = _nos.get(e.placa)
		if is_instance_valid(v):
			var d: float = v.global_position.distance_to(foco)
			if _pode_sumir(v) and (d > SUMIR or (d > LONGE and not Veiculos.a_vista(v.global_position))):
				_nos.erase(e.placa)
				Veiculos.remover(v)
			continue
		var pos := Vector3(e.x, 0.05, e.z)
		var dist := pos.distance_to(foco)
		if dist < CRIAR and (cena_nova or dist > NA_VISTA or not Veiculos.a_vista(pos)):
			_criar(e)


func _criar(e: Dictionary) -> void:
	if Veiculos.por_placa(e.placa) != null:
		return
	var f: Dictionary = Veiculos.registro[e.placa]
	var m: Dictionary = Veiculos.medidas(f.modelo)
	var t := Transform3D(Basis.looking_at(Veiculos.malha.RUMOS[int(e.rumo)]), Vector3(e.x, 0.05, e.z))
	if Veiculos.vagas().livre(t, m.comprimento, m.largura):
		_nos[e.placa] = Veiculos.criar(f.modelo, t, f)
		_falhas.erase(e.placa)
		return
	# Carro passando libera logo; se continua ocupada, tem outro parado ali: escolhe outra vaga.
	_falhas[e.placa] = int(_falhas.get(e.placa, 0)) + 1
	if _falhas[e.placa] >= 8:
		_falhas.erase(e.placa)
		_escolher_vaga(e)


## Enquanto houver ocorrência sobre a placa, quem tira o carro é a ocorrência.
func _pode_sumir(v: Node3D) -> bool:
	if Ocorrencias.ativa.get("dados", {}).get("placa", "") == v.ficha.placa:
		return false
	return v.ocupantes.is_empty() and not v.abordado() and not Ocorrencias.envolvido(v)


func exportar() -> Array:
	return lista.duplicate(true)


func importar(d: Array) -> void:
	limpar()
	for e: Dictionary in d:
		lista.append({"placa": String(e.placa), "lugar": String(e.lugar), "x": float(e.x), "z": float(e.z), "rumo": int(e.rumo)})
