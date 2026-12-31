extends "res://testes/quartel_base.gd"
## Colegas: equipe, falas, favores, cobertura, aviso de placa e apoio.

var _bloqueio := ""


func teste_equipe_varia() -> void:
	var vistos := {}
	var iguais := 0
	var antes := []
	for funcao: String in ["P3", "P2", "motorista", "encarregado"]:
		for k in 30:
			var t := {"inicio": 420 + k * 48 * 60}
			var e: Array = Quartel.Convivio.montar_equipe(t, funcao)
			var ids: Array = e.map(func(m): return m.id)
			igual(ids, Quartel.Convivio.montar_equipe(t, funcao).map(func(m): return m.id), "equipe estável no mesmo turno")
			igual(e.size(), 3 if funcao in ["P3", "P2"] else 2, "tamanho da equipe")
			for m: Dictionary in e:
				var c: Dictionary = Quartel.Convivio.colega(m.id)
				conferir(m.funcao != "motorista" or c.motorista, "motorista habilitado")
				conferir(m.funcao != "encarregado" or c.grad != "Sd", "encarregado graduado")
				vistos[m.id] = true
			conferir(ids.size() == ids.reduce(func(a, x): a[x] = 1; return a, {}).size(), "sem repetido")
			iguais += int(ids == antes)
			antes = ids
	conferir(vistos.size() >= 9, "gente variada: %d" % vistos.size())
	conferir(iguais < 25, "a equipe muda: %d repetições em 120" % iguais)


func teste_falas() -> void:
	var d: Dictionary = Dados.ler("res://quartel/dados/falas.json")
	conferir(d.falas.size() >= 80, "%d falas" % d.falas.size())
	igual(Quartel.Convivio.todos().size(), 12, "colegas")
	for c: Dictionary in Quartel.Convivio.todos():
		for s in ["viatura", "noite", "rancho", "inicio", "fim", "atrito", "omissao", "aviso_atraso", "cobriu", "apoio",
				"pos_ocorrencia", "excesso", "rumo_ok", "rumo_ruim", "ocupado"]:
			for i in 12:
				conferir(Quartel.convivio.fala(s, c.id) != "", "%s sem fala de %s" % [c.id, s])
		var x: String = Quartel.convivio.fala("aviso_placa", c.id, {"placa": "ABC1D23", "modelo": "hatch", "cor": "prata"})
		conferir(x.contains("ABC1D23") and not x.contains("{"), "placa na fala: " + x)


func teste_descricao_de_veiculo() -> void:
	igual(Quartel.batalhao.descrever({"modelo": "moto", "cor": "branco"}), "moto branca", "concorda")
	igual(Quartel.batalhao.descrever({"modelo": "suv", "cor": "preto"}), "SUV preto", "sigla")
	igual(Quartel.batalhao.descrever({"modelo": "van", "cor": "prata"}), "van prata", "cor sem gênero")


## Colega com relação ruim fica na viatura na ocorrência; com relação boa, desce junto.
func teste_convivio_na_ocorrencia() -> void:
	await iniciar_partida()
	Relogio.correndo = false
	Mundo.sair_interior()
	await _assumir()
	if not Quartel.em_servico:
		return
	for ruim: bool in [true, false]:
		for m: Dictionary in Quartel.equipe:
			Carreira.relacoes["colega_" + m.id] = -60.0 if ruim else 60.0
		Quartel.viatura.entrar(Jogo.jogador, Quartel.assento_do_jogador())
		conferir(await ate(func(): return Quartel.corpos_da_equipe().all(func(n): return n.veiculo == Quartel.viatura), 12.0), "embarcados")
		Ocorrencias.ativa = {"id": 1, "tipo": "perturbacao", "pos": Quartel.viatura.global_position, "bairro": "centro",
			"prioridade": 1, "estado": "no_local", "natureza": "", "endereco": "", "criada": 0, "prazo": 99999, "dados": {}}
		Quartel.viatura.sair(Jogo.jogador)
		await quadros(5)
		var fora: int = Quartel.corpos_da_equipe().filter(func(n): return n.veiculo == null).size()
		igual(fora, 0 if ruim else 3, "omissão" if ruim else "apoio")
		igual(Quartel.apoio_da_equipe(), 0.0 if ruim else 1.0, "medida do apoio")
		Ocorrencias.ativa = {}


## Puxa conversa até o colega pedir o favor do tipo dado; aceita só esse.
func _pedido(id: String, tipo: String, aceitar := true) -> bool:
	var f: Dictionary = {}
	for x: Dictionary in Dados.ler("res://quartel/dados/falas.json").favores:
		if x.tipo == tipo:
			f = x
	var estado := {"veio": false, "bloqueio": ""}
	Interface.responder_teste = func(_t: String, _x: String, opcoes: Array) -> int:
		if opcoes[0].texto == f.sim:
			estado.veio = true
			estado.bloqueio = opcoes[0].get("bloqueada", "")
			return 0 if aceitar else 1
		return opcoes.size() - 1
	for i in 400:
		Quartel.convivio.ultima_conversa = {}
		Quartel.convivio.ultimo_favor = -99999
		Carreira.relacoes["colega_" + id] = 20.0
		await Quartel.convivio.conversar(id, "rancho")
		if estado.veio:
			_bloqueio = estado.bloqueio
			return true
	return false


