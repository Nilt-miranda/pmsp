extends Node
## Base dos controladores (blitz, ROCAM, perseguição). Vive dentro do autoload Operacoes, não na cena:
## assim uma pergunta aberta na tela pode terminar depois de a partida ser desmontada.
## Regra: depois de todo await destas funções, `if morto: return`.

var morto := false
var _esperas := 0
var _cena: Node3D ## Tudo o que é objeto do cenário fica aqui e some junto.
var _soltos: Array = [] ## Veículos criados pela operação.
var _pessoas: Array = [] ## NPCs criados pela operação.


func abrir_cena() -> void:
	_cena = Node3D.new()
	_cena.name = "Operacao"
	Jogo.principal.exterior.add_child(_cena)


func perguntar(titulo: String, texto: String, opcoes: Array, segundos: float = 0.0, cancelavel: bool = false) -> int:
	_esperas += 1
	var r: int = await Interface.escolher(titulo, texto, opcoes, segundos, cancelavel)
	_fim_espera()
	return r


func pausa(segundos: float) -> void:
	_esperas += 1
	await get_tree().create_timer(segundos, false).timeout
	_fim_espera()


func abordar(alvo: Node3D, contexto: Dictionary) -> Dictionary:
	_esperas += 1
	var r: Dictionary = await Abordagem.abordar(alvo, contexto)
	_fim_espera()
	return r


func consultar_placa(placa: String) -> Dictionary:
	_esperas += 1
	var r: Dictionary = await Copom.consultar_placa(placa)
	_fim_espera()
	return r


func _fim_espera() -> void:
	_esperas -= 1
	if morto and _esperas <= 0:
		queue_free()


func criar_veiculo(tipo: String, onde: Transform3D, ficha: Dictionary = {}) -> Node3D:
	var v: Node3D = Veiculos.criar(tipo, onde, ficha)
	if v:
		_soltos.append(v)
	return v


func criar_pessoa(ficha: Dictionary, onde: Vector3) -> Node3D:
	var n: Node3D = Populacao.criar(ficha, onde, "operacoes")
	if n:
		_pessoas.append(n)
	return n


## A lista sem o nó dado e sem os que já foram liberados.
static func _sem(lista: Array, fora: Variant) -> Array:
	var r := []
	for x: Variant in lista:
		if is_instance_valid(x) and not (is_instance_valid(fora) and x == fora):
			r.append(x)
	return r


func soltar_veiculo(v: Variant) -> void:
	_soltos = _sem(_soltos, v)
	if is_instance_valid(v):
		if Jogo.jogador and Jogo.jogador.get("veiculo") == v:
			v.sair(Jogo.jogador)
		v.queue_free()


func soltar_pessoa(n: Variant) -> void:
	_pessoas = _sem(_pessoas, n)
	if not is_instance_valid(n):
		return
	# Quem está dentro de um carro some com ele; quem está a pé volta para a cidade.
	if n.get("veiculo") != null or n.get("algemado"):
		n.queue_free()
	else:
		Populacao.liberar(n)


## Desmonta tudo já; o nó em si espera as perguntas abertas terminarem.
func desmontar() -> void:
	if morto:
		return
	morto = true
	set_process(false)
	set_physics_process(false)
	for p in _pessoas.duplicate():
		soltar_pessoa(p)
	for v in _soltos.duplicate():
		soltar_veiculo(v)
	if is_instance_valid(_cena):
		_cena.queue_free()
	if _esperas <= 0:
		queue_free()


static func dist_plana(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
