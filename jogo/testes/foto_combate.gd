extends Node
## Fotos do combate, várias numa rodada só:
##   jogo.py foto capturas/combate_ultima.png partida=1 hora=14 codigo=res://testes/foto_combate.gd modo=pistola,tiro,luta
## Modos: pistola, fuzil, baixa, tiro, tiro_perto, fuzil_perto, recarga, primeira, luta, luta_fala, atropelamento, refem, faca. Cada um grava capturas/combate_<modo>.png.

const PASTA := "D:/pmsp/capturas/"
const LUGAR := Vector3(0, 0, -60)

var _camera: Camera3D
var _gente: Array[Node3D] = []


func _pessoa(papel: String, onde: Vector3, extra := {}) -> Node3D:
	var f := {"papel": papel, "idade": 30, "temperamento": "calmo", "armado": "", "embriaguez": 0.0}
	f.merge(extra, true)
	var n := Populacao.criar(f, onde + Vector3.UP * 0.1, "foto")
	_gente.append(n)
	return n


func _quadros(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func preparar(_raiz: Node) -> void:
	var modos := "pistola"
	for s in OS.get_cmdline_user_args():
		if s.begins_with("modo="):
			modos = s.substr(5)
	Mundo.sair_interior()
	await _quadros(5)
	var antes := Time.get_ticks_usec()
	Combate.retorno.tirar()
	print("fotografia da partida: %.1f ms" % ((Time.get_ticks_usec() - antes) / 1000.0))
	for modo in modos.split(","):
		await _arrumar()
		await _montar(modo)
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(PASTA + "combate_%s.png" % modo)
		print("foto ", modo)
		await _desmontar()


func _arrumar() -> void:
	var j := Jogo.jogador
	j.teleportar(Transform3D(Basis.IDENTITY, LUGAR + Vector3.UP * 0.2))
	j.vestir(true)
	Vida.energia = 100.0
	Vida.saude = 100.0
	for a in ["pistola", "fuzil"]:
		Combate.receber_arma(a, 16 if a == "pistola" else 30, 60)
	await _quadros(20)


func _desmontar() -> void:
	Input.action_release("mirar")
	if _camera:
		_camera.queue_free()
		_camera = null
	Jogo.jogador.primeira_pessoa = false
	Combate.guardar()
	for n in _gente:
		if is_instance_valid(n):
			n.queue_free()
	_gente.clear()
	await _quadros(60)


## Câmera de fora, colada na arma, para ver as peças.
func _de_perto() -> void:
	var mao: Node3D = Jogo.jogador.ponto_mao()
	_camera = Camera3D.new()
	_camera.fov = 40.0
	_camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_camera)
	var b := mao.global_transform.basis.orthonormalized()
	_camera.global_position = mao.global_position + b.x * 0.9 - b.z * 0.25 + Vector3.UP * 0.25
	_camera.look_at(mao.global_position - b.z * 0.12)
	_camera.make_current()


func _montar(modo: String) -> void:
	var j := Jogo.jogador
	match modo:
		"pistola", "fuzil", "tiro", "baixa", "tiro_perto", "fuzil_perto", "recarga", "primeira":
			var n := _pessoa("suspeito", LUGAR + Vector3(0.4, 0, -9), {"armado": "revolver", "temperamento": "agressivo"})
			await _quadros(4)
			j.primeira_pessoa = modo == "primeira"
			Combate.sacar("fuzil" if modo.begins_with("fuzil") else "pistola")
			if modo != "baixa":
				Input.action_press("mirar")
			await _quadros(50)
			j.virar_para(n.global_position + Vector3.UP * 1.2)
			await _quadros(6)
			if modo.ends_with("_perto") or modo == "recarga":
				_de_perto()
				await _quadros(10)
			if modo.begins_with("tiro") or modo == "fuzil_perto":
				n.agredir(j)
				await _quadros(10)
				Combate.atirar()
				await _quadros(1)
			elif modo == "recarga":
				Combate.municao.pistola = [0, 32]
				Combate.recarregar()
				await _quadros(45)
		"atropelamento":
			var n := _pessoa("civil", LUGAR + Vector3(1.5, 0, -4))
			await _quadros(4)
			n.levar_dano(70.0, "atropelamento", j)
			await _quadros(60)
		"luta", "luta_fala", "faca":
			var n := _pessoa("suspeito", LUGAR + Vector3(0, 0, -1.4), {"temperamento": "agressivo", "armado": "faca" if modo == "faca" else ""})
			await _quadros(4)
			if modo == "faca":
				n.agredir(j)
			else:
				Combate.lutar(n)
			for fala: Array in [["Antônio", "Não chega perto! Fica aí!"], ["Marta", "Gente, separa isso!"], ["SD LIMA", "Tô chegando, segura ele!"]]:
				# o pior caso: três falas na tela, e em "luta_fala" cada uma com várias linhas
				Interface.legenda(fala[0], (fala[1] + " ").repeat(5 if modo == "luta_fala" else 1).strip_edges(), 6.0)
			await _quadros(60 if modo == "faca" else 40)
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
