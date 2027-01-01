extends "res://testes/ocorrencias_comum.gd"
## Gerador, condução até o balcão, BO torto, abandono e save no meio. Os tipos, um a um, ficam em teste_ocorrencias_<grupo>.gd.


func teste_tabelas() -> void:
	igual(Ocorrencias.TIPOS.size(), 10, "tipos do GDD e dos lugares da 0.4")
	for tipo in Ocorrencias.TIPOS:
		var s: GDScript = load("res://ocorrencias/roteiros/%s.gd" % tipo)
		igual(s.DESPACHOS.keys(), s.VARIACOES.keys(), tipo + ": um despacho por variação")


func teste_bo() -> void:
	var oc := {"natureza": "furto em comércio", "dados": {"semente": 5, "fatos": {"natureza": "furto", "alternativas": ["roubo"],
		"chegada": "fugiu", "envolvidos": [{"nome": "Ana", "papeis": ["Vítima", "Solicitante"]}], "objetos": ["celular"], "iscas": ["faca"],
		"forca": "algemas", "providencia": "conduzido", "historico": "a", "exagero": "b"}}}
	var campos := Bo.montar(oc)
	var certas := Bo.respostas_certas(campos)
	igual(Bo.avaliar(campos, certas).situacao, "ok", "BO fiel")
	igual(Bo.avaliar(JSON.parse_string(JSON.stringify(campos)), JSON.parse_string(JSON.stringify(certas))).situacao, "ok", "BO vindo de um save")
	for c in campos:
		var torto := certas.duplicate(true)
		if c.tipo == "varios":
			torto[c.id] = [0, 1]
			igual(Bo.avaliar(campos, torto).situacao, "falso", "objeto inventado é BO falso")
			torto[c.id] = []
			igual(Bo.avaliar(campos, torto).situacao, "incoerente", "objeto esquecido é erro")
		elif c.id == "forca":
			torto[c.id] = 0
			igual(Bo.avaliar(campos, torto).situacao, "falso", "esconder a força é BO falso")
		else:
			torto[c.id] = -1
			igual(Bo.avaliar(campos, torto).erros, [c.id], "campo em branco: " + c.id)


## Toda combinação de chegada, força, providência e objetos tem resposta escrita na caderneta.
func teste_caderneta_responde_tudo() -> void:
	for tipo in Ocorrencias.TIPOS:
		var natureza: String = Ocorrencias.TIPOS[tipo].natureza
		for chegada in Bo.CHEGADAS:
			for forca in Bo.FORCAS:
				for prov in Bo.PROVIDENCIAS:
					for objetos in [[], ["celular da vítima", "faca"]]:
						var oc := {"natureza": natureza, "dados": {"semente": 9, "fatos": {"natureza": "ameaça", "alternativas": [natureza, "dano"],
							"chegada": chegada, "envolvidos": [{"nome": "Ana", "papeis": ["Parte envolvida", "Vítima"]}, {"nome": "Beto", "papeis": ["Autor"]}],
							"objetos": objetos, "iscas": ["revólver"], "forca": forca, "providencia": prov, "historico": "Tudo resolvido.", "exagero": "Mentira."}}}
						ler_caderneta(Bo.montar(oc), Bo.caderneta(oc), "%s %s %s %s" % [tipo, chegada, forca, prov])


