extends "res://testes/caso.gd"

const DIA := 1440
var _punicoes: Array = []


func _init() -> void:
	limite_segundos = 120.0


func _partida() -> void:
	await iniciar_partida()
	Carreira.automatico = false
	Eventos.punicao_aplicada.connect(_anotar)


func _anotar(p: Dictionary) -> void:
	_punicoes.append(p)


func _exit_tree() -> void:
	if Eventos.punicao_aplicada.is_connected(_anotar):
		Eventos.punicao_aplicada.disconnect(_anotar)
	Carreira.automatico = false
	Carreira.bar.resultado_teste = ""
	Interface.responder_teste = Callable()


## Responde pelo começo do texto da opção; o que não estiver na lista vai na primeira.
func _responder(preferidas: Array) -> void:
	Interface.responder_teste = func(_t: String, _x: String, opcoes: Array) -> int:
		for p: String in preferidas:
			for i in opcoes.size():
				if opcoes[i].texto.begins_with(p) and opcoes[i].get("bloqueada", "") == "":
					return i
		return 0


func _pular(dias: float) -> void:
	for h in roundi(dias * 24.0):
		Relogio.minutos += 60
		Carreira._ao_hora(0)
		if (Relogio.minutos / 60) % 24 == 0:
			Carreira._ao_dia(0)


func _ocorrencia(nota: float, detidos: int = 0, bairro: String = "centro") -> void:
	Eventos.ocorrencia_encerrada.emit({"id": 1, "tipo": "furto", "natureza": "Furto em comércio", "bairro": bairro},
		{"exito": nota >= 60.0, "nota": nota, "detidos": detidos, "resumo": ""})


# ---------- Progressão ----------

func _simular(media: float, desvio: float, chance_erro: float) -> Dictionary:
	Carreira.novo_jogo()
	_punicoes.clear()
	var chegou := {}
	var fora := 0
	for turno in 30:
		if Carreira.pode_trabalhar():
			for i in randi_range(2, 4):
				_ocorrencia(clampf(randfn(media, desvio), 0, 100), int(randf() < 0.4), Carreira.BAIRROS.pick_random())
			if randf() < chance_erro:
				Carreira.punir(["leve", "leve", "media", "grave"].pick_random(), "Fato do turno %d" % turno)
			Carreira._ao_encerrar_servico({})
			while not Carreira.disciplina.processos.is_empty():
				await Carreira.disciplina.ouvir(Carreira.disciplina.processos[0], Carreira.geracao)
			if not chegou.has(Carreira.funcao):
				chegou[Carreira.funcao] = turno + 1
		else:
			fora += 1
		_pular(2.0)
		if Carreira.situacao == "detido" and Relogio.minutos >= Carreira.detido_ate:
			Carreira.liberar()
		elif Carreira.situacao == "afastado" and Relogio.minutos >= Carreira.detido_ate:
			Carreira.liberar()
		if Jogo.estado == Jogo.Estado.FIM:
			break
	return {"funcao": Carreira.funcao, "pontos": Carreira.pontos, "chegou": chegou, "fora": fora,
		"sancoes": Carreira.disciplina.sancoes.size(), "fim": Jogo.estado == Jogo.Estado.FIM,
		"exposicao": Carreira.nivel_exposicao(), "comportamento": Carreira.disciplina.comportamento()}


func teste_trinta_turnos() -> void:
	await _partida()
	_responder(["Contar como foi"])
	var bom := await _simular(84.0, 8.0, 0.0)
	print("       bom   ", bom)
	igual(bom.funcao, "encarregado", "turnos bons levam a encarregado")
	conferir(bom.chegou.get("motorista", 99) <= 4, "motorista cedo para quem trabalha bem")
	conferir(bom.pontos >= 600, "pontos para ROCAM")
	var medio := await _simular(64.0, 10.0, 0.12)
	print("       médio ", medio)
	conferir(medio.funcao in ["motorista", "encarregado"], "turnos médios chegam a motorista")
	conferir(medio.pontos < bom.pontos, "médio rende menos que bom")
	var ruim := await _simular(36.0, 12.0, 0.45)
	print("       ruim  ", ruim)
	conferir(ruim.funcao in ["P3", "P2"], "turnos ruins não sobem")
	conferir(ruim.sancoes >= 5, "turnos ruins somam sanções")
	conferir(ruim.pontos < 100, "turnos ruins perdem pontos")


