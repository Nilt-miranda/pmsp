extends "res://testes/caso.gd"


func _rua() -> void:
	await iniciar_partida()
	Mundo.sair_interior()
	var chao := StaticBody3D.new() # o teste de gente não depende da rua estar pronta
	var f := CollisionShape3D.new()
	f.shape = BoxShape3D.new()
	f.shape.size = Vector3(500, 2, 500)
	f.position.y = -1.0
	chao.add_child(f)
	add_child(chao)
	Jogo.jogador.teleportar(Transform3D(Basis(), Vector3(-60, 0.2, 9.5)))
	await quadros(5)


func _pessoa(d: Dictionary = {}, desloca := Vector3(0, 0, -4)) -> Node3D:
	return Populacao.criar(d, Jogo.jogador.global_position + desloca, "teste")


func teste_ficha_e_criacao() -> void:
	await _rua()
	for papel in ["civil", "suspeito", "vitima", "testemunha", "policial", "comerciante"]:
		var f: Dictionary = Populacao.nova_ficha(papel)
		igual(f.papel, papel, "papel")
		conferir(f.nome.contains(" ") and f.idade >= 18, "nome e idade de " + papel)
		var n := _pessoa(f)
		conferir(n != null and n.is_in_group("npc") and n.collision_layer == 4, "nó de " + papel)
	var n := _pessoa({"genero": "f", "idade": 70})
	igual(n.ficha.genero, "f", "criar respeita genero")
	igual(Populacao.perto(Jogo.jogador.global_position, 20, "policial").size(), 1, "perto por papel")


func teste_andar_seguir_e_parar() -> void:
	await _rua()
	var n := _pessoa()
	var chegou := [false]
	n.chegou.connect(func(): chegou[0] = true)
	n.ir_para(n.global_position + Vector3(4, 0, 0))
	igual(n.estado, "andando", "estado ao andar")
	await quadros(260)
	conferir(chegou[0] and n.estado == "parado", "chegou e parou (%s)" % n.estado)
	Jogo.jogador.teleportar(Transform3D(Basis(), n.global_position + Vector3(9, 0, 0)))
	n.seguir(Jogo.jogador)
	await quadros(300)
	conferir(n.global_position.distance_to(Jogo.jogador.global_position) < 3.0, "seguiu o jogador")


func teste_reacoes_de_parada() -> void:
	await _rua()
	var esperado := {"obedeceu": "abordado", "fugiu": "fugindo", "reagiu": "agredindo"}
	for r in esperado:
		var n := _pessoa({"reacao_forcada": r, "armado": ""}, Vector3(0, 0, -12))
		igual(n.mandar_parar(Jogo.jogador), r, "resposta")
		igual(n.estado, esperado[r], "estado depois de " + r)
		n.queue_free()
	var conta := {}
	for i in 200:
		var n := _pessoa({"papel": "civil", "temperamento": "calmo", "cooperacao": 80.0, "procurado": false, "embriaguez": 0.0, "itens": []})
		var r: String = n.mandar_parar(Jogo.jogador)
		conta[r] = conta.get(r, 0) + 1
		n.free()
	conferir(conta.get("obedeceu", 0) > 110, "calmo costuma obedecer: %s" % conta)


func teste_render_algemar_conduzir_soltar() -> void:
	await _rua()
	var n := _pessoa()
	var rendeu := [0]
	n.rendeu.connect(func(): rendeu[0] += 1)
	n.render()
	n.render()
	igual(rendeu[0], 1, "sinal rendeu uma vez")
	n.algemar()
	conferir(n.algemado and n.estado == "algemado", "algemado")
	n.fugir_de(Jogo.jogador)
	igual(n.estado, "algemado", "algemado não foge")
	n.seguir(Jogo.jogador)
	igual(n.estado, "seguindo", "conduzido")
	n.soltar()
	conferir(not n.algemado and n.estado == "parado", "solto")


