extends "res://testes/combate_base.gd"
## Refém, volta de 10 minutos, luta no mundo e pronto-socorro.


func teste_refem_negociado() -> void:
	await _na_rua()
	Vida.atributos.comunicacao = 90.0
	var p: Array = await _montar_refem()
	var saida := {}
	var tarefa := func() -> void: saida.merge(await Combate.cena_refem(p[0], p[1], {"calma": 40.0}), true)
	tarefa.call()
	await quadros(30)
	conferir(Combate.eh_refem(p[1]) and Combate.avaliar_forca(p[0]).legitimo, "agressão atual contra o refém")
	for i in 14:
		if not saida.is_empty():
			break
		var ops: Array = Combate._cena._opcoes()
		var quer := "soltar" if Combate._cena.calma >= 60.0 else "ouvir"
		for o in ops.size():
			if ops[o].id == quer or (ops[o].id == "nome" and quer == "ouvir"):
				Interface.respostas_teste.append(o)
				break
		await Combate.negociar()
		await quadros(80)
	igual(saida.get("resultado", ""), "rendido", "conversa resolve")
	conferir(saida.get("negociou", false), "registrou a negociação")
	igual(p[0].estado, "rendido", "sequestrador entregue")


func teste_atirar_no_refem_volta_dez_minutos() -> void:
	await _na_rua()
	var p: Array = await _montar_refem()
	await quadros(3)
	for i in 9:
		Relogio.avancar(3)
		await quadros(3)
	var agora: int = Relogio.minutos
	var saida := {}
	var tarefa := func() -> void: saida.merge(await Combate.cena_refem(p[0], p[1], {}), true)
	tarefa.call()
	Combate.sacar("pistola")
	await quadros(40)
	Interface.respostas_teste.append(0)
	var antes: int = Jogo.jogador.get_instance_id()
	await _tiro_certo(p[1], 1.0)
	conferir(await ate(func() -> bool: return Jogo.jogador != null and Jogo.jogador.get_instance_id() != antes and Jogo.controle_livre(), 6.0), "partida remontada")
	var voltou: int = agora - Relogio.minutos
	conferir(voltou >= 8 and voltou <= 14, "voltou uns 10 minutos (%d)" % voltou)
	igual(saida.get("resultado", ""), "cancelado", "a cena velha se encerra")
	igual(Jogo.estado, Jogo.Estado.JOGANDO, "segue jogando")
	igual(Combate.municao.pistola[0], 16, "munição de antes")


func teste_tiro_no_sequestrador() -> void:
	await _na_rua()
	var p: Array = await _montar_refem()
	var saida := {}
	var tarefa := func() -> void: saida.merge(await Combate.cena_refem(p[0], p[1], {"calma": 70.0}), true)
	tarefa.call()
	await quadros(20)
	# Pelo lado, com a linha limpa.
	Jogo.jogador.teleportar(Transform3D(Basis.IDENTITY, LUGAR + Vector3(0, 0.2, -4)))
	Combate.sacar("pistola")
	await quadros(40)
	p[0].levar_dano(80.0, "tiro", Jogo.jogador)
	conferir(await ate(func() -> bool: return not saida.is_empty(), 3.0), "cena terminou")
	igual(saida.get("resultado", ""), "alvejado", "autor atingido, vivo")
	conferir(p[1].saude > 99.0, "refém ileso")


func teste_luta_no_mundo() -> void:
	await _na_rua()
	Vida.atributos.forca = 90.0
	Vida.atributos.defesa_pessoal = 90.0
	Vida.faixas.jiu_jitsu = 5
	Combate.luta_automatica = 1.0
	var n: Node3D = await _pessoa("suspeito", LUGAR + Vector3(0, 0, -5), {"temperamento": "assustado"})
	var r: String = await Combate.lutar(n)
	conferir(r in ["venceu", "fugiu"], "preta não perde do assustado: " + r)
	conferir(not Combate.em_luta() and Jogo.controle_livre(), "controle devolvido")
	igual(Combate.ultima_luta.get("excesso", -1), 0, "sem excesso")
	await quadros(3)
	if r == "venceu":
		igual(n.estado, "rendido", "imobilizado fica entregue")


## Fala longa quebra em várias linhas: o painel sobe e as barras de fôlego continuam à vista.
func teste_fala_nao_cobre_o_painel_da_luta() -> void:
	await _na_rua()
	var n: Node3D = await _pessoa("suspeito", LUGAR + Vector3(0, 0, -1.4), {"temperamento": "agressivo"})
	Combate.lutar(n)
	conferir(await ate(func() -> bool: return Combate._hud_luta.visible, 3.0), "painel na tela")
	for quem: String in ["Antônio", "Marta", "SD LIMA"]:
		Interface.legenda(quem, "Não chega perto, fica aí mesmo onde você está! ".repeat(4), 6.0)
	await quadros(10)
	var painel: Rect2 = Combate._hud_luta.get_global_rect()
	var topo: float = Combate._hud_luta.get_viewport_rect().size.y - Interface.altura_das_falas()
	conferir(Interface.altura_das_falas() > 216.0, "as falas passaram da altura de sempre: %.0f" % Interface.altura_das_falas())
	conferir(painel.end.y <= topo, "o painel termina em %.0f e as falas começam em %.0f" % [painel.end.y, topo])
	conferir(painel.position.y >= 0.0, "o painel inteiro cabe na tela")


func teste_partida_nova_no_meio_da_luta() -> void:
	await _na_rua()
	var n: Node3D = await _pessoa("suspeito", LUGAR + Vector3(0, 0, -1.4), {"temperamento": "agressivo"})
	Combate.lutar(n)
	await quadros(60)
	conferir(Combate.em_luta(), "a luta começou")
	await iniciar_partida()
	await quadros(60)
	conferir(not Combate.em_luta() and Jogo.controle_livre(), "a partida nova começa sem luta e com o controle solto")


func teste_pronto_socorro() -> void:
	await _na_rua()
	Vida.dinheiro = 200.0
	var caiu := []
	var f := func(m: String) -> void: caiu.append(m)
	Eventos.jogador_caiu.connect(f)
	var hora: int = Relogio.minutos
	Combate.ferir_jogador(500.0, "tiro", null)
	conferir(await ate(func() -> bool: return Mundo.interior_atual == "hospital" and Jogo.controle_livre(), 8.0), "acordou no hospital")
	Eventos.jogador_caiu.disconnect(f)
	igual(caiu.size(), 1, "avisou uma vez")
	conferir(Relogio.minutos - hora >= 14 * 60, "passou o tempo de internação")
	conferir(Vida.saude >= 50.0 and Jogo.estado == Jogo.Estado.JOGANDO, "vivo")
	conferir(Vida.dinheiro < 200.0, "pagou os remédios")
