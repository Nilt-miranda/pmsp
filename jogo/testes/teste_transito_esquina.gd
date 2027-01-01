extends "res://testes/caso.gd"
## Esquina: quem reserva diz a saída certa, e dois caminhos que se cortam nunca têm a vez ao mesmo tempo.

const MINUTO := 120 ## conferências por sorteio, uma a cada meio segundo


func teste_ninguem_cruza_a_frente() -> void:
	limite_segundos = 130.0
	var tr: Node = Veiculos.transito
	var batidas: Array[String] = []
	var ouvir := func(v: Node3D, com: Node, f: float) -> void:
		if "ia" in com and com.ia != null and v.ia != null:
			batidas.append("%.0f km/h %s x %s em %s" % [f, v.tipo, com.tipo, v.global_position.round()])
	for s: int in [12, 22, 31]:
		await iniciar_partida()
		seed(s)
		Relogio.reiniciar(12, 0)
		Mundo.sair_interior()
		Jogo.jogador.teleportar(Transform3D(Basis.IDENTITY, Dados.vetor(Dados.lugar("bar").porta) + Vector3(0, 0.1, -1.5)))
		for v in Veiculos.lista():
			if v.reciclavel:
				Veiculos.remover(v)
		await quadros(5)
		tr.ligado = true
		tr.encher()
		Eventos.colisao_veiculo.connect(ouvir)
		var mentiram := {}
		var juntos := {}
		var passaram := {}
		for t in MINUTO:
			await quadros(30)
			for no: Vector2i in tr._ocupados:
				var dentro: Array = tr._ocupados[no].filter(func(d: Dictionary) -> bool: return is_instance_valid(d.v) and d.v.ia != null and d.v.ia.modo == "circular")
				for a: Dictionary in dentro:
					passaram[[a.v.get_instance_id(), no]] = true
					for c: Dictionary in a.v.ia._cruz:
						if c.no == no and c.de == a.de and c.para != a.para and int(c.fim) > a.v.ia._i:
							mentiram["%s em %s disse %d, vai a %d" % [a.v.tipo, no, a.para, c.para]] = true
					for b: Dictionary in dentro:
						if a.v != b.v and tr._conflito(a.de, a.para, b.de, b.para):
							juntos["%s %d>%d e %s %d>%d em %s" % [a.v.tipo, a.de, a.para, b.v.tipo, b.de, b.para, no]] = true
		Eventos.colisao_veiculo.disconnect(ouvir)
		print("sorteio %d: %d passagens, %d com a saída errada, %d juntos, batidas %s" % [s, passaram.size(), mentiram.size(), juntos.size(), batidas])
		conferir(passaram.size() > 10, "houve trânsito (%d)" % passaram.size())
		conferir(mentiram.is_empty(), "a saída reservada é a do caminho: %s" % [mentiram.keys().slice(0, 4)])
		conferir(juntos.is_empty(), "caminhos que se cortam não têm a vez juntos: %s" % [juntos.keys().slice(0, 4)])
	conferir(batidas.size() <= 1, "ninguém se bate: %s" % [batidas])