func teste_fuga_cansa() -> void:
	await _rua()
	var n := _pessoa({"temperamento": "calmo", "idade": 25, "armado": ""})
	n.fugir_de(Jogo.jogador)
	await quadros(90)
	conferir(n.global_position.distance_to(Jogo.jogador.global_position) > 6.0, "afastou-se")
	n._folego = 0.0
	Jogo.jogador.teleportar(n.global_transform.translated(Vector3(0, 0.1, 1.5)))
	for i in 12:
		await quadros(12)
		if n.estado == "fugindo":
			Jogo.jogador.teleportar(n.global_transform.translated(Vector3(0, 0.1, 1.5)))
	igual(n.estado, "rendido", "cansado e alcançado, entrega-se")


func teste_dano() -> void:
	await _rua()
	var mortos := [0]
	var conta := func(_n, _a, _c): mortos[0] += 1
	Eventos.npc_morto.connect(conta)
	var a := _pessoa()
	a.levar_dano(200, "soco", Jogo.jogador)
	igual(a.estado, "caido", "soco derruba sem matar")
	a.levantar()
	igual(a.estado, "parado", "levanta")
	a.levar_dano(200, "tiro", Jogo.jogador)
	a.levar_dano(200, "tiro", Jogo.jogador)
	igual(a.estado, "morto", "tiro mata")
	igual(mortos[0], 1, "npc_morto uma vez")
	Eventos.npc_morto.disconnect(conta)
	conferir(a.ponto_mao().is_inside_tree(), "ponto da mão")


func teste_interior_e_mesma_cara() -> void:
	await _rua()
	var colega := _pessoa({"papel": "policial", "id": 77, "nome": "Rita Prado", "genero": "f", "idade": 31})
	var rosto: Dictionary = colega.ficha.aparencia
	colega.seguir(Jogo.jogador)
	Mundo.entrar_interior("batalhao")
	await quadros(3)
	conferir(colega.global_position.distance_to(Jogo.jogador.global_position) < 4.0, "colega entrou junto")
	var balconista := _pessoa({"papel": "comerciante"}, Vector3(1, 0, 1))
	conferir(balconista.can_process(), "NPC de interior não congela")
	Mundo.sair_interior()
	await quadros(3)
	conferir(not is_instance_valid(balconista), "quem ficou no interior some")
	conferir(is_instance_valid(colega) and colega.global_position.y > -10.0, "colega saiu junto")
	igual(_pessoa({"papel": "policial", "id": 77, "genero": "f", "idade": 31}).ficha.aparencia, rosto, "mesmo id, mesmo rosto")


func teste_pedestres_andam_e_reagem() -> void:
	await iniciar_partida()
	Relogio.reiniciar(10, 0)
	Mundo.sair_interior()
	Jogo.jogador.teleportar(Transform3D(Basis(), Vector3(-60, 0.2, 9.5)))
	Populacao._encher = true
	await quadros(30)
	var gente := Populacao.perto(Jogo.jogador.global_position, 100.0)
	conferir(gente.size() >= 14, "rua povoada: %d de %d" % [gente.size(), Populacao.lotacao()])
	var antes := {}
	for n in gente:
		antes[n] = n.global_position
	await quadros(240)
	var andaram := 0
	for n in gente:
		if is_instance_valid(n) and n.global_position.distance_to(antes[n]) > 2.0:
			andaram += 1
			conferir(n.global_position.y > -0.3 and n.global_position.y < 12.0, "altura no piso: %.2f" % n.global_position.y)
	conferir(andaram > gente.size() * 0.6, "a maioria andou: %d de %d" % [andaram, gente.size()])
	Eventos.tiro_disparado.emit(Jogo.jogador, Jogo.jogador.global_position)
	await quadros(5)
	var assustados := Populacao.perto(Jogo.jogador.global_position, 60.0).filter(func(n): return n.estado == "fugindo" or n._pose == "medo")
	conferir(assustados.size() > 4, "tiro assusta: %d" % assustados.size())
	Relogio.reiniciar(3, 0)
	conferir(Populacao.lotacao() < 8, "madrugada vazia")