func teste_motorista_cinco_a_dez() -> void:
	await _partida()
	Carreira.funcao = "P2"
	Carreira.pontos = 500
	for i in 4:
		_ocorrencia(90.0)
	conferir(not Carreira.verificar_promocao(), "4 ocorrências não bastam")
	_ocorrencia(90.0)
	conferir(Carreira.verificar_promocao(), "5 boas bastam")
	igual(Carreira.funcao, "motorista", "virou motorista")
	conferir(Carreira.pode_dirigir_viatura(), "dirige viatura")
	Carreira.novo_jogo()
	Carreira.funcao = "P2"
	Carreira.pontos = 500
	for i in 9:
		_ocorrencia(45.0)
	Carreira.pontos = 500
	conferir(not Carreira.verificar_promocao(), "9 ruins não bastam")
	_ocorrencia(45.0)
	Carreira.pontos = 500
	conferir(Carreira.verificar_promocao(), "10 bastam")


func teste_cursos_e_rocam() -> void:
	await _partida()
	igual(Carreira.pode_fuzil(), false, "fuzil exige curso")
	conferir(Carreira.falta_curso("fuzil") != "", "sem função não faz curso")
	Carreira.funcao = "encarregado"
	Carreira.pontos = 650
	var certas := {}
	for c: Dictionary in Carreira.dados().cursos.values():
		for q: Dictionary in c.perguntas:
			certas[q.p] = int(q.c)
	Interface.responder_teste = func(_t: String, x: String, _o: Array) -> int: return certas[x]
	conferir(await Carreira.fazer_curso("fuzil"), "passou no fuzil")
	conferir(Carreira.pode_fuzil(), "pode fuzil")
	Interface.responder_teste = func(_t: String, x: String, _o: Array) -> int: return (int(certas[x]) + 1) % 3
	conferir(not await Carreira.fazer_curso("rocam"), "errou tudo, reprovou")
	conferir(Carreira.falta_curso("rocam").begins_with("Nova turma"), "espera nova turma")
	_pular(6.0)
	Interface.responder_teste = func(_t: String, x: String, _o: Array) -> int: return certas[x]
	conferir(await Carreira.fazer_curso("rocam"), "passou na ROCAM")
	Carreira.pontos = 650 # o pulo de dias rendeu faltas do quartel
	Carreira.entrar_na_rocam()
	igual(Carreira.funcao, "rocam", "entrou na ROCAM")
	Carreira.sair_da_rocam()
	igual(Carreira.funcao, "encarregado", "voltou")


# ---------- Disciplina ----------

func teste_punir_e_defesa() -> void:
	await _partida()
	var g: int = Carreira.geracao
	Carreira.punir("leve", "Atraso de 20 minutos")
	Carreira.punir("leve", "Atraso de 20 minutos")
	igual(Carreira.disciplina.processos.size(), 1, "mesmo fato não vira dois")
	igual(Carreira.pontos, 90, "leve tira 10 uma vez")
	_responder(["Contar como foi"])
	await Carreira.disciplina.ouvir(Carreira.disciplina.processos[0], g)
	igual(_punicoes.back().sancao, "arquivado", "primeira leve assumida vira orientação")
	Carreira.punir("grave", "Abuso de autoridade")
	_responder(["Não dizer nada"])
	await Carreira.disciplina.ouvir(Carreira.disciplina.processos[0], g)
	igual(_punicoes.back().sancao, "detencao", "grave sem defesa dá detenção")
	conferir(Carreira.detido_ate > Relogio.minutos and Carreira.situacao == "detido", "detido")
	conferir(not Carreira.pode_trabalhar(), "não trabalha")


