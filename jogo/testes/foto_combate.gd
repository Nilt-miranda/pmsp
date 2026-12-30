extends Node
## Fotos do combate: jogo.py foto saida.png partida=1 hora=14 codigo=res://testes/foto_combate.gd modo=pistola|fuzil|baixa|luta|refem|tiro [pos= olhar=]

const LUGAR := Vector3(0, 0, -60)


func _pessoa(papel: String, onde: Vector3, extra := {}) -> Node3D:
	var f := {"papel": papel, "idade": 30, "temperamento": "calmo", "armado": "", "embriaguez": 0.0}
	f.merge(extra, true)
	return Populacao.criar(f, onde + Vector3.UP * 0.1, "foto")


func _quadros(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func preparar(_raiz: Node) -> void:
	var modo := "pistola"
	for s in OS.get_cmdline_user_args():
		if s.begins_with("modo="):
			modo = s.substr(5)
	Mundo.sair_interior()
	await _quadros(5)
	var j := Jogo.jogador
	j.teleportar(Transform3D(Basis.IDENTITY, LUGAR + Vector3.UP * 0.2))
	j.vestir(true)
	Vida.energia = 100.0
	for a in ["pistola", "fuzil"]:
		Combate.receber_arma(a, 16 if a == "pistola" else 30, 60)
	await _quadros(20)
	match modo:
		"pistola", "fuzil", "tiro", "baixa":
			var n := _pessoa("suspeito", LUGAR + Vector3(0.4, 0, -9), {"armado": "revolver", "temperamento": "agressivo"})
			await _quadros(4)
			Combate.sacar("fuzil" if modo == "fuzil" else "pistola")
			if modo != "baixa":
				Input.action_press("mirar")
			await _quadros(50)
			j.virar_para(n.global_position + Vector3.UP * 1.2)
			await _quadros(6)
			if modo == "tiro":
				n.agredir(j)
				await _quadros(10)
				Combate.atirar()
		"luta":
			var n := _pessoa("suspeito", LUGAR + Vector3(0, 0, -1.4), {"temperamento": "agressivo"})
			await _quadros(4)
			Combate.lutar(n)
			await _quadros(34)
		"refem":
			var s := _pessoa("suspeito", LUGAR + Vector3(0, 0, -7), {"armado": "revolver"})
			var v := _pessoa("vitima", LUGAR + Vector3(0, 0, -6.5), {"temperamento": "assustado"})
			await _quadros(4)
			Combate.cena_refem(s, v, {"calma": 50.0})
			await _quadros(60)
			Combate.sacar("pistola")
			Input.action_press("mirar")
			await _quadros(40)
			j.virar_para(v.global_position + Vector3.UP * 1.2)
			await _quadros(20)