func teste_pedestre_abordado_volta_a_andar() -> void:
	await iniciar_partida()
	Relogio.reiniciar(10, 0)
	Populacao.maximo = 0
	Mundo.sair_interior()
	await quadros(3)
	var c: RefCounted = Populacao.calcadas()
	var a: int = c.mais_perto(Jogo.jogador.global_position)
	var n: Node3D = Populacao.criar({"reacao_forcada": "obedeceu"}, c.pontos[a])
	n.passear(a, c.proximo(a, -1))
	await quadros(30)
	conferir(n.passeando(), "passeia")
	n.mandar_parar(Jogo.jogador)
	await quadros(60)
	igual(n.estado, "abordado", "fica quieto")
	n.soltar()
	conferir(await ate(func(): return n.passeando(), 12.0), "volta a passear")
	Populacao.maximo = 34


## Dois minutos de passeio: ninguém entra em parede nem pisa no asfalto fora da faixa.
## Mastro em frente à delegacia, bem na faixa de quem anda à direita: desvia em qualquer recuo.
func teste_passeio_desvia_de_haste() -> void:
	await _rua()
	var c: RefCounted = Populacao.calcadas()
	var a: int = c.mais_perto(Vector3(162.9, 0.15, 9.6))
	var b: int = c.mais_perto(Vector3(180.0, 0.15, 9.6))
	for faixa in [0.2, 0.25, 0.3, 0.4, 0.55]:
		for par in [[a, b], [b, a]]:
			var n := _pessoa({}, c.pontos[par[0]])
			n._faixa_lado = faixa
			n.passear(par[0], par[1])
			var lado: Vector3 = (c.pontos[par[1]] - c.pontos[par[0]]).normalized().cross(Vector3.UP)
			var f: float = (n._rota[0] - c.pontos[par[1]]).dot(lado)
			conferir(Populacao.passagem_livre(c.pontos[par[0]] + lado * f, n._rota[0]), "linha livre com recuo %.2f (ficou %.2f)" % [faixa, f])
			n.free()


func teste_passeio_respeita_parede_e_asfalto() -> void:
	limite_segundos = 170.0
	await iniciar_partida()
	Relogio.reiniciar(11, 0)
	Mundo.sair_interior()
	var espaco := get_viewport().find_world_3d().direct_space_state
	var c: RefCounted = Populacao.calcadas()
	var ruas: Dictionary = Dados.mapa().ruas
	var paredes := 0
	var asfalto := 0
	var amostras := 0
	var exemplo := ""
	for lugar: Vector3 in [Vector3(-60, 0.2, 9.5), Vector3(130, 0.2, -60), Vector3(180, 0.2, 180)]: # Palmeiras, Centro, Vila Operária
		Jogo.jogador.teleportar(Transform3D(Basis(), lugar))
		Populacao._encher = true
		await quadros(20)
		var antes := {}
		for volta in 160:
			await quadros(15)
			for n in Populacao.perto(lugar, 100.0):
				if not n.passeando():
					continue
				amostras += 1
				var p: Vector3 = n.global_position + Vector3.UP * 1.0
				if antes.has(n) and antes[n].distance_to(p) < 3.0 and antes[n].distance_to(p) > 0.05:
					var r := espaco.intersect_ray(PhysicsRayQueryParameters3D.create(antes[n], p, 1))
					if not r.is_empty():
						paredes += 1
						exemplo = "parede %s (%s)" % [p.snappedf(0.1), r.collider.name]
				antes[n] = p
				if n._no_antes >= 0 and c.e_travessia(n._no_antes, n._no):
					continue
				for rua in ruas.norte_sul:
					if absf(p.x - rua.x) < rua.largura / 2.0 - 0.3 and absf(p.z) < 250.0:
						asfalto += 1
						exemplo = "asfalto %s" % p.snappedf(0.1)
				for rua in ruas.leste_oeste:
					if absf(p.z - rua.z) < rua.largura / 2.0 - 0.3 and absf(p.x) < 250.0:
						asfalto += 1
						exemplo = "asfalto %s" % p.snappedf(0.1)
	print("PASSEIO %d amostras, %d em parede, %d no asfalto %s" % [amostras, paredes, asfalto, exemplo])
	conferir(amostras > 3000, "amostras: %d" % amostras)
	conferir(paredes == 0, "%d passagens por parede; %s" % [paredes, exemplo])
	conferir(asfalto == 0, "%d no asfalto; %s" % [asfalto, exemplo])