func teste_abordagem_na_ficha() -> void:
	await _partida()
	var r := {"decisao": "liberado", "correto": false, "excessos": 1, "bairro": "centro", "tratamento": 20, "avaliacao": "exagerada", "reclamacao": false,
		"excessos_lista": [{"tipo": "forca_demais", "texto": "Força demais", "gravidade": "grave", "ja_punido": true}]}
	Eventos.abordagem_encerrada.emit(null, r)
	igual(Carreira.disciplina.processos.size(), 0, "o que o combate puniu não conta de novo")
	igual(Carreira.pontos, 100, "nem tira ponto")
	conferir(Carreira.reputacao.centro < 0.0, "bairro sente o tratamento")
	r.excessos_lista[0].ja_punido = false
	r.blitz = true
	Eventos.abordagem_encerrada.emit(null, r)
	igual(Carreira.disciplina.processos.size(), 0, "blitz é da operação")
	r.blitz = false
	Eventos.abordagem_encerrada.emit(null, r)
	igual(Carreira.disciplina.processos.size(), 1, "excesso grave vira comunicação")


func teste_testemunho_pela_relacao() -> void:
	await _partida()
	var soma := {-60.0: 0.0, 0.0: 0.0, 70.0: 0.0}
	for rel: float in soma:
		for i in 200:
			Carreira.relacoes["colega_prado"] = rel
			soma[rel] += float(Carreira.disciplina.testemunho("prado").peso)
	conferir(soma[-60.0] > 0.0, "inimigo piora a defesa")
	conferir(soma[70.0] < soma[0.0] and soma[0.0] < soma[-60.0], "quanto melhor a relação, melhor o testemunho")


func teste_detencao_no_batalhao() -> void:
	await _partida()
	Mundo.sair_interior()
	Carreira.impedir("detido", Relogio.minutos + 2 * DIA)
	var ate_quando: int = Carreira.detido_ate
	var vezes := [0]
	Interface.responder_teste = func(_t: String, _x: String, o: Array) -> int:
		vezes[0] += 1
		return (vezes[0] - 1) % (o.size() - 1)
	await Carreira.disciplina.cumprir(Carreira.geracao)
	conferir(Relogio.minutos >= ate_quando, "cumpriu o tempo")
	conferir(vezes[0] >= 8, "teve o que fazer")
	igual(Carreira.situacao, "", "livre")
	igual(Mundo.interior_atual, "batalhao", "sai no batalhão")
	conferir(Jogo.controle_livre(), "controle devolvido")
	conferir(Vida.fome > 10.0 and Vida.saude > 60.0, "comeu na detenção")


func teste_revelia_e_corregedoria() -> void:
	await _partida()
	Carreira.punir("media", "Faltou com o respeito")
	_pular(3.1)
	conferir(Carreira.disciplina.processos.is_empty(), "decidido à revelia")
	Carreira.liberar()
	Carreira.punir("gravissima", "Disparo indevido")
	igual(Carreira.situacao, "afastado", "afastado na hora")
	var a: Dictionary = Carreira.disciplina.apuracoes[0]
	conferir(int(a.fim) - Relogio.minutos >= 3 * DIA, "leva dias")
	a.prova = 0.95
	a.confessou = true
	_pular(6.1)
	igual(Carreira.disciplina.apuracoes.size(), 0, "apuração decidida")
	igual(Jogo.estado, Jogo.Estado.JOGANDO, "quem confessa não é expulso")
	igual(Carreira.situacao, "detido", "cumpre detenção")
	Carreira.liberar()
	var expulsou := false
	for i in 40:
		Carreira.disciplina.abrir_apuracao("Fato %d" % i, 0.95, false)
		Carreira.disciplina._decidir_apuracao(Carreira.disciplina.apuracoes[0])
		if Jogo.estado == Jogo.Estado.FIM:
			expulsou = true
			break
	conferir(expulsou, "prova forte acaba em expulsão")


func teste_ouvida_automatica() -> void:
	await _partida()
	Carreira.punir("leve", "Cobertura fora do padrão")
	_responder(["Contar como foi"])
	Carreira.automatico = true
	Relogio.avancar(2)
	await quadros(5)
	igual(Carreira.disciplina.processos.size(), 1, "em casa ninguém ouve")
	Mundo.entrar_interior("batalhao")
	Relogio.avancar(1)
	conferir(await ate(func() -> bool: return Carreira.disciplina.processos.is_empty(), 6.0), "ouvido no batalhão")
	conferir(await ate(func() -> bool: return not _punicoes.is_empty(), 6.0), "sanção saiu")


# ---------- Rua ----------

