extends Node3D
## Fotos da área: jogo.py foto saida.png codigo=res://testes/foto_npcs.gd modo=grupo|rostos|roupas|mangas|poses pos=... olhar=...


func preparar(raiz: Node) -> void:
	var a := {}
	for s in OS.get_cmdline_user_args():
		if s.contains("="):
			a[s.get_slice("=", 0)] = s.substr(s.find("=") + 1)
	seed(int(a.get("semente", "7")))
	_estudio()
	Jogo.principal = self
	var modo: String = a.get("modo", "grupo")
	var i := 0
	var lista := []
	if modo == "roupas":
		for r in ["camiseta_calca", "camiseta_bermuda", "social", "uniforme", "avental", "jaleco"]:
			for g in ["m", "f"]:
				lista.append({"genero": g, "idade": 30, "id": i * 7 + 1, "aparencia": {"roupa": r, "mochila": false, "bone": false}})
				i += 1
		lista.append({"genero": "f", "idade": 30, "id": 5, "aparencia": {"roupa": "vestido"}})
		lista.append({"genero": "m", "idade": 70, "id": 6, "aparencia": {"roupa": "social"}})
	elif modo == "mangas": # de perto: pele clara em roupa escura e o contrário, parado, andando e correndo
		for r in a.get("roupas", "camiseta_calca,camiseta_bermuda,uniforme,avental").split(","):
			for p in ["parado", "andar", "correr"]:
				lista.append({"genero": a.get("genero", "m"), "idade": 30, "id": 3, "anim": p, "aparencia": {"roupa": r, "mochila": false, "bone": false,
					"cabelo": "curto" if a.get("genero", "m") == "m" else "coque", "barba": false, "cor_pele": 0, "cor_cima": 1, "altura": 1.0, "largura": 1.0}})
	elif modo == "rostos":
		for g in ["m", "f"]:
			for r in 4:
				lista.append({"genero": g, "idade": 30 if r < 3 else 70, "id": i * 13 + 2, "aparencia": {"rosto": r, "cor_pele": (i * 3) % 7, "bone": false, "mochila": false}})
				i += 1
	elif modo in ["pm", "pm_e_poses"]:
		for k in 5:
			lista.append({"papel": "policial", "id": k * 11 + 4, "genero": "mfmfm"[k], "nome": ["Rui Andrade", "Rita Prado", "Ivo Siqueira", "Lia Camargo", "Gil Toledo"][k],
				"anim": ["parado", "parado", "radio", "bracos_cruzados", "mirar"][k]})
		if modo == "pm_e_poses":
			for p in ["conversar", "olhar_em_volta", "maos_cabeca", "maos_ao_alto", "ajoelhado", "medo", "telefone", "filmar", "imobilizado"]:
				lista.append({"id": i * 5 + 3, "idade": 32, "anim": p, "aparencia": {"mochila": i % 3 == 0, "bone": i % 4 == 1, "roupa": ["uniforme", "vestido", "camiseta_calca", "social"][i % 4]}, "genero": "f" if i % 4 == 1 else "m"})
				i += 1
	elif modo == "poses":
		for p in a.get("lista", "maos_cabeca,maos_ao_alto,ajoelhado,algemado,conversar,discutir,bracos_cruzados,nervoso,medo,refem,telefone,filmar,sentar_chao,chorar").split(","):
			lista.append({"id": i * 5 + 3, "idade": 32, "anim": p, "aparencia": {"mochila": false}})
			i += 1
	else:
		for k in int(a.get("quantos", "14")):
			lista.append({"id": int(a.get("semente", "7")) * 100 + k})
	i = 0
	for f in lista:
		var n := Populacao.criar(f, Vector3((i % 7 - 3) * (0.42 if modo == "rostos" else 0.95), 0, -(i / 7) * 1.3 + (i % 2) * (0.0 if modo == "rostos" else 0.25)), "foto")
		n.rotation.y = PI + (float(a.get("giro", "0.3")) if a.get("giro", "") != "" else randf_range(-0.5, 0.5))
		if a.has("anim") or f.has("anim"):
			n.animar(a.get("anim", f.get("anim", "")))
		if modo == "mangas": # congela no meio da passada, com o braço esticado para a frente ou para trás
			n.set_physics_process(false)
			n.corpo.tocar(f.anim, 1.4)
			n.corpo.anim.advance(0.3)
			n.corpo.anim.seek(float(a.get("fase", "0.0")) * n.corpo.anim.current_animation_length, true)
			n.corpo.set_process(false)
		i += 1


var pessoas: Node3D:
	get: return self


func _estudio() -> void:
	var sol := DirectionalLight3D.new()
	sol.rotation_degrees = Vector3(-42, 28, 0)
	sol.light_energy = 0.95
	sol.shadow_enabled = true
	add_child(sol)
	var amb := WorldEnvironment.new()
	amb.environment = Environment.new()
	amb.environment.background_mode = Environment.BG_COLOR
	amb.environment.background_color = Color("9aa7b0")
	amb.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	amb.environment.ambient_light_color = Color("aeb9c4")
	amb.environment.ambient_light_energy = 0.55
	amb.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	add_child(amb)
	var chao := StaticBody3D.new()
	var f := CollisionShape3D.new()
	f.shape = BoxShape3D.new()
	f.shape.size = Vector3(60, 1, 60)
	f.position.y = -0.5
	chao.add_child(f)
	var m := MeshInstance3D.new()
	m.mesh = PlaneMesh.new()
	m.mesh.size = Vector2(60, 60)
	m.material_override = StandardMaterial3D.new()
	m.material_override.albedo_color = Color("8e8a82")
	chao.add_child(m)
	add_child(chao)
