extends "res://testes/caso.gd"
## Gente do posto, do estacionamento e da quadra: horário, limite, prioridade da ocorrência, empréstimo e limpeza.


func _perto_de(id: String, hora: int, dias := 0) -> Dictionary:
	await iniciar_partida()
	Relogio.reiniciar(hora, 0)
	Relogio.minutos += dias * 1440
	Mundo.sair_interior()
	Veiculos.transito.ligado = false
	var t: Dictionary = Dados.lugar(id).terreno
	var fora := Mundo.calcada_perto(Dados.vetor(Dados.lugar(id).porta) + Dados.vetor(Dados.lugar(id).frente) * 20.0)
	Jogo.jogador.teleportar(Transform3D(Basis(), fora + Vector3.UP * 0.1)) # do outro lado da rua, olhando para lá
	conferir(t.size() == 2, "lugar no mapa")
	Populacao._encher = true
	await quadros(40)
	return Mundo.pontos_do_lugar(id)


func _ir_para_longe() -> void:
	Jogo.jogador.teleportar(Transform3D(Basis(), Vector3(-60, 0.2, 200)))
	await quadros(40)


func _acabou() -> void:
	Populacao.pedestres_ligados = true
	Veiculos.transito.ligado = true
	for n in get_tree().get_nodes_in_group("npc"):
		n.queue_free()
	await quadros(2)


func teste_frentista_dia_e_noite() -> void:
	var p := await _perto_de("posto", 10)
	var g := Populacao.no_lugar("posto")
	igual(g.size(), 1, "um frentista de dia")
	igual(g[0].ficha.funcao, "frentista", "função")
	conferir(not g[0].ficha.procurado and g[0].ficha.armado == "", "gente de trabalho, sem pendência")
	conferir(not Populacao.quem_esta_perto(g[0].global_position, 5.0).has(g[0]), "não vira denunciante sorteado")
	var nome: String = g[0].ficha.nome
	# Carro na segunda bomba: vai até lá.
	var vaga: Transform3D = Mundo.vagas_do_lugar("posto")[3]
	var carro: Node3D = Veiculos.criar("hatch", vaga.translated(Vector3.UP * 0.1))
	conferir(await ate(func(): return g[0].global_position.distance_to(p.bomba_2) < 0.9 and g[0].estado == "parado", 20.0), "foi até a bomba do carro (está em %s)" % g[0].global_position)
	Veiculos.remover(carro)
	await _ir_para_longe()
	igual(Populacao.no_lugar("posto").size(), 0, "longe, some")
	p = await _perto_de("posto", 23)
	g = Populacao.no_lugar("posto")
	igual(g.size(), 1, "um frentista de madrugada")
	conferir(g[0].ficha.nome != nome, "outro turno, outra pessoa")
	await _acabou()


func teste_guarita_tem_horario() -> void:
	await _perto_de("estacionamento", 9)
	igual(Populacao.no_lugar("estacionamento").size(), 1, "atendente às 9h")
	Relogio.reiniciar(23, 0)
	await _ir_para_longe()
	await _perto_de("estacionamento", 23)
	igual(Populacao.no_lugar("estacionamento").size(), 0, "ninguém às 23h")
	await _acabou()


func teste_quadra_joga() -> void:
	limite_segundos = 170.0
	await _perto_de("quadra", 10)
	igual(Populacao.no_lugar("quadra").size(), 0, "terça de manhã, vazia")
	await _acabou()
	var p := await _perto_de("quadra", 18)
	var g := Populacao.no_lugar("quadra")
	var jogam := g.filter(func(n): return n.ficha.funcao == "jogador")
	var veem := g.filter(func(n): return n.ficha.funcao == "plateia")
	conferir(jogam.size() >= 4 and jogam.size() <= 6, "de 4 a 6 jogando: %d" % jogam.size())
	conferir(veem.size() in [1, 2], "1 ou 2 olhando: %d" % veem.size())
	await quadros(30)
	for n: Node3D in veem:
		igual(n.corpo.atual, "sentar", "plateia sentada")
		conferir(n.corpo.global_position.z < 91.9 and n.corpo.global_position.z > 91.1, "no primeiro degrau: %.2f" % n.corpo.global_position.z)
	await quadros(10)
	var soltos := get_tree().get_nodes_in_group("npc").filter(func(n): return n.dono == "")
	conferir(soltos.size() + g.size() <= Populacao.lotacao() + 2, "dentro do limite: %d + %d de %d" % [soltos.size(), g.size(), Populacao.lotacao()])
	var b: Node3D = Populacao.lugares.pelada()
	var andou := 0.0
	var antes: Vector3 = b.bola()
	var donos := {}
	var fora := 0
	var gasto := 0
	for i in 60 * 50:
		await quadros(1)
		andou += antes.distance_to(b.bola())
		antes = b.bola()
		if b._com:
			donos[b._com] = true
		for n in jogam:
			var l: Vector2 = b._local(n.global_position)
			if absf(l.x) > b._meio + 2.0 or absf(l.y) > 8.0:
				fora += 1
	for i in 240:
		var t0 := Time.get_ticks_usec()
		b._physics_process(1.0 / 60.0)
		for n in g:
			n._physics_process(1.0 / 60.0)
		gasto += Time.get_ticks_usec() - t0
	print("PELADA %d jogando: bola andou %.0f m em 50 s, %d tiveram a bola, placar %s, %.2f ms por quadro" % [jogam.size(), andou, donos.size(), b.gols, gasto / 240000.0])
	conferir(andou > 60.0, "a bola corre: %.0f m" % andou)
	conferir(donos.size() >= 3, "vários pegam na bola: %d" % donos.size())
	igual(fora, 0, "ninguém sai da quadra")
	conferir(gasto / 240000.0 < 1.2, "custo da quadra: %.2f ms" % (gasto / 240000.0))
	conferir(b.bola().distance_to(p.centro) < 20.0, "a bola não foge")
	await _acabou()