func teste_favores_e_emprestimos() -> void:
	await iniciar_partida()
	Relogio.correndo = false
	Mundo.sair_interior()
	var id := "luz"
	Vida.dinheiro = 200.0
	conferir(await _pedido(id, "cafe"), "pede café")
	igual(Vida.dinheiro, 194.0, "pagou o café")
	igual(Quartel.Convivio.relacao(id), 24.0, "relação pelo café")
	conferir(await _pedido(id, "dinheiro", false), "pede dinheiro")
	igual(Vida.dinheiro, 194.0, "recusou: não paga")
	igual(Quartel.Convivio.relacao(id), 19.0, "recusa custa pouco")
	Vida.dinheiro = 10.0
	conferir(await _pedido(id, "dinheiro"), "pede dinheiro de novo")
	conferir(_bloqueio != "", "sem saldo, a opção vem bloqueada")
	igual(Quartel.convivio.emprestimos, [], "sem saldo não empresta")
	igual(Vida.dinheiro, 10.0, "não fica devendo")
	Vida.dinheiro = 200.0
	conferir(await _pedido(id, "dinheiro"), "pede dinheiro com saldo")
	igual(Vida.dinheiro, 160.0, "emprestou 40")
	igual(Quartel.Convivio.relacao(id), 28.0, "relação pelo empréstimo")
	igual(Quartel.convivio.emprestimos.size(), 1, "anotado")
	# Atravessa salvar e carregar, e volta no prazo.
	Quartel.importar(JSON.parse_string(JSON.stringify(Quartel.exportar())))
	var volta: int = Quartel.convivio.emprestimos[0].volta
	conferir(volta >= Relogio.minutos + 6 * DIA and volta <= Relogio.minutos + 10 * DIA, "prazo de 6 a 10 dias")
	Relogio.minutos = volta - 1
	Quartel.convivio.dia_passou()
	igual(Vida.dinheiro, 160.0, "antes do prazo, nada")
	Relogio.minutos = volta
	Quartel.convivio.dia_passou()
	igual(Vida.dinheiro, 200.0, "devolveu")
	igual(Quartel.convivio.emprestimos, [], "quitado")
	igual(Quartel.Convivio.relacao(id), 30.0, "devolver aproxima")


## Cobrir o turno de um colega entra na escala, gera dívida e, se faltar, custa caro com ele.
func teste_cobrir_turno_de_colega() -> void:
	for faltar: bool in [false, true]:
		Carreira.novo_jogo()
		Quartel.novo_jogo()
		_faltas.clear()
		await iniciar_partida()
		Relogio.correndo = false
		Mundo.sair_interior()
		var id := ""
		for c: Dictionary in Quartel.Convivio.todos():
			if not Quartel.convivio._turno_para_cobrir(c.id).is_empty():
				id = c.id
				break
		conferir(id != "", "alguém tem turno que cabe na folga")
		if id == "":
			return
		conferir(await _pedido(id, "turno"), "pede cobertura")
		igual(Quartel.convivio.devendo.get(id, 0), 1, "ficou devendo")
		igual(Quartel.Convivio.relacao(id), 30.0, "relação pelo turno")
		igual(Quartel.escala.extras.size(), 1, "entrou na escala")
		var extra: Dictionary = Quartel.escala.extras[0]
		var c: Dictionary = Quartel.Convivio.colega(id)
		igual(Quartel.Convivio.turno_de(c, extra.inicio), extra.inicio, "é mesmo o turno da pessoa")
		# Vai direto à manhã do turno coberto, como quem cumpriu os outros.
		Quartel.escala.ultimo_tratado = extra.inicio - 1
		Relogio.minutos = extra.inicio - 30
		igual(Quartel.proximo_turno().inicio, extra.inicio, "é o próximo turno")
		igual(Quartel.proximo_turno().motivo, "cobertura", "motivo")
		if faltar:
			_ate_minuto(extra.inicio + 121)
			igual(_faltas, [extra.inicio], "faltou")
			igual(Quartel.Convivio.relacao(id), 5.0, "quebrou a confiança")
		else:
			_ate_minuto(extra.inicio)
			Quartel.iniciar_servico()
			conferir(Quartel.equipe.all(func(m: Dictionary) -> bool: return m.id != id), "quem pediu está de folga")
			_ate_minuto(Quartel.turno_atual.fim)
			Quartel.encerrar_servico()
			igual(Quartel.Convivio.relacao(id), 34.0, "cumpriu o combinado")
			igual(_faltas, [], "sem falta")


## Colega próximo aponta o carro da lista uma vez; com relação fria, cala.
func teste_aviso_de_placa() -> void:
	await iniciar_partida()
	Relogio.correndo = false
	Mundo.sair_interior()
	await _assumir()
	if not Quartel.em_servico:
		return
	Ocorrencias._proxima = 1 << 40
	Quartel.viatura.entrar(Jogo.jogador, Quartel.assento_do_jogador())
	await quadros(5)
	Quartel.patrulha._proximo_papo = 1 << 40
	var onde := Transform3D(Basis.IDENTITY, Quartel.viatura.global_position + Vector3(14, 0.2, 14))
	var carro: Node3D = Veiculos.criar("hatch", onde, {"cor": "preto", "situacao": "roubado"})
	var limpo: Node3D = Veiculos.criar("sedan", onde.translated(Vector3(5, 0, 0)), {"cor": "prata", "situacao": "regular"})
	await quadros(3)
	for relacao: float in [0.0, 40.0]:
		for m: Dictionary in Quartel.equipe:
			Carreira.relacoes["colega_" + m.id] = relacao
		for i in 40:
			Quartel.patrulha.minuto(Relogio.minutos + i * 2 + Relogio.minutos % 2)
		igual(Quartel.turno_atual.avisadas, [carro.ficha.placa] if relacao > 0.0 else [], "relação %d" % relacao)
	conferir(not Quartel.turno_atual.avisadas.has(limpo.ficha.placa), "carro regular não é apontado")
	# Aviso não repete nem depois de carregar.
	igual(Quartel.exportar().turno_atual.avisadas.size(), 1, "vai no salvamento")
