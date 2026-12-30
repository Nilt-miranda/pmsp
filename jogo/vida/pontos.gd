extends Node
## Base de casa, academia e mercado: acha os pontos do interior, cria a área de interação e abre telas.
## Convenção do agente interiores: Pontos/<nome> no chão, -Z olha para o objeto; <nome>_uso é o lugar exato do corpo.

const Interativo := preload("res://comum/componentes/interativo.gd")


class Ponto extends Interativo:
	var texto_vivo: Callable ## () -> String
	var pode: Callable ## () -> bool

	func pode_interagir(_jogador: Node3D) -> bool:
		return ativo and (not pode.is_valid() or pode.call())

	func texto_interacao(_jogador: Node3D) -> String:
		return texto_vivo.call() if texto_vivo.is_valid() else texto


## Em testes: respostas automáticas das telas próprias (minijogo, despertador, compras...), em ordem.
static var respostas_teste: Array = []
## Uma ação por vez; zera a cada partida.
var _ocupado := false


func _ready() -> void:
	Eventos.interior_entrou.connect(ligar_pontos)
	Eventos.jogo_iniciado.connect(func(_novo: bool) -> void: _ocupado = false)


## Cada lugar decide o que ligar conforme o id do interior.
func ligar_pontos(_id: String) -> void:
	push_error("Vida: ligar_pontos não implementado em " + get_script().resource_path)


func marcador(nome: String) -> Node3D:
	if Jogo.principal == null or not is_instance_valid(Jogo.principal.interior):
		return null
	for cena: Node in Jogo.principal.interior.get_children():
		if not cena.is_queued_for_deletion() and cena.has_node("Pontos/" + nome):
			return cena.get_node("Pontos/" + nome)
	return null


## Cria a esfera interativa à frente do marcador. `texto` é String ou Callable; `acao` pode usar await.
func ligar(nome: String, texto: Variant, acao: Callable, pode: Callable = Callable()) -> void:
	var m := marcador(nome)
	if m == null:
		return
	var p := Ponto.new()
	p.raio = 0.6
	if texto is Callable:
		p.texto_vivo = texto
	else:
		p.texto = texto
	p.pode = pode
	p.position = Vector3(0, 1.0, -0.7)
	p.acionado.connect(func(_j: Node3D) -> void: fazer(acao))
	m.add_child(p)


func fazer(acao: Callable) -> void:
	if _ocupado or Jogo.estado != Jogo.Estado.JOGANDO:
		return
	_ocupado = true
	Jogo.travar("vida")
	await acao.call()
	Jogo.destravar("vida")
	_ocupado = false


## Abre uma tela própria (telas/tela.gd) e devolve o que ela decidir; null = fechou sem escolher.
func perguntar(tela: Control) -> Variant:
	if not respostas_teste.is_empty():
		tela.free()
		await get_tree().process_frame
		return respostas_teste.pop_front()
	Interface.abrir_painel(tela)
	var r: Variant = await tela.decidido
	if is_instance_valid(tela) and not tela.is_queued_for_deletion():
		Interface.fechar_painel()
	return r


## Põe o corpo no lugar do uso e anima. Deitado usa altura_apoio (contrato do agente jogador).
func posicionar(nome: String, animacao: String) -> void:
	var j := Jogo.jogador
	var chao := marcador(nome)
	if j == null or chao == null:
		return
	var uso := marcador(nome + "_uso")
	var t := (uso if uso else chao).global_transform.orthonormalized()
	if animacao in ["dormir", "supino"] and uso and "altura_apoio" in j:
		j.altura_apoio = t.origin.y - chao.global_position.y
		t.origin.y = chao.global_position.y
	j.teleportar(t)
	j.animar(animacao)


func levantar(nome: String) -> void:
	var j := Jogo.jogador
	if j == null:
		return
	if "altura_apoio" in j:
		j.altura_apoio = 0.0
	j.animar("parado")
	var chao := marcador(nome)
	if chao:
		j.teleportar(chao.global_transform.orthonormalized())