func teste_sentado_no_veiculo() -> void:
	await _rua()
	var n := _pessoa({"papel": "suspeito"})
	n.algemar()
	var banco := Node3D.new()
	add_child(banco)
	n.veiculo = banco
	n.animar("sentar")
	await quadros(3)
	igual(n.corpo.atual, "sentar", "pose no banco")
	conferir(n.corpo.position.y < -0.35, "assento na origem do nó")
	n.veiculo = null
	n.animar("parado")
	n.seguir(Jogo.jogador)
	await quadros(3)
	igual(n.corpo.position.y, 0.0, "pés no chão ao sair")
	conferir(n.algemado, "continua algemado")


func teste_legenda_nao_entrega_o_nome() -> void:
	await _rua()
	var n := _pessoa({"papel": "suspeito", "nome": "Caio Lima", "genero": "m"})
	igual(n._como_aparece(), "Caio", "com dono e sem rótulo, usa o nome")
	n.ficha.rotulo = "Homem"
	igual(n._como_aparece(), "Homem", "rótulo da abordagem vale mais")
	n.ficha.erase("rotulo")
	n._passeio = true
	igual(n._como_aparece(), "Homem", "quem só passa não tem nome")


## Viatura num chão liso, sem trânsito. Devolve a viatura, de frente para -Z.
func _viatura(desloca := Vector3(14, 0.1, 0)) -> Node3D:
	Jogo.jogador.teleportar(Transform3D(Basis(), Vector3(11, 0.2, 60)))
	Veiculos.transito.ligado = false
	Populacao.pedestres_ligados = false
	for v in Veiculos.lista():
		if v.reciclavel:
			Veiculos.remover(v)
	for n in get_tree().get_nodes_in_group("npc"):
		if n.dono == "":
			n.queue_free()
	var onde := Vector3(4, 0.05, 60) + desloca - Vector3(14, 0.1, 0)
	var v: Node3D = Veiculos.criar("viatura_duster", Transform3D(Basis(), onde))
	await quadros(10)
	return v


func _fora(n: Node3D, v: Node3D) -> bool:
	return absf(v.to_local(n.global_position).x) > v.largura / 2.0 + 0.3


func _limpar_viatura(v: Node3D, gente: Array) -> void:
	for n in gente:
		if is_instance_valid(n):
			n.queue_free()
	Veiculos.remover(v)
	Populacao.pedestres_ligados = true
	Veiculos.transito.ligado = true
	await quadros(2)


## Jogador ao volante com o carro ainda parado: quem está colado na frente e atrás abre caminho.
func teste_sai_do_caminho_da_viatura() -> void:
	await iniciar_partida()
	Mundo.sair_interior()
	var v := await _viatura()
	var gente := []
	for caso: Array in [["civil", Vector3(0, 0, 3.0)], ["policial", Vector3(0.4, 0, 3.6)], ["civil", Vector3(-0.2, 0, -3.2)], ["policial", Vector3(0.5, 0, -4.5)], ["vitima", Vector3(0, 0, 5.0)]]:
		var n: Node3D = Populacao.criar({"papel": caso[0]}, v.to_global(caso[1]), "teste")
		gente.append(n)
	await quadros(60)
	conferir(not gente.any(func(n): return _fora(n, v)), "carro sem motorista não incomoda ninguém")
	v.entrar(Jogo.jogador, "motorista")
	conferir(await ate(func(): return gente.all(func(n): return _fora(n, v)), 3.0), "abriram caminho: %s" % [gente.map(func(n): return v.to_local(n.global_position).snappedf(0.1))])
	await quadros(240)
	conferir(gente.all(func(n): return _fora(n, v)), "e não voltam para o caminho")
	igual(gente[0].estado, "parado", "o estado não muda, quem deu a ordem não se perde")
	# Rendido e algemado são da abordagem: não saem por conta própria.
	var preso: Node3D = Populacao.criar({}, v.to_global(Vector3(0, 0, 4)), "teste")
	preso.render()
	await quadros(90)
	conferir(not _fora(preso, v), "rendido fica onde mandaram")
	gente.append(preso)
	v.sair(Jogo.jogador)
	await _limpar_viatura(v, gente)


