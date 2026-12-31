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


func _sirene_soa(v: Node3D) -> bool:
	return v.find_children("*", "AudioStreamPlayer3D", true, false).any(func(p: AudioStreamPlayer3D) -> bool:
		return p.get_meta("id", "").begins_with("sirene_") and p.playing and not p.stream_paused)


func _viatura_com_sirene() -> Node3D:
	Mundo.sair_interior()
	var v: Node3D = Veiculos.criar("viatura_sw4", Transform3D(Basis(), Jogo.jogador.global_position + Vector3(5, 1, 0)))
	await quadros(5)
	v.entrar(Jogo.jogador, "passageiro")
	v.ligar_sirene(true)
	await quadros(3)
	return v


func teste_sirene_so_com_o_jogador_dentro() -> void:
	await iniciar_partida()
	var v := await _viatura_com_sirene()
	conferir(_sirene_soa(v) and Audio.tocando("sirene_wail"), "sirene soa com o jogador dentro")
	var p: AudioStreamPlayer3D = v.find_children("*", "AudioStreamPlayer3D", true, false).filter(
		func(x: AudioStreamPlayer3D) -> bool: return x.get_meta("id", "") == "sirene_wail")[0]
	conferir(p.volume_db <= float(p.get_meta("db")) - 10.0, "mais baixa para quem está dentro")
	v.ligar_sirene(false)
	await quadros(3)
	conferir(not _sirene_soa(v), "desliga")
	v.ligar_sirene(true)
	await quadros(3)
	conferir(_sirene_soa(v), "religa")
	v.sair(Jogo.jogador)
	await quadros(3)
	conferir(not _sirene_soa(v) and not Audio.tocando("sirene_wail"), "calada ao descer")
	v.entrar(Jogo.jogador, "passageiro")
	v.ligar_sirene(true)
	await quadros(3)
	conferir(_sirene_soa(v), "volta a funcionar depois de embarcar de novo")
	# O estado ligado à força, sem o jogador dentro, também não pode soar.
	v.sair(Jogo.jogador)
	v.ligar_sirene(true)
	await quadros(3)
	conferir(not _sirene_soa(v), "sem o jogador dentro não soa nem com o estado ligado")


func teste_laco_nao_atravessa_cena() -> void:
	await iniciar_partida()
	Audio.tocar("chuveiro")
	Mundo.sair_interior()
	conferir(not Audio.tocando("chuveiro"), "sair do interior corta o laço")
	Audio.tocar("freada", Vector3.ZERO)
	Mundo.entrar_interior("bar")
	conferir(not Audio.tocando("freada"), "entrar no interior corta o laço")
	Audio.tocar("esteira")
	Eventos.servico_encerrado.emit({})
	conferir(not Audio.tocando("esteira"), "fim do turno corta o laço")


func teste_fim_de_jogo_em_silencio() -> void:
	await iniciar_partida()
	var v := await _viatura_com_sirene()
	Audio.tocar("freada", Vector3.ZERO)
	Jogo.terminar("Teste")
	await quadros(3)
	conferir(not _sirene_soa(v) and not Audio.tocando("freada"), "fim de jogo em silêncio")


func teste_menu_em_silencio() -> void:
	await iniciar_partida()
	await _viatura_com_sirene()
	Audio.tocar("freada", Vector3.ZERO)
	await Jogo.voltar_ao_menu()
	await quadros(3)
	for id: String in ["sirene_wail", "freada", "ambiente_dia", "ambiente_noite"]:
		conferir(not Audio.tocando(id), "menu sem " + id)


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
	# A partida segue por alguns quadros enquanto o programa fecha: nada novo pode começar.
	Audio.passo("asfalto", Vector3.ZERO)
	Audio.tocar("chuveiro")
	conferir(not Audio.tocando("passo_asfalto") and not Audio.tocando("chuveiro"), "nada toca depois de encerrar")
	conferir(Audio.anexar("motor_carro", Jogo.jogador) == null, "nem motor novo")
