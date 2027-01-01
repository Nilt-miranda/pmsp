extends "res://testes/caso.gd"
## Carro estacionado junto à guia em rua de 10 m: o trânsito passa sem parar, sem bater e sem engavetar.


func _preparar(pos: Vector3) -> void:
	await iniciar_partida()
	Relogio.reiniciar(12, 0)
	Mundo.sair_interior()
	Jogo.jogador.teleportar(Transform3D(Basis.IDENTITY, pos))
	Veiculos.transito.ligado = false
	for v in Veiculos.lista():
		if v.reciclavel:
			Veiculos.remover(v)
	await quadros(5)


## Quatro carros em fila e um na mão contrária passam pelo parado, para cada tipo parado.
func teste_fila_passa_pelo_estacionado() -> void:
	await _preparar(Vector3(-60, 0.2, 60))
	for tipo: String in ["hatch", "van", "moto"]:
		var parado: Node3D = Veiculos.estacionar_perto(Veiculos.nova_ficha(tipo), Vector3(-125, 0, -60))
		conferir(parado != null, "vaga na Rua Sabará")
		if parado == null:
			return
		var rumo: Vector3 = parado.frente()
		var l: Dictionary = Veiculos.malha.localizar(parado.global_position, rumo)
		var fila := []
		for k in 4:
			var t := Transform3D(Basis.looking_at(rumo), l.ponto - rumo * (24.0 + 11.0 * k))
			var v: Node3D = Veiculos.criar(["suv", "van", "hatch", "moto"][k], t)
			v.linear_velocity = rumo * 9.0
			v.circular(42.0)
			fila.append(v)
		var contra: Dictionary = Veiculos.malha.localizar(parado.global_position + rumo * 22.0, -rumo)
		var outro: Node3D = Veiculos.criar("van", Transform3D(Basis.looking_at(-rumo), contra.ponto))
		outro.linear_velocity = -rumo * 9.0
		outro.circular(42.0)
		var mais_lento := {}
		var todos := false
		var diario := []
		var levou := 0.0
		for i in 160:
			await quadros(15)
			levou += 0.25
			for v in fila:
				var falta: float = (parado.global_position - v.global_position).dot(rumo)
				if falta > -6.0 and falta < 20.0:
					mais_lento[v.tipo] = minf(mais_lento.get(v.tipo, 99.0), v.velocidade_kmh())
					diario.append("%.1fs %s falta%.1f v%.1f alvo%.1f lat%.1f>%.1f sai%.1f bloq%.1f" % [levou, v.tipo, falta, v.velocidade_longa, v.ia._vel_alvo, v.ia._lateral, v.ia._lateral_alvo, v.ia._saindo_de_tras, v.ia._bloqueado_ha])
			todos = fila.all(func(v): return (v.global_position - parado.global_position).dot(rumo) > 6.0 or absf((v.global_position - parado.global_position).dot(rumo.cross(Vector3.UP))) > 8.0)
			if todos:
				break
		print("%s parado: fila passou em %.1f s, mais lento %s" % [tipo, levou, mais_lento])
		conferir(todos and levou < 14.0, "%s: a fila passou (%.1f s)" % [tipo, levou])
		conferir(mais_lento.values().all(func(k): return k > 8.0), "%s: ninguém para atrás do estacionado (%s)" % [tipo, mais_lento])
		var danos := 0.0
		for v in fila + [parado, outro]:
			danos += v.dano
		conferir(danos < 1.0, "%s: ninguém encostou (dano %.1f)" % [tipo, danos])
		if not todos or levou >= 14.0 or danos >= 1.0:
			print("\n".join(diario.slice(0, 70)))
		for v in fila + [parado, outro]:
			Veiculos.remover(v)
		await quadros(3)


## Trânsito cheio com estacionados na frente da padaria e do bar, em ruas de 10 m, por 2 minutos em cada uma.
func teste_transito_cheio_com_estacionados_na_padaria() -> void:
	await _cheio("padaria")


func teste_transito_cheio_com_estacionados_no_bar() -> void:
	await _cheio("bar")


func _cheio(id: String) -> void:
	var porta := Dados.vetor(Dados.lugar(id).porta)
	await _preparar(porta + Vector3(0, 0.1, -1.5))
	var parados := []
	for tipo: String in ["van", "sedan", "pickup"]:
		var p: Node3D = Veiculos.estacionar_perto(Veiculos.nova_ficha(tipo), porta + Vector3(-30 + 30 * parados.size(), 0, 0))
		conferir(p != null, "vaga perto de " + id)
		if p:
			parados.append(p)
	Veiculos.transito.ligado = true
	Veiculos.transito.encher()
	var batidas := []
	var como := func(v: Node) -> String:
		if not "ia" in v:
			return str(v.name)
		return "%s %s %s" % [v.tipo, v.global_position.round(), "parado" if v.ia == null else "%s v%.1f lat%.1f>%.1f sai%.1f re%.1f" % [v.ia.modo, v.velocidade_longa, v.ia._lateral, v.ia._lateral_alvo, v.ia._saindo_de_tras, v.ia._re_por]]
	var ouvir := func(v, com, f): batidas.append("%.0f km/h: %s x %s" % [f, como.call(v), como.call(com)])
	Eventos.colisao_veiculo.connect(ouvir)
	var pior := 0.0
	var onde := ""
	var passaram := {}
	for t in 120:
		await quadros(60)
		for v in Veiculos.lista():
			if not v.reciclavel or v.ia == null or v.ia.modo == "":
				continue
			if parados.any(func(p): return p.global_position.distance_to(v.global_position) < 6.0):
				passaram[v.ficha.placa] = true
			if v.ia.parado_ha > pior:
				pior = v.ia.parado_ha
				onde = "%s em %s" % [v.tipo, v.global_position.round()]
	Eventos.colisao_veiculo.disconnect(ouvir)
	print("%s: %d passaram pelos estacionados, pior espera %.0f s (%s), batidas %s" % [id, passaram.size(), pior, onde, batidas])
	conferir(pior < 30.0, "%s: ninguém engaveta (%.0f s, %s)" % [id, pior, onde])
	conferir(parados.all(func(p): return p.dano < 1.0), id + ": ninguém bate no estacionado")
	conferir(batidas.size() <= 1, "%s: não se batem (%s)" % [id, batidas])
