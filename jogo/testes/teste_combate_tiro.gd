extends "res://testes/combate_base.gd"
## Tiro em gente: consequência, legítima defesa, rendição, saque à toa e NPC armado.


func teste_matar_civil_encerra_e_volta_ao_dia() -> void:
	var j: Node3D = await _na_rua()
	conferir(Combate.tem_inicio_do_dia(), "há fotografia do começo do dia")
	var manha: int = int(Combate.retorno.dia.sistemas.Relogio.minutos)
	Relogio.avancar(120)
	var motivos := []
	var f := func(m: String) -> void: motivos.append(m)
	Eventos.fim_de_jogo.connect(f)
	var n: Node3D = await _pessoa("civil", LUGAR + Vector3(0, 0, -7))
	Combate.sacar("pistola")
	await quadros(35)
	for i in 6:
		if is_instance_valid(n) and n.estado != "morto":
			await _tiro_certo(n, 1.2 if n.estado != "caido" else 0.3)
	igual(n.estado, "morto", "civil morreu")
	conferir(await ate(func() -> bool: return Jogo.estado == Jogo.Estado.FIM, 5.0), "fim de jogo")
	Eventos.fim_de_jogo.disconnect(f)
	conferir(motivos.size() == 1 and String(motivos[0]).contains("preso"), "a tela explica")
	await Interface.voltar_ao_dia() # o mesmo caminho do botão da tela de fim de jogo
	igual(Jogo.estado, Jogo.Estado.JOGANDO, "jogando de novo")
	conferir(absi(Relogio.minutos - manha) <= 1, "hora do começo do dia")
	igual(Mundo.interior_atual, "casa", "em casa")
	conferir(Combate.tem_inicio_do_dia(), "pode voltar de novo")
	conferir(j != Jogo.jogador, "jogador remontado")


func teste_tiro_legitimo_nao_encerra() -> void:
	await _na_rua()
	Ocorrencias.ativa = _ocorrencia()
	var n: Node3D = await _pessoa("suspeito", LUGAR + Vector3(0, 0, -8), {"armado": "revolver", "temperamento": "agressivo"})
	igual(Combate.avaliar_forca(n).classe, "indevido", "armado escondido não é agressão")
	Combate.sacar("pistola")
	n.agredir(Jogo.jogador)
	await quadros(2)
	conferir(Combate.npc_controlado(n), "o combate assumiu")
	conferir(Combate.avaliar_forca(n).legitimo, "apontou: legítimo")
	var contexto := {}
	var f := func(_n: Node3D, _a: Node, c: Dictionary) -> void: contexto.merge(c, true)
	Eventos.npc_ferido.connect(f)
	Vida.saude = 100.0
	var r := await _tiro_certo(n)
	Eventos.npc_ferido.disconnect(f)
	conferir(r.get("legitimo", false), "registro legítimo: %s" % r.get("motivo", "sem acerto"))
	conferir(contexto.get("legitimo", false), "contexto chega em npc_ferido")
	conferir(Combate.disparos_da_ocorrencia().size() >= 1, "disparos guardados para o BO")
	await quadros(150)
	conferir(Jogo.estado == Jogo.Estado.JOGANDO, "o jogo segue")


func teste_suspeito_se_rende_e_vira_indevido() -> void:
	await _na_rua()
	var n: Node3D = await _pessoa("suspeito", LUGAR + Vector3(0, 0, -8), {"armado": "revolver", "temperamento": "assustado"})
	n.agredir(Jogo.jogador)
	await quadros(3)
	for i in 6:
		Combate.verbalizou(n)
		await quadros(60)
		Vida.saude = 100.0
	conferir(n.estado in ["rendido", "fugindo"], "ordem repetida quebra o assustado: " + n.estado)
	if n.estado == "rendido":
		igual(n.ficha.get("arma_largada", ""), "revolver", "largou a arma")
		await quadros(80)
		igual(Combate.avaliar_forca(n).classe, "indevido", "rendido não se atira")


func teste_saque_sem_motivo() -> void:
	await _na_rua()
	for i in 3:
		await _pessoa("civil", LUGAR + Vector3(2.0 + i, 0, -4))
	var pontos: int = Carreira.pontos
	Combate.sacar("pistola")
	await quadros(60 * 4)
	igual(Carreira.pontos, pontos, "alguns segundos não custam nada")
	await quadros(60 * 3)
	conferir(Carreira.pontos < pontos, "arma na mão à toa custa pontos")
	var depois: int = Carreira.pontos
	await quadros(60 * 7)
	igual(Carreira.pontos, depois, "não cobra toda hora")


func teste_npc_armado_erra_e_acerta() -> void:
	await _na_rua()
	var ferido := [0]
	var tiros := [0]
	var f1 := func(_d: float, _a: Node) -> void: ferido[0] += 1
	var f2 := func(_a: Node, _o: Vector3) -> void: tiros[0] += 1
	Eventos.jogador_ferido.connect(f1)
	Eventos.tiro_disparado.connect(f2)
	for k in 6:
		var n: Node3D = await _pessoa("suspeito", LUGAR + Vector3(0, 0, -12), {"armado": "pistola", "temperamento": "agressivo"})
		n.agredir(Jogo.jogador)
		for i in 10:
			await quadros(60)
			Vida.saude = 100.0
		n.queue_free()
		await quadros(2)
	Eventos.jogador_ferido.disconnect(f1)
	Eventos.tiro_disparado.disconnect(f2)
	print("       NPC a 12 m: %d tiros, %d acertos" % [tiros[0], ferido[0]])
	conferir(tiros[0] >= 12, "atira")
	conferir(ferido[0] >= 1 and ferido[0] < tiros[0] * 0.6, "acerta parte, erra a maioria")


func _na_fila(trecho: String) -> int:
	return Interface._hud._fila.filter(func(a: Dictionary) -> bool: return String(a.texto).contains(trecho)).size()


func teste_atropelar_avisa_na_hora() -> void:
	var j: Node3D = await _na_rua()
	var a: Node3D = await _pessoa("civil", LUGAR + Vector3(3, 0, -4))
	var b: Node3D = await _pessoa("civil", LUGAR + Vector3(-3, 0, -4))
	Interface._hud.limpar()
	a.levar_dano(20.0, "atropelamento", j)
	igual(_na_fila("Você atropelou uma pessoa. Ela está ferida."), 1, "diz o que aconteceu, uma vez")
	igual(_na_fila("que ficou ferida"), 1, "e o que vem depois, uma vez")
	igual(Carreira.disciplina.processos.size(), 1, "uma comunicação")
	b.levar_dano(20.0, "atropelamento", j)
	igual(Combate._atropelados, 2, "duas pessoas")
	a.levar_dano(500.0, "atropelamento", j)
	igual(_na_fila("Você atropelou uma pessoa. Ela morreu."), 1, "a morte é avisada")
	igual(Combate._atropelados, 2, "ferida e depois morta é uma pessoa só")
	conferir(Jogo.estado == Jogo.Estado.JOGANDO, "a partida continua")
