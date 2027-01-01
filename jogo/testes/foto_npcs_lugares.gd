extends Node
## Gente dos lugares na rua de verdade. foto saida.png partida=1 hora=18 codigo=res://testes/foto_npcs_lugares.gd lugar=quadra jog=x,z
## pos=.. olhar=.. [espera=6] [viatura=x,z] [interior=1]


func preparar(_raiz: Node) -> void:
	var a := {}
	for s in OS.get_cmdline_user_args():
		if s.contains("="):
			a[s.get_slice("=", 0)] = s.substr(s.find("=") + 1)
	seed(int(a.get("semente", "3")))
	Mundo.sair_interior()
	if a.has("interior"): # entra pela porta e olha da câmera do jogador
		Mundo.entrar_interior(a.lugar)
		await get_tree().create_timer(2.0).timeout
		for n: Node3D in Populacao.no_lugar(a.lugar):
			print("GENTE %s %s em %s: %s" % [n.ficha.funcao, n.ficha.nome, n.global_position.snappedf(0.1), n.corpo.atual])
		return
	var p: PackedFloat64Array = a.jog.split_floats(",")
	Jogo.jogador.teleportar(Transform3D(Basis(), Vector3(p[0], 0.3, p[1])))
	Populacao._encher = true
	await get_tree().create_timer(1.0).timeout
	if a.has("viatura"):
		p = a.viatura.split_floats(",")
		Veiculos.criar("viatura_duster", Transform3D(Basis.looking_at(Vector3.RIGHT), Vector3(p[0], 0.1, p[1])))
	await get_tree().create_timer(float(a.get("espera", "6"))).timeout
	for n: Node3D in Populacao.no_lugar(a.lugar):
		print("GENTE %s %s em %s: %s" % [n.ficha.funcao, n.ficha.nome, n.global_position.snappedf(0.1), n.corpo.atual])