func teste_quadra_olha_a_viatura() -> void:
	await _perto_de("quadra", 19)
	var b: Node3D = Populacao.lugares.pelada()
	conferir(b != null and b.jogando(), "jogo rolando")
	var v: Node3D = Veiculos.criar("viatura_duster", Transform3D(Basis.looking_at(Vector3.RIGHT), Vector3(183, 0.1, 117.5)))
	conferir(await ate(func(): return b.parado_por_policia, 3.0), "parou quando a viatura encostou")
	await quadros(50)
	var jogam := Populacao.no_lugar("quadra").filter(func(n): return n.ficha.funcao == "jogador")
	for n in jogam:
		var d: Vector3 = (v.global_position - n.global_position).slide(Vector3.UP).normalized()
		conferir((-n.global_basis.z).dot(d) > 0.8 and n.velocity.length() < 0.3, "parado e olhando")
	conferir(await ate(func(): return b.jogando() and b._com != null, 20.0), "o jogo volta com a viatura ali")
	await quadros(120)
	conferir(not b.parado_por_policia, "não para de novo pela mesma viatura")
	Veiculos.remover(v)
	await _acabou()


## Ocorrência na quadra: à vista, saem pelo portão e viram pedestres; ninguém novo aparece enquanto ela durar.
func teste_ocorrencia_tem_prioridade() -> void:
	await _perto_de("quadra", 19)
	var g := Populacao.no_lugar("quadra")
	var pego: Node3D = g[0]
	pego.dono = "ocorrencia"
	conferir(not Populacao.no_lugar("quadra").has(pego), "emprestado sai da lista")
	Ocorrencias.set_process(false) # só o lugar marcado interessa aqui, não a cena
	Relogio.correndo = false
	Ocorrencias.ativa = {"tipo": "briga_bar", "pos": Dados.vetor(Dados.lugar("quadra").porta), "lugar": "quadra", "dados": {"lugar": "quadra", "fase": "caminho"}}
	conferir(Populacao.lugares.ocupado("quadra"), "sabe que o lugar está ocupado")
	conferir(await ate(func(): return Populacao.no_lugar("quadra").is_empty(), 35.0), "a quadra esvaziou")
	conferir(Populacao.lugares.pelada() == null, "sem bola")
	conferir(is_instance_valid(pego) and pego.dono == "ocorrencia", "o emprestado ficou com a cena")
	Ocorrencias.ativa = {}
	Ocorrencias.set_process(true)
	Populacao.liberar(pego)
	igual(pego.dono, "", "jogador devolvido vira pedestre")
	await _acabou()


func teste_frentista_emprestado_volta() -> void:
	await _perto_de("posto", 10)
	var n: Node3D = Populacao.no_lugar("posto")[0]
	n.dono = "ocorrencia"
	await quadros(60)
	igual(Populacao.no_lugar("posto").size(), 0, "não nasce um segundo frentista")
	Populacao.liberar(n)
	igual(Populacao.no_lugar("posto"), [n], "devolvido, volta ao trabalho")
	n.fugir_de(Jogo.jogador)
	await quadros(30)
	conferir(n.dono == "", "quem fugiu deixa de ser do posto")
	Populacao.lugares.limpar()
	igual(Populacao.lugares.na_rua(), 0, "limpeza")
	await _acabou()


