extends "res://testes/quartel_base.gd"
## Um turno inteiro no batalhão e na rua, e salvar no meio dele.


## Para a mensagem de falha: por que a viatura não anda.
func _onde_parou() -> String:
	var v: Node3D = Quartel.viatura
	var frente: Dictionary = v.ia._obstaculo(0.0, 15.0) if v.ia and v.ia.modo != "" else {}
	if frente.get("pessoa", false):
		var n: Node3D = frente.no
		frente = {"folga": frente.folga, "lado": frente.lado, "em": n.global_position, "jogador": n == Jogo.jogador}
		if n != Jogo.jogador:
			frente.merge({"papel": n.ficha.papel, "dono": n.dono, "estado": n.estado, "passeio": n._passeio, "pausa": n._pausa,
				"freio": n._freio, "pose": n._pose, "rota": n._rota, "nos": [n._no_antes, n._no], "vel": n.velocity})
	return " (em %s, a %.0f km/h, ia '%s', rumo %s, esperando %s, gás %.1f, freio %.1f, freio de mão %s, tentativas %d, à frente %s, perto %s)" % [
		v.global_position.round(), v.velocidade_kmh(), v.ia.modo if v.ia else "", Quartel.patrulha.rumo, Quartel.patrulha._embarcando,
		v.gas, v.freio, v.freio_mao, v.ia._tentativas if v.ia else 0, frente,
		Veiculos.perto(v.global_position, 9.0).map(func(o): return [o.tipo, v.to_local(o.global_position).round()])]


func teste_turno_completo() -> void:
	await iniciar_partida()
	Relogio.correndo = false
	Mundo.sair_interior()
	await _assumir()
	if not Quartel.em_servico:
		return
	conferir(not Mundo.em_interior(), "no pátio")
	Ocorrencias._proxima = 1 << 40 # sem chamado: aqui interessa a patrulha calma
	igual(Quartel.turno_atual.atraso, 0, "sem atraso")
	igual(Relogio.minutos, 420, "a preleção vai até a hora do turno")
	igual(Quartel.turno_atual.viatura, Quartel.viatura.ficha.prefixo, "prefixo")
	igual(Quartel.turno_atual.placas.size(), Veiculos.roubados_do_dia().size(), "placas anotadas")
	igual(Quartel.corpos_da_equipe().size(), 3, "três colegas")
	conferir(Quartel.corpos_da_equipe().all(func(n): return n.veiculo == Quartel.viatura), "colegas sentados")
	igual(Quartel.assento_do_jogador(), "tras_dir", "P3 atrás")
	conferir(Quartel.disponivel(), "disponível para ocorrência")
	# Embarca: o colega dirige sozinho até o primeiro ponto do cartão.
	conferir(Quartel.viatura.entrar(Jogo.jogador, Quartel.assento_do_jogador()), "embarcou")
	Relogio.correndo = true
	var origem: Vector3 = Quartel.viatura.global_position
	conferir(await ate(func(): return Quartel.viatura.global_position.distance_to(origem) > 40.0, 60.0), "o colega sai dirigindo" + _onde_parou())
	conferir(await ate(func(): return Quartel.turno_atual.metas_feitas >= 1, 240.0), "cumpre o primeiro ponto do cartão")
	# Desce com a equipe e volta.
	Quartel.viatura.parar_ia()
	conferir(await ate(func(): return Quartel.viatura.parado(), 15.0), "parou")
	Quartel.viatura.sair(Jogo.jogador)
	await quadros(5)
	igual(Quartel.corpos_da_equipe().filter(func(n): return n.veiculo == null).size(), 0, "sem ocorrência, a equipe espera na viatura")
	Quartel.viatura.entrar(Jogo.jogador, Quartel.assento_do_jogador())
	conferir(await ate(func(): return Quartel.corpos_da_equipe().all(func(n): return n.veiculo == Quartel.viatura), 12.0), "todos embarcam de novo")
	# Conversa e rumo pela tecla C.
	_menu({"Equipe": "Sugerir", "Para onde": "Rodar por Centro"})
	await Quartel.fazer(Quartel.patrulha.menu)
	igual(Quartel.patrulha.rumo.get("tipo"), "livre", "rumo sugerido")
	# Trecho calmo adiantado para no limite.
	var antes: int = Relogio.minutos
	Quartel.patrulha.adiantar(30)
	conferir(Relogio.acelerador > 1.0, "acelerou")
	conferir(await ate(func(): return Relogio.acelerador == 1.0, 30.0), "voltou ao normal")
	conferir(Relogio.minutos >= antes + 30 and Relogio.minutos <= antes + 40, "adiantou meia hora")
	# Fim do turno.
	Relogio.correndo = false
	_ate_minuto(Quartel.turno_atual.fim)
	await quadros(3)
	igual(Quartel.patrulha.rumo.get("tipo"), "patio", "o colega recolhe no fim do turno")
	conferir(await ate(func(): return Quartel.patrulha.viatura_no_patio() and Quartel.viatura.parado(), 300.0),
		"a viatura volta ao pátio dirigida pelo colega: parou em %s" % Quartel.viatura.global_position)
	Quartel.viatura.sair(Jogo.jogador)
	_menu({"Armaria": "Devolver"})
	Mundo.entrar_interior("batalhao")
	await quadros(5)
	conferir(Quartel.turno_atual.devolvida, "viatura entregue")
	await usar("armaria")
	conferir(not Quartel.em_servico, "turno encerrado")
	igual(Combate.armas_cauteladas, [], "arma devolvida")
	igual(Quartel.ultimo_resumo.situacao, "cumprido", "resumo")
	conferir(_menus.back().begins_with("Fim do turno"), "mostra o resumo")
	igual(_comunicacoes(), [], "sem comunicação")
	await usar("vestiario")
	conferir(not Jogo.jogador.fardado, "à paisana")
	igual(Quartel.proximo_turno().inicio, 420 + 48 * 60, "próximo turno")
	conferir(Jogo.controle_livre(), "controle livre")


func teste_salvar_no_meio() -> void:
	await iniciar_partida()
	Relogio.correndo = false
	Mundo.sair_interior()
	await _assumir()
	if not Quartel.em_servico:
		return
	Quartel.viatura.entrar(Jogo.jogador, Quartel.assento_do_jogador())
	Relogio.avancar(95)
	Quartel.convivio.devendo["prado"] = 1
	Quartel.mudar_escala("12x48")
	var antes := JSON.stringify(Quartel.exportar())
	var prefixo: String = Quartel.turno_atual.viatura
	conferir(Salvamento.salvar(9), "salvou")
	Quartel.encerrar_servico()
	Relogio.avancar(3000)
	conferir(await Jogo.carregar_jogo(9), "carregou")
	Relogio.correndo = false
	igual(JSON.stringify(Quartel.exportar()), antes, "estado volta igual")
	await quadros(5)
	conferir(Quartel.em_servico, "de serviço")
	conferir(is_instance_valid(Quartel.viatura) and Quartel.viatura.ficha.prefixo == prefixo, "mesma viatura")
	igual(Quartel.corpos_da_equipe().size(), 3, "colegas de volta")
	conferir(Quartel.corpos_da_equipe().all(func(n): return n.veiculo == Quartel.viatura), "sentados")
	igual(Jogo.jogador.veiculo, Quartel.viatura, "jogador na viatura")
	igual(Quartel.proximo_turno().inicio, 420 + 48 * 60, "próximo turno da escala nova")
	DirAccess.remove_absolute(Salvamento.caminho(9))