func teste_exposicao_e_queda() -> void:
	await _partida()
	for i in 6:
		_ocorrencia(80.0, 2, "vila_operaria")
	var antes: float = Carreira.exposicao.vila_operaria
	conferir(antes > 40.0, "prisões expõem")
	conferir(Carreira.reputacao.vila_operaria > 5.0, "trabalho bom vira respeito")
	igual(Carreira.exposicao.centro, 0.0, "outro bairro não muda")
	Carreira._ao_dia(1)
	conferir(Carreira.exposicao.vila_operaria < antes and Carreira.exposicao.vila_operaria > antes - 3.0, "cai devagar")


func teste_ameacas() -> void:
	await _partida()
	var g: int = Carreira.geracao
	Carreira.mudar_exposicao("centro", 80.0)
	_responder(["Guardar", "Decorar", "Anotar", "Procurar"])
	for tipo: String in ["bilhete", "carro", "ligacao", "aviso"]:
		Carreira.rua.tensao = 3
		Carreira.rua.pendente = tipo
		var e: float = Carreira.nivel_exposicao()
		await Carreira.rua.disparar(g)
		conferir(Carreira.nivel_exposicao() < e, tipo + ": denunciar reduz a exposição")
		conferir(Carreira.rua.tensao < 3, tipo + ": denunciar reduz a tensão")
	conferir(Carreira.rua.protecao_ate > Relogio.minutos, "proteção pedida")
	var tipos := {}
	for i in 400:
		Carreira.rua.tensao = i % 7
		tipos[Carreira.rua.sortear(40.0 + i % 60)] = true
	igual(tipos.size(), 6, "todos os eventos aparecem")
	Mundo.sair_interior()
	Mundo.entrar_interior("casa")
	Carreira.rua.pendente = "carro"
	Carreira.automatico = true
	Relogio.minutos = 10 * 60 + DIA
	Mundo.sair_interior()
	conferir(await ate(func() -> bool: return Carreira.rua.pendente == "", 5.0), "carro aparece ao sair de casa")


func teste_suborno() -> void:
	await _partida()
	var g: int = Carreira.geracao
	Carreira.mudar_exposicao("centro", 50.0)
	conferir(Carreira.rua.valor_oferta() >= 1000.0, "valor tentador")
	var saldo: float = Vida.dinheiro
	_responder(["Recusar e ir"])
	Carreira.rua.pendente = "suborno"
	await Carreira.rua.disparar(g)
	igual(Vida.dinheiro, saldo, "recusar não rende")
	_responder(["Recusar e contar"])
	var p: int = Carreira.pontos
	Carreira.rua.pendente = "suborno"
	await Carreira.rua.disparar(g)
	conferir(Carreira.pontos > p, "denunciar conta na ficha")
	_responder(["Pegar o envelope"])
	Carreira.rua.pendente = "suborno"
	await Carreira.rua.disparar(g)
	conferir(Vida.dinheiro > saldo + 900.0, "aceitar rende")
	conferir(Carreira.rua.cobranca_em > Relogio.minutos + DIA, "cobrança marcada")
	Relogio.minutos = (Carreira.rua.cobranca_em / DIA + 1) * DIA + 12 * 60
	_responder(["Ficar quieto"])
	var rep: float = Carreira.reputacao.centro
	conferir(await Carreira.rua.tratar(g), "cobraram")
	conferir(Carreira.reputacao.centro < rep and Carreira.rua.aceites == 2, "ceder afunda mais")
	_responder(["Procurar a Corregedoria"])
	Relogio.minutos = (Carreira.rua.cobranca_em / DIA + 1) * DIA + 12 * 60
	await Carreira.rua.tratar(g)
	igual(Carreira.rua.aceites, 0, "confessou")
	igual(Carreira.disciplina.apuracoes.size(), 1, "vai à Corregedoria")
	conferir(Carreira.disciplina.apuracoes[0].confessou, "como confissão")
	# Quem aceita e cala acaba apurado.
	Carreira.novo_jogo()
	Carreira.rua.aceites = 2
	var dias := 0
	while Carreira.disciplina.apuracoes.is_empty() and dias < 200:
		Carreira.rua.dia()
		dias += 1
	conferir(dias < 200, "a conta chega (dia %d)" % dias)


# ---------- Padaria e bar ----------