## Com o colega dirigindo e alguém parado na frente, a pessoa sai e a viatura segue sem encostar nela.
func teste_sai_da_frente_de_quem_quer_andar() -> void:
	await iniciar_partida()
	Mundo.sair_interior()
	var v := await _viatura()
	var n: Node3D = Populacao.criar({"papel": "policial"}, v.to_global(Vector3(0, 0, -4.4)), "teste")
	v.circular(30.0)
	var z: float = v.global_position.z
	conferir(await ate(func(): return absf(v.global_position.z - z) > 12.0, 12.0), "a viatura andou (%.1f m)" % absf(v.global_position.z - z))
	igual(n.saude, 100.0, "ninguém atropelado")
	await _limpar_viatura(v, [n])


## Encostado na lataria e com o destino do outro lado: dá a volta em vez de ficar empurrando o carro.
func teste_nao_gruda_no_carro() -> void:
	await iniciar_partida()
	Mundo.sair_interior()
	var v := await _viatura()
	var gente := []
	for caso: Array in [[Vector3(-1.25, 0, 0), Vector3(3, 0, 0)], [Vector3(0.2, 0, 2.7), Vector3(0, 0, -5)], [Vector3(1.25, 0, 1), Vector3(-3, 0, -1)]]:
		var n: Node3D = Populacao.criar({"papel": "policial", "idade": 30, "embriaguez": 0.0}, v.to_global(caso[0]), "teste")
		n.ir_para(v.to_global(caso[1]))
		var destino := v.to_global(caso[1])
		conferir(await ate(func(): return n.global_position.slide(Vector3.UP).distance_to(destino.slide(Vector3.UP)) < 0.6, 11.0),
			"de %s chegou a %s (parou em %s)" % [caso[0], caso[1], v.to_local(n.global_position).snappedf(0.1)])
		n.queue_free()
	# Colega que segue o jogador já embarcado espera ao lado, fora da frente e da traseira.
	var c: Node3D = Populacao.criar({"papel": "policial"}, v.to_global(Vector3(0.3, 0, 9)), "teste")
	c.seguir(Jogo.jogador)
	v.entrar(Jogo.jogador, "motorista")
	await quadros(420)
	conferir(_fora(c, v) and c.global_position.distance_to(v.global_position) < 6.0, "colega espera ao lado: %s" % v.to_local(c.global_position).snappedf(0.1))
	gente.append(c)
	v.sair(Jogo.jogador)
	await _limpar_viatura(v, gente)


## Pedestre parado por ordem é dispensado quando o jogador vai para o carro e não volta.
func teste_abordado_esquecido_vai_embora() -> void:
	await iniciar_partida()
	Mundo.sair_interior()
	var v := await _viatura()
	var n: Node3D = Populacao.criar({"reacao_forcada": "obedeceu"}, v.to_global(Vector3(0, 0, 4)))
	igual(n.mandar_parar(Jogo.jogador), "obedeceu", "parou")
	v.entrar(Jogo.jogador, "motorista")
	conferir(await ate(func(): return not is_instance_valid(n) or n.estado != "abordado", 8.0), "foi dispensado")
	conferir(await ate(func(): return not is_instance_valid(n) or _fora(n, v), 5.0), "saiu de trás da viatura")
	v.sair(Jogo.jogador)
	await _limpar_viatura(v, [n])


