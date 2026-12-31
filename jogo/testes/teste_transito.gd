extends "res://testes/caso.gd"
## Trânsito cheio por alguns minutos: nasce em volta do jogador, anda, não bate, não engaveta, cede a pedestre e sirene.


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


func teste_transito_cheio() -> void:
	# Esquina de duas avenidas com semáforo e depois esquina sem semáforo.
	for pos: Vector3 in [Vector3(12, 0.2, 12), Vector3(-111, 0.2, -111)]:
		await _preparar(pos)
		conferir(Veiculos.lista().filter(func(v): return v.reciclavel).size() >= 10, "rua cheia de uma vez")
		var batidas := []
		var ouvir := func(v, com, f): batidas.append("%s x %s: %.0f km/h em %s (%s)" % [v.tipo, com.name, f, v.global_position.round(), v.ia.modo if v.ia else "parado"])
		Eventos.colisao_veiculo.connect(ouvir)
		var parado_ha := {}
		var pior := 0.0
		var onde := ""
		var andando := 0
		var amostras := 0
		var roubados := {}
		for t in 180:
			await quadros(60)
			for v in Veiculos.lista():
				if not v.reciclavel or v.ia == null or v.ia.modo == "":
					continue
				if v.roubado():
					roubados[v.ficha.placa] = true
				amostras += 1
				var id: int = v.get_instance_id()
				if v.velocidade_kmh() > 3.0:
					andando += 1
					parado_ha[id] = 0.0
				else:
					parado_ha[id] = parado_ha.get(id, 0.0) + 1.0
					if parado_ha[id] > pior:
						pior = parado_ha[id]
						onde = "%s em %s, reservado %s, alvo %.1f" % [v.tipo, v.global_position.round(), v.ia._reservado, v.ia._vel_alvo]
						var o: Dictionary = v.ia._obstaculo(v.ia._lateral, 20.0)
						if o.is_empty():
							onde += _por_que_espera(v)
						else:
							var quem: Node3D = o.no
							onde += ", por causa de %s em %s a %.1f m" % [quem.name, quem.global_position.round(), o.folga]
							if not o.pessoa and quem.ia:
								onde += " (%s, reservado %s, alvo %.1f)" % [quem.ia.modo, quem.ia._reservado, quem.ia._vel_alvo]
		Eventos.colisao_veiculo.disconnect(ouvir)
		print("trânsito em %s: %d%% andando, pior parada %.0f s (%s), %d batidas, %d roubados vistos" % [pos, 100 * andando / maxi(1, amostras), pior, onde, batidas.size(), roubados.size()])
		for b in batidas.slice(0, 8):
			print("   ", b)
		conferir(andando > amostras * 0.55, "a maioria anda")
		conferir(pior < 60.0, "ninguém fica preso (%.0f s, %s)" % [pior, onde])
		conferir(batidas.size() <= 1, "não se batem (%d)" % batidas.size())


func teste_para_para_pedestre() -> void:
	await _preparar(Vector3(30, 0.2, 60))
	Veiculos.transito.ligado = false
	for v in Veiculos.lista():
		if v.reciclavel:
			Veiculos.remover(v)
	var n: Node3D = Populacao.criar(Populacao.nova_ficha("civil"), Vector3(-4, 0.1, 75), "teste")
	var v: Node3D = Veiculos.criar("suv", Transform3D(Basis.looking_at(Vector3(0, 0, 1)), Vector3(-4, 0.05, 30)))
	v.circular(45.0)
	await quadros(600)
	conferir(is_instance_valid(n) and n.saude >= 100.0, "pedestre ileso")
	conferir(v.parado() and v.global_position.z < n.global_position.z - 2.5 and v.global_position.z > 55.0, "parou antes dele (z=%.1f)" % v.global_position.z)
	Populacao.liberar(n)
	if is_instance_valid(n):
		n.queue_free()
	await quadros(240)
	conferir(v.velocidade_kmh() > 10.0, "segue quando a rua libera")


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
