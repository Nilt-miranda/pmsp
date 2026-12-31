extends Node
## Rua de verdade com pedestres. Uso: foto saida.png partida=1 hora=11 codigo=res://testes/foto_npcs_rua.gd pos=... olhar=... jog=x,z


func preparar(_raiz: Node) -> void:
	var onde := Vector3(6.0, 0.3, -60.0)
	for s in OS.get_cmdline_user_args():
		if s.begins_with("jog="):
			var p := s.substr(4).split_floats(",")
			onde = Vector3(p[0], 0.3, p[1])
	Mundo.sair_interior()
	Jogo.jogador.teleportar(Transform3D(Basis(), onde))
	await get_tree().create_timer(4.0).timeout
