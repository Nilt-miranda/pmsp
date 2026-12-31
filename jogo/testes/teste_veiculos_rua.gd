extends "res://testes/caso.gd"
## Rua viva, parte dos veículos: vaga na rua, roubados parados do dia e carro solto por perto.

const LUGARES := ["padaria", "academia", "bar", "mercado", "hospital", "praca"]


func _na_rua(pos: Vector3) -> void:
	await iniciar_partida()
	Veiculos.transito.ligado = false
	Mundo.sair_interior()
	Jogo.jogador.teleportar(Transform3D(Basis.IDENTITY, pos))
	for v in Veiculos.lista():
		if v.reciclavel:
			Veiculos.remover(v)
	await quadros(5)


func _conferir_vaga(t: Transform3D, comprimento: float, largura: float, nome: String) -> void:
	var c := t.origin
	var malha = Veiculos.malha
	var l: Dictionary = malha.localizar(c, -t.basis.z)
	conferir((-t.basis.z).dot(malha.RUMOS[l.rumo]) > 0.99, nome + ": alinhado à rua")
	var fora: float = (c - malha.centro(l.de)).dot(malha.direita(l.rumo))
	var meia: float = malha.largura(l.de, l.rumo) / 2.0
	conferir(fora > 0.0 and fora + largura / 2.0 < meia and fora + largura / 2.0 > meia - 0.5, "%s: junto à guia da sua mão (%.2f de %.1f)" % [nome, fora, meia])
	for no: Vector2i in [l.de, l.para]:
		var ate: float = absf((malha.centro(no) - c).dot(malha.RUMOS[l.rumo])) - malha.largura(no, l.rumo + 1) / 2.0 - comprimento / 2.0
		conferir(ate > 9.9, "%s: longe da esquina (%.1f m)" % [nome, ate])
	for p: Vector3 in Veiculos.vagas().proibidos:
		var guia: Vector3 = c + malha.direita(l.rumo) * (meia - fora)
		conferir(Vector2(p.x - guia.x, p.y - guia.z).length() > p.z + comprimento / 2.0, "%s: guia rebaixada ou ponto de ônibus livre" % nome)


func teste_vagas_da_rua() -> void:
	await _na_rua(Vector3(-20, 0.2, 60))
	var antes := Time.get_ticks_usec()
	var planta = Veiculos.Vagas.new()
	print("planta das vagas: %.0f ms, %d trechos proibidos" % [(Time.get_ticks_usec() - antes) / 1000.0, planta.proibidos.size()])
	conferir(planta.proibidos.filter(func(p): return p.z == planta.DO_ONIBUS).size() >= 4, "conhece os pontos de ônibus")
	for tipo: String in ["van", "moto"]:
		var m: Dictionary = Veiculos.medidas(tipo)
		for id: String in LUGARES:
			antes = Time.get_ticks_usec()
			var vagas: Array = Veiculos.vagas().perto(Dados.vetor(Dados.lugar(id).porta), m.comprimento, m.largura, 60.0)
			if tipo == "van":
				print("%s: %d vagas, a primeira a %.0f m (%.1f ms)" % [id, vagas.size(), vagas[0].d if vagas else -1.0, (Time.get_ticks_usec() - antes) / 1000.0])
			conferir(vagas.size() >= 3, "%s tem vaga para %s" % [id, tipo])
			for v in vagas:
				_conferir_vaga(v.t, m.comprimento, m.largura, "%s em %s" % [tipo, v.t.origin])


func teste_estacionar_perto() -> void:
	await _na_rua(Vector3(-20, 0.2, 60))
	var pos := Dados.vetor(Dados.lugar("padaria").porta)
	var carros := []
	for i in 5:
		var f: Dictionary = Veiculos.nova_ficha(["hatch", "sedan", "van", "moto", "pickup"][i])
		var v: Node3D = Veiculos.estacionar_perto(f, pos)
		conferir(v != null, "achou vaga %d" % i)
		if v == null:
			continue
		conferir(is_same(v.ficha, f), "usa a ficha recebida")
		conferir(v.global_position.distance_to(pos) < 45.5, "perto do ponto")
		conferir(v.trancado and not v.tem_condutor and not v.reciclavel, "trancado, vazio e só sai se mandarem")
		igual(Veiculos.estacionar_perto(f, pos), null, "a mesma placa não aparece duas vezes")
		carros.append(v)
	await quadros(60)
	for v in carros:
		conferir(v.parado() and v.dano < 1.0 and absf(v.global_position.y) < 0.1, "%s assentou sem encostar em ninguém" % v.tipo)
		_conferir_vaga(v.global_transform, v.comprimento, v.largura, v.tipo)
	igual(Veiculos.estacionar_perto(Veiculos.nova_ficha("hatch"), Vector3(-60, 0, -60)), null, "no meio do quarteirão não há vaga")
	for v in carros:
		Veiculos.remover(v)