## Farmácia por dentro: balconista atrás do balcão, de 0 a 2 clientes nas gôndolas, ninguém nos pontos do jogador, e some tudo ao sair.
func teste_farmacia_por_dentro() -> void:
	await iniciar_partida()
	Relogio.reiniciar(10, 0)
	var mais := 0
	for volta in 8:
		Mundo.entrar_interior("farmacia")
		await quadros(20)
		var g := Populacao.no_lugar("farmacia")
		var atras := g.filter(func(n): return n.ficha.funcao == "balconista")
		var clientes := g.filter(func(n): return n.ficha.funcao == "cliente")
		igual(atras.size(), 1, "um balconista")
		conferir(clientes.size() <= 2, "no máximo 2 clientes: %d" % clientes.size())
		mais = maxi(mais, clientes.size())
		var t: Transform3D = Populacao.lugares._marcador("atendente_balcao").global_transform
		conferir(atras[0].global_position.distance_to(t.origin) < 0.25, "no lugar dele (a %.2f m)" % atras[0].global_position.distance_to(t.origin))
		conferir((-atras[0].global_basis.z).dot(-t.basis.z.normalized()) > 0.95, "de frente para o salão")
		for ponto in ["balcao", "caixa", "gondolas", "gerente"]:
			var m: Vector3 = Populacao.lugares._marcador(ponto).global_position
			for n in g:
				conferir(n.global_position.distance_to(m) > 0.8, "%s livre para o jogador" % ponto)
		Mundo.sair_interior()
		await quadros(5)
		igual(Populacao.no_lugar("farmacia").size(), 0, "ao sair, some")
	conferir(mais > 0, "às vezes tem cliente")
	# Horário de funcionamento (Vida.farmacia): fechada, ninguém.
	for hora: Array in [[6, 0], [7, 1], [21, 1], [22, 0], [2, 0]]:
		Relogio.reiniciar(hora[0], 30)
		Mundo.entrar_interior("farmacia")
		await quadros(20)
		igual(Populacao.no_lugar("farmacia").filter(func(n): return n.ficha.funcao == "balconista").size(), hora[1], "balconista às %dh30" % hora[0])
		if hora[1] == 0:
			igual(Populacao.no_lugar("farmacia").size(), 0, "ninguém às %dh30" % hora[0])
		Mundo.sair_interior()
		await quadros(5)
	# Fecha e abre com o jogador lá dentro, olhando para a porta.
	Relogio.reiniciar(21, 50)
	Mundo.entrar_interior("farmacia")
	await quadros(20)
	conferir(not Populacao.no_lugar("farmacia").is_empty(), "aberta às 21h50")
	var porta: Transform3D = Jogo.jogador.global_transform
	Jogo.jogador.teleportar(Transform3D(porta.basis.rotated(Vector3.UP, PI), porta.origin))
	Relogio.reiniciar(22, 5)
	conferir(await ate(func(): return Populacao.no_lugar("farmacia").is_empty(), 8.0), "fechou: foram embora")
	Relogio.reiniciar(7, 5)
	conferir(await ate(func(): return not Populacao.no_lugar("farmacia").is_empty(), 8.0), "abriu: a equipe chegou")
	Mundo.sair_interior()
	await _acabou()


func teste_farmacia_pela_porta_da_rua() -> void:
	for hora: Array in [[10, 1], [23, 0]]:
		await _perto_de("farmacia", hora[0])
		var porta: Vector3 = Dados.vetor(Dados.lugar("farmacia").porta)
		Jogo.jogador.teleportar(Transform3D(Basis(), porta + Dados.vetor(Dados.lugar("farmacia").frente) * 0.8))
		await quadros(5)
		var alcas := get_tree().get_nodes_in_group("interativo").filter(func(n: Node) -> bool:
			return Jogo.principal.exterior.is_ancestor_of(n) and n.global_position.distance_to(porta) < 1.6 and n.pode_interagir(Jogo.jogador))
		igual(alcas.size(), 1, "uma porta na rua")
		if alcas.is_empty():
			return
		alcas[0].interagir(Jogo.jogador)
		await ate(func(): return Mundo.interior_atual == "farmacia", 5.0)
		await quadros(20)
		igual(Mundo.interior_atual, "farmacia", "entrou pela porta às %dh" % hora[0])
		igual(Populacao.no_lugar("farmacia").filter(func(n): return n.ficha.funcao == "balconista").size(), hora[1], "balconista às %dh" % hora[0])
		Mundo.sair_interior()
		await quadros(10)
		igual(Populacao.no_lugar("farmacia").size(), 0, "ninguém sobra depois de sair")
	await _acabou()