func teste_padaria() -> void:
	await _partida()
	Relogio.minutos = 8 * 60
	Vida.dinheiro = 100.0
	Vida.fome = 40.0
	var loja: Node = Carreira.padaria
	Mundo.sair_interior()
	Mundo.entrar_interior("padaria")
	await quadros(3)
	conferir(loja.marcador("balcao").get_child_count() > 0, "balcão ligado")
	conferir(Populacao.perto(loja.marcador("atendente_balcao").global_position, 1.5).size() >= 1, "seu Joaquim no lugar")
	igual(loja._texto_caixa(), "", "nada a pagar")
	_responder(["Pedir", "Misto"])
	await loja._balcao()
	igual(loja.conta, 12.0, "conta aberta")
	await loja._comer("mesa_1")
	conferir(Vida.fome > 60.0, "matou a fome")
	await loja._pagar()
	igual(loja.conta, 0.0, "pagou")
	igual(Vida.dinheiro, 88.0, "dinheiro certo")
	# Amizade por visita e conversa, até o misto da casa.
	var dias := 0
	var ofertas := {}
	while dias < 60 and not ofertas.has("misto"):
		Mundo.sair_interior()
		dias += 1
		Relogio.minutos = dias * DIA + 8 * 60
		Mundo.entrar_interior("padaria")
		var o: Dictionary = loja.oferta_do_dia()
		if not o.is_empty() and not ofertas.has(o.item):
			ofertas[o.item] = dias
		_responder(["Conversar", "Aceitar"])
		await loja._balcao()
		loja.prontos.clear()
	print("       ofertas por dia de visita: ", ofertas)
	igual(ofertas.keys(), ["cafe", "pao_na_chapa", "misto"], "ordem das ofertas")
	conferir(ofertas.get("cafe", 0) >= 3 and ofertas.get("misto", 99) <= 40, "ritmo da amizade")
	igual(loja.conta, 0.0, "o que ele oferece não entra na conta")
	# Sair sem pagar.
	_responder(["Pedir", "Coxinha"])
	loja._dia_oferta = Relogio.dia()
	await loja._balcao()
	var rel: float = Carreira.relacao("joaquim")
	Mundo.sair_interior()
	igual(loja.divida, 8.5, "ficou devendo")
	conferir(Carreira.relacao("joaquim") < rel, "ele sentiu")
	_pular(2.1)
	conferir(Carreira.disciplina.processos.any(func(p: Dictionary) -> bool: return p.motivo.contains("não pagou")), "calote chega ao batalhão")
	Mundo.entrar_interior("padaria")
	await loja._pagar()
	igual(loja.divida, 0.0, "acertou")
	Vida.dinheiro = 0.0
	loja.conta = 7.0
	_responder(["Lavar a louça"])
	await loja._pagar()
	igual(loja.conta, 0.0, "lavou a louça")


func teste_bar_e_bebida() -> void:
	await _partida()
	var bar: Node = Carreira.bar
	Relogio.minutos = 19 * 60
	Vida.dinheiro = 200.0
	Jogo.jogador.vestir(false)
	Mundo.sair_interior()
	Mundo.entrar_interior("bar")
	await quadros(3)
	conferir(not bar.mesa.is_empty(), "tem amigo à noite")
	conferir(Carreira.pode_dirigir(), "sóbrio dirige")
	_responder(["Cerveja"])
	await bar._balcao()
	conferir(bar.alcool > 1.0 and not Carreira.pode_dirigir(), "bebeu, não dirige")
	var rel: float = Carreira.relacao(bar.mesa[0].relacao)
	_responder(["Pagar uma rodada e tomar"])
	await bar._sentar()
	conferir(Carreira.relacao(bar.mesa[0].relacao) > rel, "rodada aproxima")
	bar.resultado_teste = "venceu"
	await bar._jogar()
	var antes: int = Carreira.disciplina.processos.size()
	bar.ao_iniciar_servico()
	igual(Carreira.disciplina.processos.size(), antes + 1, "serviço com bebida é punido")
	bar.alcool = 5.0
	bar.pico = 5.0
	for i in 60 * 6:
		bar.minuto()
	conferir(Carreira.pode_dirigir(), "passa com as horas")
	Jogo.jogador.vestir(true)
	bar.alcool = 0.0
	_responder(["Cerveja"])
	await bar._balcao()
	igual(bar.alcool, 0.0, "fardado não bebe")
	Jogo.jogador.vestir(false)


