extends CharacterBody3D
## CONTRATO do agente `jogador`. Implementação provisória. Frente do personagem = -Z.

## Alvo sob a mira de interação (nó do grupo "interativo") ou null.
var alvo_interacao: Node3D
## Veículo em que está (null a pé) e assento ("motorista", "passageiro"...).
var veiculo: Node3D
var assento := ""
var primeira_pessoa := false
var fardado := false


func _ready() -> void:
	add_to_group("jogador")
	collision_layer = 1 << 1
	collision_mask = 0b1101
	var c := CollisionShape3D.new()
	c.shape = CapsuleShape3D.new()
	c.position.y = 1.0
	add_child(c)
	var cam := Camera3D.new()
	cam.position = Vector3(0.4, 1.7, 2.6)
	add_child(cam)
	cam.make_current()


func _physics_process(delta: float) -> void:
	var e := Vector2.ZERO
	if Jogo.controle_livre():
		e = Input.get_vector("mover_esquerda", "mover_direita", "mover_frente", "mover_tras")
	var d := basis * Vector3(e.x, 0, e.y) * 3.0
	velocity = Vector3(d.x, velocity.y - 9.8 * delta, d.z)
	move_and_slide()


## Move sem interpolar (portas, camas, carregar save).
func teleportar(t: Transform3D) -> void:
	global_transform = t
	velocity = Vector3.ZERO
	reset_physics_interpolation()


## Troca a roupa do modelo. true = farda, false = roupa civil.
func vestir(farda: bool) -> void:
	fardado = farda
	Eventos.farda_mudou.emit(farda)


## Toca animação por nome lógico: "parado","andar","correr","mirar","soco","algemar","sentar","dirigir","dormir","caido".
func animar(_nome: String, _duracao: float = 0.0) -> void:
	pass


## Marcador na mão direita, onde o combate pendura a arma.
func ponto_mao() -> Node3D:
	return self


## Raio da câmera: {"origem": Vector3, "direcao": Vector3}. Usado para mirar e abordar.
func mira() -> Dictionary:
	var cam := get_viewport().get_camera_3d()
	return {"origem": cam.global_position, "direcao": -cam.global_basis.z}


## Dano vindo de npc/veículo/queda. Quem decide consequência é o Combate.
func levar_dano(qtd: float, tipo: String, autor: Node) -> void:
	Combate.ferir_jogador(qtd, tipo, autor)


func exportar() -> Dictionary:
	var o := global_transform
	return {"pos": [o.origin.x, o.origin.y, o.origin.z], "giro": rotation.y, "fardado": fardado, "primeira_pessoa": primeira_pessoa}


func importar(d: Dictionary) -> void:
	if d.is_empty():
		return
	teleportar(Transform3D(Basis(Vector3.UP, d.giro), Dados.vetor(d.pos)))
	primeira_pessoa = d.primeira_pessoa
	vestir(d.fardado)
