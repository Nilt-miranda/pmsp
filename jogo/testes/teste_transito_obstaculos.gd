extends "res://testes/caso.gd"
## Trânsito diante do que atrapalha: pedestre, viatura largada na rua, fugitivo fechado e sirene.


func _preparar(pos: Vector3, hora: int = 12) -> void:
	await iniciar_partida()
	Relogio.reiniciar(hora, 0)
	Mundo.sair_interior()
	Jogo.jogador.teleportar(Transform3D(Basis.IDENTITY, pos))
	Veiculos.transito.ligado = true # teste_veiculos desliga
	Veiculos.transito.encher()
	await quadros(5)


## Diagnóstico: o que segura quem está parado no cruzamento sem ninguém na frente.
func _por_que_espera(v: Node3D) -> String:
	var c: Dictionary = v.ia._proximo_cruzamento()
	if c.is_empty():
		return ""
	var tr: Node = Veiculos.transito
	var nomes := func(lista: Array): return lista.filter(func(o): return is_instance_valid(o.v)).map(func(o): return "%s %s %d>%d %s" % [o.v.tipo, o.v.global_position.round(), o.de, o.para, o.v.ia.modo if o.v.ia else "sem ia"])
	return " cruzamento %s %d>%d, sinal %s, saída cheia %s, atravessando %s, dentro %s, fila %s" % [c.no, c.de, c.para, Mundo.sinal_aberto(c.no, int(c.de) % 2 == 1), tr._saida_cheia(c.no, c.para, v), tr._alguem_atravessando(c.no, v), nomes.call(tr._ocupados.get(c.no, [])), nomes.call(tr._filas.get(c.no, []))]


func teste_contornar_viatura_largada() -> void:
	await _preparar(Vector3(-20, 0.2, 60))
	Veiculos.transito.ligado = false
	for v in Veiculos.lista():
		if v.reciclavel:
			Veiculos.remover(v)
	var norte := Basis.looking_at(Vector3(0, 0, -1))
	for caso: Array in [[Vector3(4, 0.05, 60), 45.0], [Vector3(4, 0.05, 60), 7.0], [Vector3(-117.5, 0.05, -60), 40.0]]:
		var vtr: Node3D = Veiculos.criar("viatura_duster", Transform3D(norte, caso[0]))
		var v: Node3D = Veiculos.criar("suv", Transform3D(norte, caso[0] + Vector3(0, 0, caso[1])))
		v.circular(40.0)
		var passou := false
		var diario := []
		for i in 80:
			await quadros(30)
			var o: Dictionary = v.ia._obstaculo(v.ia._lateral, 20.0)
			diario.append("%.1fs x%.1f z%.1f v%.1f alvo%.1f lat%.1f>%.1f sai%.1f re%.1f bloq%.1f o%s" % [i * 0.5, v.global_position.x, v.global_position.z, v.velocidade_longa, v.ia._vel_alvo,
				v.ia._lateral, v.ia._lateral_alvo, v.ia._saindo_de_tras, v.ia._re_por, v.ia._bloqueado_ha, "-" if o.is_empty() else "%.1f" % o.folga])
			if v.global_position.z < caso[0].z - 8.0:
				passou = true
				break
		conferir(passou, "passou pela viatura largada %s" % [caso])
		conferir(vtr.dano + v.dano < 1.0, "sem encostar")
		if not passou or vtr.dano + v.dano >= 1.0:
			print("\n".join(diario))
		Veiculos.remover(vtr)
		Veiculos.remover(v)
		await quadros(3)


func teste_para_para_pedestre() -> void:
	await _preparar(Vector3(30, 0.2, 60))
	Veiculos.transito.ligado = false
	for v in Veiculos.lista():
		if v.reciclavel:
			Veiculos.remover(v)
	var n: Node3D = Populacao.criar(Populacao.nova_ficha("civil"), Vector3(-4, 0.1, 75), "teste")
	var v: Node3D = Veiculos.criar("suv", Transform3D(Basis.looking_at(Vector3(0, 0, 1)), Vector3(-4, 0.05, 30)))
	v.circular(45.0)
	conferir(await ate(func(): return v.parado() and v.global_position.z > 55.0, 10.0), "parou antes dele (z=%.1f)" % v.global_position.z)
	conferir(v.global_position.z < n.global_position.z - 2.5, "guardou distância (z=%.1f)" % v.global_position.z)
	# Se a pessoa não sai do meio da rua, o motorista contorna em vez de esperar para sempre.
	conferir(await ate(func(): return v.global_position.z > n.global_position.z + 6.0, 20.0), "contornou quem não sai (z=%.1f)" % v.global_position.z)
	conferir(is_instance_valid(n) and n.saude >= 100.0, "pedestre ileso (%s, em %s)" % [n.saude, n.global_position])