func teste_roubado_parado_do_dia() -> void:
	await _na_rua(Vector3(-20, 0.2, 60))
	for i in 25:
		Veiculos.sortear_roubados()
		var ps: Array = Veiculos.roubado_parado_do_dia()
		conferir(ps.size() in [1, 2], "1 ou 2 parados, veio %d" % ps.size())
		for p in ps:
			conferir(Veiculos.consultar_placa(p.placa).situacao in ["roubado", "furtado"], "é roubado mesmo")
			conferir(p.lugar in LUGARES, "lugar conhecido")
		var circula: Dictionary = Veiculos.roubado_fora_de_cena()
		conferir(circula.is_empty() or not ps.any(func(p): return p.placa == circula.placa), "o parado não roda no trânsito")
	var e: Dictionary = Veiculos.parados.lista[0]
	var vaga := Vector3(e.x, 0.05, e.z)
	Jogo.jogador.teleportar(Transform3D(Basis.IDENTITY, Vector3(-230.0 * signf(vaga.x), 0.2, 230)))
	await quadros(60)
	igual(Veiculos.por_placa(e.placa), null, "longe, o carro não existe")
	# De costas a 30 m: aparece sem ninguém ver, na vaga sorteada.
	var eixo: Vector3 = Veiculos.malha.RUMOS[e.rumo]
	await _olhar(vaga - eixo * 30.0, -eixo)
	conferir(await ate(func(): return Veiculos.por_placa(e.placa) != null, 3.0), "perto, o carro está lá")
	var v: Node3D = Veiculos.por_placa(e.placa)
	if v == null:
		return
	vaga = Vector3(e.x, 0.05, e.z)
	conferir(v.global_position.distance_to(vaga) < 0.3, "na vaga sorteada")
	_conferir_vaga(v.global_transform, v.comprimento, v.largura, "roubado parado")
	# O dia vira com o jogador ao lado: o carro continua ali e continua roubado.
	Veiculos.sortear_roubados()
	conferir(is_instance_valid(v) and Veiculos.roubado_parado_do_dia().any(func(p): return p.placa == e.placa), "não some na virada do dia")
	# Salvar e carregar: mesmo sorteio, mesma vaga.
	var antes: Array = Veiculos.parados.exportar()
	conferir(await Jogo.restaurar(Salvamento.capturar()), "restaurou")
	Veiculos.transito.ligado = false
	igual(Veiculos.parados.exportar(), antes, "o sorteio volta igual")
	await quadros(60)
	v = Veiculos.por_placa(e.placa)
	conferir(v != null and v.global_position.distance_to(vaga) < 0.3, "o carro volta na mesma vaga")
	igual(Veiculos.lista().filter(func(x): return x.ficha.placa == e.placa).size(), 1, "sem duplicar")
	if v == null:
		return
	# Com ocorrência sobre a placa, o carro fica mesmo que o jogador vá longe.
	Ocorrencias.ativa = {"dados": {"placa": e.placa}}
	conferir(not Veiculos.parados._pode_sumir(v), "a ocorrência segura o carro")
	Ocorrencias.ativa = {}
	# Recuperado: sai da lista na hora e da rua só fora da vista.
	await _olhar(vaga - eixo * 30.0, eixo)
	Veiculos.marcar_recuperado(e.placa)
	conferir(not Veiculos.roubado_parado_do_dia().any(func(p): return p.placa == e.placa), "recuperado sai da lista")
	conferir(Veiculos.a_vista(vaga), "o teste olha para o carro")
	await quadros(90)
	conferir(is_instance_valid(v), "não some na frente do jogador")
	await _olhar(vaga - eixo * 30.0, -eixo)
	await quadros(90)
	conferir(not is_instance_valid(v), "some quando ninguém olha")
	igual(Veiculos.por_placa(e.placa), null, "e não volta")


## Põe o jogador na calçada mais perto de `pos` e a câmera olhando para `dir`.
func _olhar(pos: Vector3, dir: Vector3) -> void:
	Jogo.jogador.teleportar(Transform3D(Basis.looking_at(dir), Mundo.calcada_perto(pos) + Vector3.UP * 0.05))
	await quadros(20)


func teste_save_antigo_sem_parados() -> void:
	await _na_rua(Vector3(-20, 0.2, 60))
	var d: Dictionary = Salvamento.capturar()
	d.sistemas.Veiculos.erase("parados")
	conferir(await Jogo.restaurar(d), "restaurou")
	await quadros(3)
	conferir(Veiculos.roubado_parado_do_dia().size() in [1, 2], "save antigo ganha os parados")
	await Jogo.novo_jogo("TESTE")
	await quadros(3)
	conferir(Veiculos.roubado_parado_do_dia().size() in [1, 2], "partida nova sorteia de novo")


func teste_soltar_perto() -> void:
	await _na_rua(Vector3(-10, 0.2, 60))
	var foco: Vector3 = Jogo.jogador.global_position
	var soltos := []
	for i in 6:
		var f: Dictionary = Veiculos.nova_ficha(["hatch", "moto", "van"][i % 3])
		f.situacao = "roubado"
		var v: Node3D = Veiculos.soltar_perto(f, foco, 60.0, 110.0)
		conferir(v != null, "soltou %d" % i)
		if v == null:
			continue
		var d := v.global_position.distance_to(foco)
		conferir(d > 58.0 and d < 112.0, "na distância pedida (%.0f m)" % d)
		conferir(not Veiculos.a_vista(v.global_position) or d > 80.0, "ninguém viu nascer")
		conferir(not v.reciclavel, "o trânsito não recicla durante a busca")
		igual(Veiculos.soltar_perto(f, foco, 60.0, 110.0), null, "a mesma placa não roda duas vezes")
		soltos.append(v)
	await quadros(240)
	conferir(soltos.filter(func(v): return v.velocidade_kmh() > 5.0).size() >= 3, "estão rodando")
	igual(Veiculos.soltar_perto(Veiculos.nova_ficha("hatch"), foco, 3000.0, 3100.0), null, "sem rua nessa distância, null")
	for v in soltos:
		Veiculos.dispensar(v)
		conferir(v.reciclavel, "dispensado volta a ser do trânsito")
		Veiculos.remover(v)
