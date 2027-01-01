extends "res://testes/caso.gd"


## Fila colada atrás da viatura parada: o primeiro precisa de ré para sair, e os de trás abrem espaço.
func _fila(folga: float) -> void:
	await iniciar_partida()
	Relogio.reiniciar(12, 0)
	Mundo.sair_interior()
	Jogo.jogador.teleportar(Transform3D(Basis.IDENTITY, Vector3(-20, 0.2, 60)))
	Veiculos.transito.ligado = false
	for v in Veiculos.lista():
		if v.reciclavel:
			Veiculos.remover(v)
	var norte := Basis.looking_at(Vector3(0, 0, -1))
	var vtr: Node3D = Veiculos.criar("viatura_duster", Transform3D(norte, Vector3(4, 0.05, 60)))
	var fila: Array[Node3D] = []
	var z: float = 60.0 + vtr.comprimento / 2.0 + folga
	for tipo: String in ["sedan", "hatch", "suv"]:
		var v: Node3D = Veiculos.criar(tipo, Transform3D(norte, Vector3(4, 0.05, 60)))
		z += v.comprimento / 2.0
		v.teleportar(Transform3D(norte, Vector3(4, 0.05, z)))
		z += v.comprimento / 2.0 + 1.4
		v.circular(40.0)
		fila.append(v)
	var t := 0.0
	var pior := 0.0
	var saiu := {} # carro -> segundos até deixar a viatura para trás
	var diario: Array[String] = []
	while t < 80.0 and saiu.size() < fila.size():
		await quadros(30)
		t += 0.5
		for v in fila:
			if saiu.has(v):
				continue
			if v.global_position.z < 52.0:
				saiu[v] = t
				continue
			pior = maxf(pior, v.ia.parado_ha)
			if fmod(t, 2.0) == 0.0:
				var o: Dictionary = v.ia._obstaculo(v.ia._lateral, 20.0)
				diario.append("%.0fs %s x%.1f z%.1f v%.1f alvo%.1f lat%.1f>%.1f real%.1f sai%.1f re%.1f quer%s frente %s" % [t, v.tipo, v.global_position.x, v.global_position.z, v.velocidade_longa,
					v.ia._vel_alvo, v.ia._lateral, v.ia._lateral_alvo, v.ia._lateral_real(), v.ia._saindo_de_tras, v.ia._re_por, v.ia.quer_re, "-" if o.is_empty() else "%.1f %s" % [o.folga, o.no.tipo if "tipo" in o.no else "pessoa"]])
	print("fila a %.1f m da viatura: saíram em %s s, maior tempo parado %.0f s" % [folga, saiu.values(), pior])
	if saiu.size() < fila.size() or pior >= 30.0:
		print("\n".join(diario))
	conferir(pior < 30.0, "folga %.1f: %.0f s parado" % [folga, pior])
	conferir(saiu.size() == fila.size(), "folga %.1f: só %d de %d saíram" % [folga, saiu.size(), fila.size()])
	conferir(vtr.dano < 1.0 and fila.all(func(v: Node3D) -> bool: return v.dano < 1.0), "sem encostar")
	Veiculos.remover(vtr)
	for v in fila:
		Veiculos.remover(v)


func teste_fila_encostada() -> void:
	await _fila(0.9)


func teste_fila_perto() -> void:
	await _fila(1.8)


func teste_fila_com_espaco() -> void:
	await _fila(2.7)
