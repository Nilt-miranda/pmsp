extends Node
## Base da padaria e do bar: liga os pontos do interior, põe as pessoas no lugar e serve mesa. Filho de Carreira.

const Interativo := preload("res://comum/componentes/interativo.gd")


class Ponto extends Interativo:
	var texto_vivo: Callable ## () -> String; vazio = nada a fazer agora

	func pode_interagir(_jogador: Node3D) -> bool:
		return ativo and texto_vivo.call() != ""

	func texto_interacao(_jogador: Node3D) -> String:
		return texto_vivo.call()


## Id do interior ("padaria", "bar").
var lugar := ""
var _ocupado := false
var _pessoas := {} ## id -> nó


func dentro() -> bool:
	return Mundo.interior_atual == lugar


func marcador(nome: String) -> Node3D:
	if Jogo.principal == null or not is_instance_valid(Jogo.principal.interior):
		return null
	for cena: Node in Jogo.principal.interior.get_children():
		if not cena.is_queued_for_deletion() and cena.has_node("Pontos/" + nome):
			return cena.get_node("Pontos/" + nome)
	return null


func ligar(nome: String, texto: Callable, acao: Callable) -> void:
	var m := marcador(nome)
	if m == null:
		return
	var p := Ponto.new()
	p.raio = 0.6
	p.texto_vivo = texto
	p.position = Vector3(0, 1.0, -0.7)
	p.acionado.connect(func(_j: Node3D) -> void: fazer(acao))
	m.add_child(p)


## Uma ação por vez, com o jogador parado.
func fazer(acao: Callable) -> void:
	if _ocupado or Jogo.estado != Jogo.Estado.JOGANDO:
		return
	_ocupado = true
	Jogo.travar("carreira_lugar")
	await acao.call()
	Jogo.destravar("carreira_lugar")
	_ocupado = false


## Tira qualquer resto de ação interrompida (partida nova ou carregada).
func soltar() -> void:
	_ocupado = false
	_pessoas = {}


## A mesma pessoa tem sempre a mesma cara (id fixo pelo nome).
func por_pessoa(d: Dictionary, ponto: String, afasta: Vector3 = Vector3.ZERO, vira: bool = false) -> Node3D:
	var m := marcador(ponto)
	if m == null:
		return null
	var f: Dictionary = Populacao.nova_ficha(d.get("papel", "comerciante"))
	f.merge({"id": absi(hash("conhecido_" + String(d.id))), "nome": d.completo, "idade": int(d.idade), "genero": d.genero, "temperamento": "calmo",
		"procurado": false, "motivo_procurado": "", "antecedentes": [], "armado": "", "itens": [], "embriaguez": 0.0,
		"cooperacao": 90.0, "conhece_jogador": true}, true)
	var t := m.global_transform.orthonormalized()
	var n := Populacao.criar(f, t * afasta, "carreira")
	if n == null:
		return null
	n.global_basis = t.basis.rotated(Vector3.UP, PI) if vira else t.basis
	n.reset_physics_interpolation()
	_pessoas[d.id] = n
	return n


func dizer(d: Dictionary, texto: String, segundos: float = 4.5) -> void:
	Interface.legenda(d.nome, texto, segundos)
	var n: Variant = _pessoas.get(d.id)
	if is_instance_valid(n):
		n.olhar_para(Jogo.jogador.global_position)
		n.animar("falar")


## Come ou bebe: passa o tempo e mexe nas necessidades.
func consumir(item: Dictionary, onde: String = "") -> void:
	var uso := marcador(onde + "_uso") if onde != "" else null
	if uso:
		Jogo.jogador.teleportar(uso.global_transform.orthonormalized())
		Jogo.jogador.animar("sentar")
	Audio.tocar("beber" if item.get("bebe", false) or item.has("alcool") else "comer", Jogo.jogador.global_position)
	await Interface.transicao(func() -> void: Relogio.avancar(int(item.minutos)), item.nome)
	if Jogo.jogador == null:
		return
	Vida.mudar_fome(float(item.fome))
	Vida.mudar_energia(float(item.energia))
	Vida.mudar_estresse(float(item.estresse) - (2.0 if onde != "" else 0.0))
	if uso:
		Jogo.jogador.animar("parado")
		var chao := marcador(onde)
		if chao:
			Jogo.jogador.teleportar(chao.global_transform.orthonormalized())


func item_de(cardapio: Array, id: String) -> Dictionary:
	for i: Dictionary in cardapio:
		if i.id == id:
			return i
	return {}
