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


func teste_transito_cheio_com_semaforo() -> void:
	await _medir(Vector3(12, 0.2, 12)) # esquina de duas avenidas


func teste_transito_cheio_sem_semaforo() -> void:
	await _medir(Vector3(-111, 0.2, -111))


## Três minutos de trânsito cheio em volta de uma esquina.
func _medir(pos: Vector3) -> void:
	await _preparar(pos)
	conferir(Veiculos.lista().filter(func(v): return v.reciclavel).size() >= 10, "rua cheia de uma vez")
	var batidas := []
	var estado := func(v: Node3D) -> String:
		if not v.is_in_group("veiculo"):
			return "%s %s" % [v.name, v.get("estado")]
		return "%s %s rumo %s a %.1f m/s, desvio %.1f>%.1f, ré %.1f, reservado %s" % [v.tipo, v.global_position.round(), v.frente().round(), v.velocidade_longa,
			v.ia._lateral, v.ia._lateral_alvo, v.ia._re_por, v.ia._reservado] if v.ia else v.tipo
	var ouvir := func(v, com, f): batidas.append("%.0f km/h: %s x %s" % [f, estado.call(v), estado.call(com)])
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
						if o.pessoa and quem != Jogo.jogador:
							onde += " (%s, passeio %s, pausa %.1f, saúde %.0f, rota %d)" % [quem.estado, quem._passeio, quem._pausa, quem.saude, quem._rota.size()]
						elif not o.pessoa and quem.ia:
							onde += " (%s, reservado %s, alvo %.1f)" % [quem.ia.modo, quem.ia._reservado, quem.ia._vel_alvo]
	Eventos.colisao_veiculo.disconnect(ouvir)
	print("trânsito em %s: %d%% andando, pior parada %.0f s (%s), %d batidas, %d roubados vistos" % [pos, 100 * andando / maxi(1, amostras), pior, onde, batidas.size(), roubados.size()])
	for b in batidas.slice(0, 8):
		print("   ", b)
	conferir(andando > amostras * 0.55, "a maioria anda")
	conferir(pior < 60.0, "ninguém fica preso (%.0f s, %s)" % [pior, onde])
	conferir(batidas.size() <= 1, "não se batem (%d)" % batidas.size())
