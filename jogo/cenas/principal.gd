extends Node3D
## Cena raiz. Monta e desmonta a partida; o menu é aberto pela Interface.

var exterior: Node3D
var interior: Node3D
var pessoas: Node3D
var veiculos: Node3D


func _ready() -> void:
	Jogo.principal = self
	if not OS.get_cmdline_user_args().has("--sem-menu"):
		Interface.abrir_menu_principal()


func montar_partida(novo: bool) -> void:
	await desmontar_partida()
	exterior = load("res://mundo/exterior.tscn").instantiate()
	add_child(exterior)
	for nome in ["interior", "pessoas", "veiculos"]:
		var n := Node3D.new()
		n.name = nome.capitalize()
		add_child(n)
		set(nome, n)
	interior.position.y = -500.0
	var j: Node3D = load("res://jogador/jogador.tscn").instantiate()
	add_child(j)
	Jogo.jogador = j
	if novo:
		Mundo.entrar_interior("casa")
	else:
		var id: String = Mundo.interior_atual
		if j.has_method("importar"):
			j.importar(Jogo.dados_jogador)
		if id != "":
			var t: Transform3D = j.global_transform
			Mundo.interior_atual = ""
			Mundo.entrar_interior(id)
			j.teleportar(t)
	Eventos.jogador_pronto.emit(j)
	await get_tree().physics_frame


func desmontar_partida() -> void:
	Jogo.jogador = null
	for f in get_children():
		f.queue_free()
	await get_tree().process_frame


## Oculta e congela rua, pessoas e veículos enquanto o jogador está num interior.
func ativar_exterior(sim: bool) -> void:
	for n in [exterior, pessoas, veiculos]:
		n.visible = sim
		n.process_mode = Node.PROCESS_MODE_INHERIT if sim else Node.PROCESS_MODE_DISABLED
