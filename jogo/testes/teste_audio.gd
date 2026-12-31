extends "res://testes/caso.gd"


func teste_catalogo() -> void:
	var d: Dictionary = Dados.ler("res://audio/dados/sons.json")
	conferir(d.sons.size() > 60, "catálogo cheio")
	for id: String in d.sons:
		var s: Dictionary = d.sons[id]
		for a: String in s.get("arquivos", s.get("camadas", [])):
			var w := load("res://audio/sons/" + a) as AudioStreamWAV
			conferir(w != null, "carrega " + a)
			if w == null:
				continue
			conferir(w.get_length() > 0.04, "duração de " + a)
			igual(w.loop_mode != AudioStreamWAV.LOOP_DISABLED, bool(s.get("laco", false)), "laço de " + a)
			if w.loop_mode != AudioStreamWAV.LOOP_DISABLED:
				conferir(absf(float(w.loop_end) / w.mix_rate - w.get_length()) < 0.01, "laço vai até o fim em " + a)
		conferir(AudioServer.get_bus_index(s.barramento) > 0, "barramento de " + id)
	for a: String in d.apelidos:
		conferir(d.sons.has(d.apelidos[a]), "apelido " + a)


func teste_vozes_e_lacos() -> void:
	var antes := Audio.get_child_count()
	for i in 80:
		Audio.tocar("passo_asfalto", Vector3(i, 0, 0))
		Audio.tocar("ui_ok")
	igual(Audio.get_child_count(), antes, "tocadores são reciclados")
	conferir(Audio.tocando("passo_asfalto"), "tocando passo")
	Audio.parar("passo_asfalto")
	conferir(not Audio.tocando("passo_asfalto"), "parou passo")
	Audio.tocar("chuveiro", Vector3.ZERO)
	Audio.tocar("chuveiro", Vector3.ONE)
	igual(Audio.get_child_count(), antes + 1, "laço não empilha")
	Audio.parar("chuveiro")
	await get_tree().create_timer(0.4).timeout
	igual(Audio.get_child_count(), antes, "laço liberado")


func teste_motor() -> void:
	var no := Node3D.new()
	add_child(no)
	var p := Audio.anexar("motor_diesel", no)
	conferir(p != null and p.playing, "motor ligado")
	Audio.rotacao(p, 800.0, 0.0)
	var baixo := p.volume_db
	conferir(is_equal_approx(p.pitch_scale, 0.4), "tom na lenta")
	Audio.rotacao(p, 5000.0, 1.0)
	conferir(is_equal_approx(p.pitch_scale, 2.5), "tom em alta")
	conferir(p.volume_db > baixo + 6.0, "mais alto em alta")
	var q := Audio.anexar("motor_diesel", no)
	conferir(q.stream != p.stream, "cada motor tem a própria mistura")
	no.free()
	Audio.parar("motor_diesel")


func teste_volume() -> void:
	var antes := Audio.volume("Efeitos")
	Audio.definir_volume("Efeitos", 0.5)
	conferir(absf(Audio.volume("Efeitos") - 0.5) < 0.01, "volta o mesmo valor")
	Audio.definir_volume("Efeitos", 0.0)
	igual(Audio.volume("Efeitos"), 0.0, "mudo")
	Audio.definir_volume("Efeitos", antes)


func teste_ambiente() -> void:
	await iniciar_partida()
	await get_tree().create_timer(0.7).timeout
	conferir(Audio.tocando("ambiente_interno"), "zumbido em casa")
	Mundo.sair_interior()
	Relogio.minutos = 14 * 60
	await get_tree().create_timer(0.7).timeout
	conferir(Audio.tocando("ambiente_dia"), "rua de dia")
	Relogio.minutos = 23 * 60
	await get_tree().create_timer(0.7).timeout
	conferir(Audio.tocando("ambiente_noite") and not Audio.tocando("ambiente_dia"), "rua de noite")
	Mundo.entrar_interior("bar")
	await get_tree().create_timer(0.7).timeout
	conferir(Audio.tocando("ambiente_bar"), "bar")


## Todo som chamado pelo código do jogo tem de existir no catálogo.
func teste_ids_usados_existem() -> void:
	var regex := RegEx.create_from_string("Audio\\.(?:tocar|anexar|tocando)\\(\"([^\"]+)\"")
	var vistos := {}
	var pastas: Array[String] = ["res://"]
	while not pastas.is_empty():
		var p: String = pastas.pop_back()
		for d in DirAccess.get_directories_at(p):
			if d not in ["testes", ".godot"]:
				pastas.append(p.path_join(d))
		for arq in DirAccess.get_files_at(p):
			if arq.ends_with(".gd"):
				for m in regex.search_all(FileAccess.get_file_as_string(p.path_join(arq))):
					vistos[m.get_string(1)] = arq
	conferir(vistos.size() > 25, "achou as chamadas (%d)" % vistos.size())
	for arma: Dictionary in load("res://combate/armas.gd").DADOS.values():
		for campo: String in ["som", "som_recarga"]:
			if arma.get(campo, "") != "":
				vistos[arma[campo]] = "armas.gd"
	for id: String in vistos:
		conferir(Audio.existe(id), "%s usado em %s" % [id, vistos[id]])


## Último de propósito: depois dele o jogo fecha, e não pode sobrar aviso de recurso em uso.
func teste_encerrar() -> void:
	await iniciar_partida()
	Audio.tocar("comer")
	Audio.tocar("chuveiro", Vector3.ZERO)
	Audio.anexar("motor_carro", Jogo.jogador)
	await get_tree().create_timer(0.8).timeout
	await Audio.encerrar()
	conferir(not Audio.tocando("chuveiro") and not Audio.tocando("ambiente_interno"), "silêncio")