## Viatura largada em cima da calçada: o pedestre dá a volta nela e segue o passeio.
func teste_pedestre_contorna_viatura_na_calcada() -> void:
	await iniciar_partida()
	Mundo.sair_interior()
	var v := await _viatura()
	var c: RefCounted = Populacao.calcadas()
	var a := -1
	var b := -1
	for i: int in c.pontos.size():
		if c.pontos[i].distance_to(v.global_position) > 60.0:
			continue
		for k: int in c.ligacoes[i]:
			if not c.e_travessia(i, k) and c.pontos[i].distance_to(c.pontos[k]) > 14.0:
				a = i
				b = k
	conferir(a >= 0, "achou uma calçada comprida")
	if a < 0:
		return
	var sentido: Vector3 = (c.pontos[b] - c.pontos[a]).normalized()
	v.teleportar(Transform3D(Basis.looking_at(sentido), c.pontos[a].lerp(c.pontos[b], 0.5) + Vector3.UP * 0.1))
	Jogo.jogador.teleportar(Transform3D(Basis(), c.pontos[a] + Vector3.UP * 0.2))
	await quadros(30)
	var n: Node3D = Populacao.criar({"idade": 30, "embriaguez": 0.0}, v.global_position - sentido * 6.0)
	n.passear(a, b)
	var dentro := 0
	var passou := false
	for i in 200:
		await quadros(6)
		var l: Vector3 = v.to_local(n.global_position)
		if absf(l.x) < v.largura / 2.0 - 0.1 and absf(l.z) < v.comprimento / 2.0 - 0.1:
			dentro += 1
		if l.z < -v.comprimento / 2.0 - 0.5:
			passou = true
			break
	conferir(passou, "passou pela viatura (parou em %s)" % v.to_local(n.global_position).snappedf(0.1))
	igual(dentro, 0, "sem atravessar a lataria")
	await _limpar_viatura(v, [n])


## Pedestre atravessando na frente da viatura que quer seguir: ninguém fica cedendo a vez para sempre.
func teste_pedestre_e_viatura_nao_se_travam() -> void:
	limite_segundos = 150.0
	await iniciar_partida()
	Mundo.sair_interior()
	var v := await _viatura()
	var partida: Transform3D = v.global_transform
	# [de onde, para onde] em relação à viatura; o segundo é o caso que travou no portão do batalhão.
	for caso: Array in [[Vector3(-2.5, 0, -4), Vector3(4, 0, -4)], [Vector3(-1.5, 0, -3), Vector3(2.8, 0, -3.9)], [Vector3(1.4, 0, -4.5), Vector3(-4, 0, -4)], [Vector3(0.2, 0, -3.5), Vector3(0.3, 0, -14)]]:
		v.parar_ia()
		v.teleportar(partida)
		await quadros(10)
		var n: Node3D = Populacao.criar({"idade": 30, "embriaguez": 0.0}, v.to_global(caso[0]), "teste")
		n._no = Populacao.calcadas().mais_perto(n.global_position)
		n._passeio = true
		n._rota = PackedVector3Array([v.to_global(caso[1])])
		n._mudar("andando")
		v.circular(30.0)
		var z: float = v.global_position.z
		conferir(await ate(func(): return absf(v.global_position.z - z) > 12.0, 15.0), "caso %s: a viatura seguiu (%.1f m; pessoa em %s)" % [caso, absf(v.global_position.z - z), v.to_local(n.global_position).snappedf(0.1)])
		igual(n.saude, 100.0, "ninguém atropelado")
		n.queue_free()
	# Jogador parado ao volante: o pedestre espera um pouco e depois passa.
	v.parar_ia()
	v.teleportar(partida)
	v.entrar(Jogo.jogador, "motorista")
	await quadros(10)
	var p: Node3D = Populacao.criar({"idade": 30, "embriaguez": 0.0}, v.to_global(Vector3(-0.9, 0, -4)), "teste")
	p.ir_para(v.to_global(Vector3(5, 0, -4)))
	conferir(await ate(func(): return v.to_local(p.global_position).x > 3.0, 15.0), "atravessou na frente do carro parado (%s)" % v.to_local(p.global_position).snappedf(0.1))
	v.sair(Jogo.jogador)
	await _limpar_viatura(v, [p])
