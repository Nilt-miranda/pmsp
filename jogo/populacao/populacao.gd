extends Node
## CONTRATO do agente `npcs`: pedestres, suspeitos, vítimas, colegas (corpo e comportamento).
##
## Nó de NPC: CharacterBody3D no grupo "npc", camada 3, com:
##   ficha: Dictionary (ver nova_ficha) ; estado: String ; saude: float ; algemado: bool
##   ir_para(pos: Vector3, correndo := false) ; seguir(alvo: Node3D) ; parar() ; olhar_para(pos)
##   mandar_parar(autor) -> String   # "obedeceu","ignorou","fugiu","reagiu"
##   render() ; fugir_de(pos ou nó) ; agredir(alvo) ; algemar() ; soltar() ; levantar()
##   levar_dano(qtd: float, tipo: String, autor: Node, parte := "tronco")
##   falar(texto: String, segundos := 3.0) ; animar(nome: String) ; ponto_mao() -> Node3D
##   sinais: chegou(), caiu(), rendeu(), escapou(), estado_mudou(novo)
## Papel na ficha: "civil","suspeito","vitima","testemunha","policial","comerciante".

const Fichas := preload("res://populacao/fichas.gd")
const Npc := preload("res://populacao/npc.gd")


func _ready() -> void:
	Eventos.interior_entrou.connect(_ao_trocar_ambiente.unbind(1))
	Eventos.interior_saiu.connect(_ao_trocar_ambiente.unbind(1))


## Quem está seguindo o jogador atravessa a porta com ele; quem ficou num interior abandonado some.
func _ao_trocar_ambiente() -> void:
	var j := Jogo.jogador
	var dentro := Mundo.em_interior()
	var lado := 0
	for n in get_tree().get_nodes_in_group("npc"):
		var vem: bool = n.estado == "seguindo" and n.alvo == j
		var era_dentro: bool = n.get_parent().name == "PessoasInterior"
		if vem:
			lado += 1
			var t: Vector3 = j.global_position + j.global_basis * Vector3(0.7 * (lado % 2 * 2 - 1), 0.05, 0.9 * ceilf(lado / 2.0))
			var novo := _recipiente(t)
			if n.get_parent() != novo:
				n.reparent(novo)
			n.global_position = t
			n.velocity = Vector3.ZERO
			n.reset_physics_interpolation()
		elif era_dentro and not dentro:
			n.queue_free()


## Pessoa sorteada. Troque o que quiser antes de criar(); a aparência é resolvida no criar() pela idade e gênero finais.
## Extras: "reacao_forcada" ("" ou resultado fixo de mandar_parar), "sinais" (lista), "aparencia" (só o que quiser fixar).
func nova_ficha(papel: String = "civil") -> Dictionary:
	var j := Jogo.jogador
	return Fichas.gerar(papel, Mundo.bairro_em(j.global_position) if j else "")


## Cria um NPC em pessoas/. Se dono != "", não é reciclado pelo gerador de pedestres até liberar(npc).
func criar(ficha: Dictionary, onde: Vector3, dono: String = "") -> Node3D:
	if Jogo.principal == null or Jogo.principal.pessoas == null:
		return null
	var f := nova_ficha(ficha.get("papel", "civil"))
	f.merge(ficha, true)
	var a: Dictionary = Fichas.aparencia(f.genero, int(f.idade), f.id)
	a.merge(f.aparencia, true)
	f.aparencia = a
	var n := Npc.new()
	n.dono = dono
	n.preparar(f)
	_recipiente(onde).add_child(n)
	n.global_position = onde
	n.rotation.y = randf() * TAU
	n.reset_physics_interpolation()
	return n


## Quem está num interior (y = -500) não pode ficar em pessoas/, que congela quando o jogador entra.
func _recipiente(onde: Vector3) -> Node3D:
	var p := Jogo.principal
	if onde.y > -250.0:
		return p.pessoas
	var n: Node3D = p.get_node_or_null("PessoasInterior")
	if n == null:
		n = Node3D.new()
		n.name = "PessoasInterior"
		p.add_child(n)
	return n


## Devolve o NPC à cidade: some quando ninguém estiver olhando.
func liberar(npc: Node3D) -> void:
	if not is_instance_valid(npc):
		return
	npc.dono = ""
	if npc.estado in ["abordado", "seguindo"] and not npc.algemado:
		npc.soltar()


func perto(pos: Vector3, raio: float, papel: String = "") -> Array:
	return get_tree().get_nodes_in_group("npc").filter(func(n):
		return n.global_position.distance_to(pos) <= raio and (papel == "" or n.ficha.papel == papel))


## Pontos do trajeto a pé (sem o ponto de partida).
func caminho(_de: Vector3, para: Vector3) -> PackedVector3Array:
	return PackedVector3Array([para])


## Trajeto para longe da ameaça.
func rota_fuga(de: Vector3, ameaca: Vector3) -> PackedVector3Array:
	var d := (de - ameaca).slide(Vector3.UP).normalized()
	return PackedVector3Array([de + (d if d != Vector3.ZERO else Vector3.FORWARD) * 25.0])


func exportar() -> Dictionary:
	return {}


func importar(_d: Dictionary) -> void:
	pass
