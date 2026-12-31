extends "res://testes/carreira_base.gd"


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
	igual(loja.conta, 11.0, "conta aberta")
	await loja._comer("mesa_1")
	conferir(Vida.fome > 60.0, "matou a fome")
	await loja._pagar()
	igual(loja.conta, 0.0, "pagou")
	igual(Vida.dinheiro, 89.0, "dinheiro certo")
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
	igual(loja.divida, 8.0, "ficou devendo")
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
	igual(bar._sentados.size(), bar.mesa.size(), "amigos sentados")
	conferir(Populacao.perto(bar.marcador("atendente").global_position, 1.0).size() == 1, "Tonhão atrás do balcão")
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