## Viatura parada no meio da faixa, perto da esquina: com o jogador dentro e com ele em pé ao lado. A rua não pode entupir.
func teste_viatura_largada_nao_entope() -> void:
	limite_segundos = 130.0 # o mais longo do arquivo; com o PC ocupado não cabe em 90
	for pos: Vector3 in [Vector3(-117.5, 0.05, -95), Vector3(4, 0.05, 30)]:
		var dentro := pos.x < -100.0
		await _preparar(pos + Vector3(-2.2, 0.2, 0))
		for v in Veiculos.perto(pos, 9.0):
			Veiculos.remover(v)
		var vtr: Node3D = Veiculos.criar("viatura_duster", Transform3D(Basis.looking_at(Vector3(0, 0, -1)), pos))
		if dentro:
			vtr.entrar(Jogo.jogador, "passageiro")
		var pior := 0.0
		var onde := ""
		var passaram := {}
		var diario := {} # carro perto da viatura -> o que ele fez, para explicar a falha
		var pior_id := 0
		for t in 90:
			await quadros(60)
			for v in Veiculos.lista():
				if not v.reciclavel or v.ia == null or v.ia.modo == "":
					continue
				if v.global_position.distance_to(pos) < 12.0:
					passaram[v.ficha.placa] = true
					var o: Dictionary = v.ia._obstaculo(v.ia._lateral, 20.0)
					diario.get_or_add(v.get_instance_id(), []).append("%ds x%.1f z%.1f v%.1f alvo%.1f lat%.1f>%.1f real%.1f sai%.1f re%.1f bloq%.1f parado%.0f o%s" % [t, v.global_position.x, v.global_position.z, v.velocidade_longa, v.ia._vel_alvo,
						v.ia._lateral, v.ia._lateral_alvo, v.ia._lateral_real(), v.ia._saindo_de_tras, v.ia._re_por, v.ia._bloqueado_ha, v.ia.parado_ha, "-" if o.is_empty() else "%.1f %s lado%.1f" % [o.folga, o.no.name, o.lado]])
				if v.ia.parado_ha > pior:
					pior = v.ia.parado_ha
					pior_id = v.get_instance_id()
					onde = "%s em %s%s" % [v.tipo, v.global_position.round(), _por_que_espera(v)]
		if pior >= 45.0:
			print("\n".join(diario.get(pior_id, [])))
		print("viatura largada em %s: pior espera %.0f s (%s), %d carros passaram" % [pos, pior, onde, passaram.size()])
		conferir(pior < 45.0, "ninguém fica atrás da viatura (%.0f s, %s)" % [pior, onde])
		conferir(vtr.dano < 1.0, "ninguém bate na viatura")
		if dentro:
			vtr.sair(Jogo.jogador)
		Veiculos.remover(vtr)


## Quem decidiu fugir mas está fechado no trânsito se entrega, em vez de "fugir" parado.
func teste_fuga_fechada_no_transito() -> void:
	await _preparar(Vector3(-10, 0.2, 60))
	Veiculos.transito.ligado = false
	for v in Veiculos.lista():
		if v.reciclavel:
			Veiculos.remover(v)
	Jogo.jogador.fardado = true
	var sul := Basis.looking_at(Vector3(0, 0, 1))
	var frente: Node3D = Veiculos.criar("van", Transform3D(sul, Vector3(-4, 0.05, 66)))
	var ladrao: Node3D = Veiculos.criar("hatch", Transform3D(sul, Vector3(-4, 0.05, 60)), {"situacao": "furtado", "resposta": "fugiu"})
	var atras: Node3D = Veiculos.criar("suv", Transform3D(sul, Vector3(-4, 0.05, 54.5)))
	var lado: Node3D = Veiculos.criar("pickup", Transform3D(sul, Vector3(-1.2, 0.05, 61)))
	await quadros(30)
	ladrao.fugir_de(Jogo.jogador)
	await quadros(5)
	igual(ladrao.mandar_encostar(), "obedeceu", "sem saída, obedece")
	conferir(not ladrao.em_fuga and ladrao.abordado(), "parado para a abordagem")
	igual(ladrao.mandar_encostar(), "obedeceu", "não volta a fugir")
	for v in [frente, ladrao, atras, lado]:
		Veiculos.remover(v)


func teste_abre_para_sirene() -> void:
	await _preparar(Vector3(30, 0.2, 60))
	Veiculos.transito.ligado = false
	for v in Veiculos.lista():
		if v.reciclavel:
			Veiculos.remover(v)
	var civil: Node3D = Veiculos.criar("sedan", Transform3D(Basis.looking_at(Vector3(0, 0, -1)), Vector3(4, 0.05, 215)))
	civil.circular(35.0)
	var vtr: Node3D = Veiculos.criar("viatura_duster", Transform3D(Basis.looking_at(Vector3(0, 0, -1)), Vector3(4, 0.05, 245)))
	vtr.dirigir_ate(Vector3(4, 0, 30), {"sirene": true})
	var passou := false
	for i in 1500:
		await quadros(1)
		if vtr.global_position.z < civil.global_position.z - 6.0:
			passou = true
			break
	conferir(passou, "viatura ultrapassou (viatura z=%.0f, carro z=%.0f)" % [vtr.global_position.z, civil.global_position.z])
	conferir(civil.dano + vtr.dano < 1.0, "sem encostar um no outro")