func teste_conducao_e_delegacia() -> void:
	await _partida()
	# Condução inteira: viatura, delegacia, balcão de presos, folha do BO.
	if not await _chegar("furto_comercio", "contido", 0):
		return
	var rot: RefCounted = Ocorrencias.roteiro
	rot.deter("autor")
	rot.depois_de_deter("autor")
	igual(Ocorrencias.ativa.dados.fase, "conducao", "vai para a condução")
	var v: Node3D = Veiculos.criar("viatura_duster", Transform3D(Basis.IDENTITY, Jogo.jogador.global_position + Vector3(3, 0, 3)))
	await quadros(30)
	conferir(is_instance_valid(Ocorrencias.conducao._alca_viatura), "a viatura oferece embarcar o detido")
	Ocorrencias.conducao._alca_viatura.interagir(Jogo.jogador)
	igual(Ocorrencias.ativa.dados.detidos[0].estado, "viatura", "detido no compartimento")
	conferir(Ocorrencias.conducao.pode_entregar(Ocorrencias.ativa.dados.detidos[0]) == false, "longe da delegacia não entrega")
	v.teleportar(Transform3D(Basis.IDENTITY, Vector3(180, 0.1, 4)))
	await quadros(10)
	Mundo.entrar_interior("delegacia")
	await quadros(5)
	igual(Ocorrencias._alcas_dp.size(), 2, "pontos da delegacia ligados")
	Ocorrencias._alcas_dp[0].interagir(Jogo.jogador)
	igual(Ocorrencias.ativa.dados.fase, "bo", "preso apresentado")
	conferir(Ocorrencias._alcas_dp[1].ativo, "balcão ativo")
	Ocorrencias._alcas_dp[1].interagir(Jogo.jogador)
	conferir(is_instance_valid(Ocorrencias._tela), "folha do BO aberta")
	# Duas incoerências: o delegado devolve uma vez.
	var torto := Bo.respostas_certas(Ocorrencias._campos)
	torto.natureza = (int(torto.natureza) + 1) % 2
	torto.chegada = (int(torto.chegada) + 1) % 4
	Ocorrencias._ao_assinar(torto)
	conferir(not Ocorrencias.ativa.is_empty() and Ocorrencias._pendencias.size() == 2, "BO devolvido")
	Ocorrencias.assinar_bo(torto)
	conferir(Ocorrencias.ativa.is_empty(), "segunda vez encerra")
	igual(_ultimo.r.bo, "incoerente", "BO incoerente")
	conferir(_ultimo.r.itens.desfecho < 84, "flagrante relaxado derruba o desfecho")
	igual(_da_ocorrencia(), 0, "ninguém da cena sobrou")
	igual(Ocorrencias._alcas_dp.size(), 0, "balcão desligado")


func teste_salvar_e_fim_de_turno() -> void:
	await _partida()
	# Save em cada fase volta coerente.
	await _chegar("roubo_pedestre", "saiu", 1)
	var id: int = Ocorrencias.ativa.id
	Ocorrencias.roteiro.marcar("tecnica", 10, "teste")
	conferir(await Jogo.restaurar(Salvamento.capturar()), "volta no meio da cena")
	await ate(func(): return Ocorrencias.roteiro != null, 3.0)
	await quadros(20)
	igual(Ocorrencias.ativa.get("id", 0), id, "mesma ocorrência")
	igual(int(Ocorrencias.ativa.dados.atraso), 1, "mesmo atraso")
	igual(Ocorrencias.ativa.dados.marcas.filter(func(m): return m.texto == "teste").size(), 0, "a cena recomeça limpa")
	conferir(Ocorrencias.roteiro != null and Ocorrencias.roteiro.existe("autor"), "a cena foi remontada")
	Ocorrencias.roteiro.deter("autor")
	Ocorrencias.roteiro._preso()
	conferir(await Jogo.restaurar(Salvamento.capturar()), "volta na condução")
	await quadros(30)
	igual(Ocorrencias.ativa.get("dados", {}).get("fase", ""), "conducao", "fase da condução")
	igual(_da_ocorrencia(), 1, "o detido voltou")
	Ocorrencias.conducao.entregar()
	igual(Ocorrencias.ativa.dados.fase, "bo", "BO em aberto")
	conferir(await Jogo.restaurar(Salvamento.capturar()), "volta no BO")
	await quadros(5)
	Ocorrencias.assinar_bo()
	conferir(Ocorrencias.ativa.is_empty() and _ultimo.r.bo == "ok", "BO assinado depois de carregar")
	# A caminho, e depois fim do turno no meio.
	Ocorrencias.criar("briga_bar", Mundo.calcada_perto(Vector3(60, 0, 120)))
	await quadros(3)
	conferir(await Jogo.restaurar(Salvamento.capturar()), "volta a caminho")
	igual(Ocorrencias.ativa.get("estado", ""), "aceita", "continua a caminho")
	await _chegar_na_ativa()
	conferir(_da_ocorrencia() > 0, "cena montada")
	Eventos.servico_encerrado.emit({})
	await quadros(3)
	conferir(Ocorrencias.ativa.is_empty() and _ultimo.r.abandonada, "fim de turno abandona")
	igual(_da_ocorrencia(), 0, "fim de turno limpa a cena")


func _chegar_na_ativa() -> void:
	_ir(Mundo.calcada_perto(Ocorrencias.ativa.pos))
	await ate(func(): return Ocorrencias.roteiro != null and Ocorrencias.ativa.estado == "no_local", 3.0)