func teste_bebado_nao_dirige() -> void:
	await _partida()
	Mundo.sair_interior()
	var v: Node3D = Veiculos.criar("hatch", Transform3D(Basis.IDENTITY, Vector3(-150, 0.5, 117)))
	await quadros(10)
	Carreira.bar.beber(2.0)
	v.entrar(Jogo.jogador, "motorista")
	conferir(await ate(func() -> bool: return Jogo.jogador.veiculo == null, 3.0), "saiu do volante")


func teste_reconhecido() -> void:
	await _partida()
	var bar: Node = Carreira.bar
	var g: int = Carreira.geracao
	Relogio.minutos = 20 * 60
	Jogo.jogador.vestir(false)
	igual(bar.chance_por_minuto(), 0.0, "desconhecido fica em paz")
	Carreira.mudar_exposicao("vila_operaria", 60.0)
	conferir(bar.chance_por_minuto() > 0.0, "exposto corre risco")
	Mundo.sair_interior()
	Mundo.entrar_interior("bar")
	_responder(["Ligar"])
	await bar.reconhecer(g)
	igual(Mundo.interior_atual, "bar", "ligou e ficou")
	_responder(["Discar 190"])
	var e: float = Carreira.exposicao.vila_operaria
	await bar.reconhecer(g)
	conferir(Carreira.exposicao.vila_operaria > e, "190 expõe")
	_responder(["Pagar e sair"])
	await bar.reconhecer(g)
	igual(Mundo.interior_atual, "", "saiu")


func teste_sinuca_termina() -> void:
	var Regras: GDScript = load("res://carreira/sinuca_regras.gd")
	for partida in 6:
		var r: RefCounted = Regras.new()
		var tacadas := 0
		while r.vencedor < 0 and tacadas < 400:
			var t: Dictionary = r.mirar(0.6)
			r.tacar(t.direcao, t.forca)
			while not r.parado():
				r.andar(0.05)
			tacadas += 1
		conferir(r.vencedor >= 0, "partida acaba")
		print("       sinuca: %d tacadas, %s" % [tacadas, r.placar])
		for b: Dictionary in r.bolas:
			conferir(b.fora or Rect2(-1, -1, 102, 52).has_point(b.p), "bola não escapa da mesa")


# ---------- Salvar e ficha ----------

func teste_salvar() -> void:
	await _partida()
	for i in 4:
		_ocorrencia(77.0, 1)
	Carreira.punir("media", "Teste")
	Carreira.mudar_relacao("joaquim", 22.0)
	Carreira.rua.aceites = 1
	Carreira.padaria.divida = 9.5
	Carreira.bar.beber(2.0)
	Carreira.cursos.fuzil = true
	var antes: String = JSON.stringify(Carreira.exportar())
	var copia: Dictionary = JSON.parse_string(antes)
	Carreira.novo_jogo()
	igual(Carreira.pontos, 100, "zerou")
	Carreira.importar(copia)
	igual(JSON.stringify(Carreira.exportar()), antes, "volta igual")
	igual(typeof(Carreira.detido_ate), TYPE_INT, "inteiro continua inteiro")


func teste_ficha_e_texto() -> void:
	await _partida()
	igual(Carreira.reais(1234.5), "R$ 1.234,50", "dinheiro")
	igual(Carreira.reais(12.0), "R$ 12", "redondo")
	igual(Carreira.reais(1250000.0), "R$ 1.250.000", "milhar")
	_ocorrencia(80.0, 1)
	Carreira.punir("leve", "Teste")
	var aba: Control = load("res://carreira/aba_carreira.gd").new()
	add_child(aba)
	await quadros(2)
	conferir(aba.get_child_count() > 8, "ficha montada")
	aba.queue_free()


func teste_comando() -> void:
	await _partida()
	Carreira.mudar_exposicao("centro", 60.0)
	_responder(["Pedir proteção"])
	await Carreira.abrir_comando()
	conferir(Carreira.rua.protecao_ate > Relogio.minutos, "proteção pelo comando")
