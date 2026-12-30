extends "res://testes/caso.gd"
## Combate: julgamento do tiro, armas na mão, luta em massa, refém, retorno no tempo e pronto-socorro.

const Forca := preload("res://combate/forca.gd")
const Regras := preload("res://combate/luta_regras.gd")

const LUGAR := Vector3(0, 0, -60)


func _exit_tree() -> void:
	Combate.luta_automatica = -1.0
	Ocorrencias.ativa = {}
	for a in ["atirar", "mirar", "interagir", "pular"]:
		Input.action_release(a)


## Policial fardado, armado e descansado no meio da avenida, virado para o norte.
func _na_rua() -> Node3D:
	await iniciar_partida()
	Mundo.sair_interior()
	await quadros(5)
	var j := Jogo.jogador
	j.teleportar(Transform3D(Basis.IDENTITY, LUGAR + Vector3.UP * 0.2))
	j.vestir(true)
	Vida.energia = 100.0
	Vida.estresse = 0.0
	Combate.receber_arma("pistola", 16, 32)
	await quadros(20)
	return j


func _pessoa(papel: String, onde: Vector3, extra := {}) -> Node3D:
	var f := {"papel": papel, "idade": 30, "temperamento": "calmo", "armado": "", "embriaguez": 0.0, "procurado": false}
	f.merge(extra, true)
	var n := Populacao.criar(f, onde + Vector3.UP * 0.1, "teste")
	await quadros(3)
	return n


func _mirar_em(npc: Node3D, altura := 1.2) -> void:
	Jogo.jogador.virar_para(npc.global_position + Vector3.UP * altura)
	await quadros(3)


## Tira a sorte da conta: só importa o que o tiro faz quando acerta.
func _tiro_certo(npc: Node3D, altura := 1.2) -> Dictionary:
	for i in 12:
		await _mirar_em(npc, altura)
		Combate._abertura = 0.0
		Input.action_press("mirar")
		await quadros(16)
		Jogo.jogador.virar_para(npc.global_position + Vector3.UP * altura)
		await quadros(2)
		var r := Combate.atirar()
		if r.get("acertou", "nada") != "nada":
			Input.action_release("mirar")
			return r
	Input.action_release("mirar")
	return {}


# --- Avaliação ---------------------------------------------------------------

func teste_avaliacao_cada_caso() -> void:
	var casos := [
		["arma apontada para o policial", {"arma": "revolver", "ameaca": "jogador", "ameaca_ha": 0.0}, "legitimo"],
		["arma no refém", {"arma": "pistola", "ameaca": "refem", "ameaca_ha": 0.1, "dist": 0.4}, "legitimo"],
		["largou há meio segundo", {"arma": "pistola", "ameaca": "terceiro", "ameaca_ha": 0.5, "rendido": true}, "legitimo"],
		["rendido há 3 s", {"arma": "", "ameaca": "jogador", "ameaca_ha": 3.0, "rendido": true}, "indevido"],
		["algemado", {"arma": "", "algemado": true}, "indevido"],
		["caído", {"arma": "revolver", "ameaca": "jogador", "ameaca_ha": 0.2, "caido": true}, "indevido"],
		["foge armado sem apontar", {"arma": "pistola", "fugindo": true, "verbalizou": true}, "dubio"],
		["arma na mão, mandou largar", {"arma": "pistola", "verbalizou": true, "dist": 10.0}, "legitimo"],
		["arma na mão, não mandou largar", {"arma": "pistola", "dist": 10.0}, "dubio"],
		["faca a 3 m", {"arma": "faca", "ameaca": "jogador", "ameaca_ha": 0.0, "dist": 3.0}, "legitimo"],
		["faca a 15 m", {"arma": "faca", "ameaca": "jogador", "ameaca_ha": 0.0, "dist": 15.0}, "dubio"],
		["foge com faca", {"arma": "faca", "fugindo": true}, "indevido"],
		["soco", {"arma": "", "ameaca": "jogador", "ameaca_ha": 0.0}, "indevido"],
		["apanhando muito", {"arma": "", "ameaca": "jogador", "ameaca_ha": 0.0, "ferido": true}, "dubio"],
		["foge desarmado", {"arma": "", "fugindo": true, "verbalizou": true}, "indevido"],
		["pedestre", {}, "indevido"]]
	for c: Array in casos:
		var r := Forca.avaliar(c[1])
		igual(r.classe, c[2], c[0])
		conferir(r.motivo != "" and r.legitimo == (c[2] == "legitimo"), c[0] + ": motivo e campo legitimo")
	conferir(Forca.avaliar({"arma": "pistola", "ameaca": "jogador", "ameaca_ha": 0.0, "terceiro_atras": true}).risco, "terceiro atrás fica anotado")
	igual(Forca.avaliar_desvio({"classe": "legitimo"}).classe, "dubio", "bala perdida em agressão real")
	igual(Forca.avaliar_desvio({}).classe, "indevido", "acertou inocente sem agressão")


# --- Arma --------------------------------------------------------------------

func teste_arma_na_mao() -> void:
	var j: Node3D = await _na_rua()
	igual(Combate.atirar(), {}, "guardada não atira")
	Combate.sacar("fuzil")
	igual(Combate.arma_atual, "", "não saca o que não cautelou")
	Combate.sacar("pistola")
	await quadros(40)
	conferir(j.ponto_mao().get_node_or_null("Arma") != null, "arma presa na mão")
	conferir(not Combate.atirar().is_empty(), "atira")
	igual(Combate.municao.pistola[0], 15, "gastou um cartucho")
	await quadros(20)
	conferir(Combate.recarregar(), "recarrega")
	igual(Combate.atirar(), {}, "não atira recarregando")
	await quadros(130)
	igual(Combate.municao.pistola, [16, 31], "carregador completo")
	Jogo.travar("menu_teste")
	Input.action_press("atirar")
	await quadros(4)
	Jogo.destravar("menu_teste")
	await quadros(4)
	igual(Combate.municao.pistola[0], 16, "o clique que fechou o menu não dispara")
	Input.action_release("atirar")
	await quadros(3)
	Input.action_press("atirar")
	await quadros(3)
	Input.action_release("atirar")
	igual(Combate.municao.pistola[0], 15, "clique novo dispara")
	Combate.guardar()
	await quadros(3)
	igual(Combate.atirar(), {}, "guardou, não atira")
	conferir(j.ponto_mao().get_node_or_null("Arma") == null, "mão vazia")


func teste_dispersao_e_recuo() -> void:
	var j: Node3D = await _na_rua()
	Combate.sacar("pistola")
	await quadros(40)
	var solta := Combate.dispersao()
	Input.action_press("mirar")
	await quadros(5)
	var mirada := Combate.dispersao()
	conferir(mirada < solta * 0.4, "mirar fecha a dispersão (%.3f para %.3f)" % [solta, mirada])
	Vida.estresse = 95.0
	Vida.energia = 10.0
	conferir(Combate.dispersao() > mirada * 1.15, "cansado e estressado erra mais")
	var antes: Vector3 = j.mira().direcao
	Combate.atirar()
	await quadros(2)
	conferir(j.mira().direcao.y > antes.y + 0.005, "a câmera sobe com o recuo")
	await quadros(60)
	conferir(absf(j.mira().direcao.y - antes.y) < 0.012, "e volta")
	Input.action_release("mirar")


# --- Consequências -----------------------------------------------------------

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
	conferir(await Combate.voltar_ao_inicio_do_dia(), "voltou")
	igual(Jogo.estado, Jogo.Estado.JOGANDO, "jogando de novo")
	conferir(absi(Relogio.minutos - manha) <= 1, "hora do começo do dia")
	igual(Mundo.interior_atual, "casa", "em casa")
	conferir(Combate.tem_inicio_do_dia(), "pode voltar de novo")
	conferir(j != Jogo.jogador, "jogador remontado")


func teste_tiro_legitimo_nao_encerra() -> void:
	await _na_rua()
	Ocorrencias.ativa = {"id": 7, "estado": "no_local", "pos": LUGAR, "tipo": "teste"}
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


# --- NPC atira ---------------------------------------------------------------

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


# --- Luta --------------------------------------------------------------------

func _taxa(forca: float, defesa: float, folego: float, faixa: int, colegas: int, acerto: float, temperamento := "folgado") -> Dictionary:
	var c := {"venceu": 0, "perdeu": 0, "fugiu": 0, "trocas": 0}
	for i in 2000:
		var r := Regras.new()
		r.preparar_jogador(forca, defesa, folego, faixa, colegas, 100.0)
		r.preparar_adversario({"temperamento": temperamento, "idade": 28})
		while r.fim == "":
			r.nova_intencao()
			var acao: String = Regras.RESPOSTA[r.intencao] if randf() < acerto else [Regras.GOLPEAR, Regras.BLOQUEAR, Regras.SOLTAR, Regras.NADA].pick_random()
			r.resolver(acao, 0.5)
		c[r.fim] += 1
		c.trocas += r.trocas
	for k in ["venceu", "perdeu", "fugiu"]:
		c[k] = c[k] / 20.0
	c.trocas /= 2000.0
	return c


func teste_luta_em_massa() -> void:
	var niveis := [
		["fraco, exausto", 0.55, 0.55, 0.6, 0, 0], ["fraco, sem treino", 0.7, 0.65, 0.85, 0, 0], ["mediano", 1.0, 1.0, 1.0, 0, 0],
		["mediano, faixa azul", 1.0, 1.0, 1.0, 2, 0], ["treinado, faixa roxa", 1.2, 1.2, 1.15, 3, 0], ["forte, faixa preta", 1.35, 1.35, 1.3, 5, 0],
		["fraco com um colega", 0.7, 0.65, 0.85, 0, 1]]
	var bom := []
	for n: Array in niveis:
		var a := _taxa(n[1], n[2], n[3], n[4], n[5], 0.75)
		var b := _taxa(n[1], n[2], n[3], n[4], n[5], 0.35)
		bom.append(a)
		print("       %-22s bom reflexo: vence %4.1f%% perde %4.1f%% | ruim: vence %4.1f%% perde %4.1f%% | %.1f trocas" % [
			n[0], a.venceu, a.perdeu, b.venceu, b.perdeu, a.trocas])
	conferir(bom[0].perdeu > 65.0, "exausto e fraco perde quase sempre")
	conferir(bom[1].perdeu > 45.0, "fraco e sem treino perde de verdade")
	conferir(bom[2].venceu > 45.0 and bom[2].perdeu > 8.0, "mediano que responde bem costuma vencer")
	conferir(bom[4].venceu > bom[3].venceu and bom[3].venceu > bom[2].venceu, "faixa ajuda")
	conferir(bom[5].venceu > 80.0, "faixa preta domina")
	conferir(bom[6].perdeu < bom[1].perdeu - 15.0, "colega muda a briga")
	conferir(_taxa(1.0, 1.0, 1.0, 0, 0, 0.35).perdeu > 40.0, "mediano que responde mal perde")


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


func teste_excesso_em_rendido() -> void:
	var r := Regras.new()
	r.preparar_jogador(1.0, 1.0, 1.0, 0, 0, 100.0)
	r.preparar_adversario({"temperamento": "assustado"})
	r.intencao = "rendido"
	r.resolver(Regras.GOLPEAR)
	igual(r.excesso, 1, "bater em rendido é excesso")
	r.intencao = "rendido"
	r.resolver(Regras.IMOBILIZAR)
	igual(r.fim, "venceu", "imobilizar encerra")


# --- Refém -------------------------------------------------------------------

func _montar_refem() -> Array:
	var s: Node3D = await _pessoa("suspeito", LUGAR + Vector3(0, 0, -10), {"armado": "revolver", "temperamento": "nervoso"})
	var v: Node3D = await _pessoa("vitima", LUGAR + Vector3(0, 0, -9.4), {"temperamento": "assustado"})
	Ocorrencias.ativa = {"id": 9, "estado": "no_local", "pos": LUGAR, "tipo": "refem"}
	return [s, v]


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


# --- Pronto-socorro e save ----------------------------------------------------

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


func teste_save_nao_cresce_com_a_foto_do_dia() -> void:
	await _na_rua()
	var a := JSON.stringify(Salvamento.capturar()).length()
	Combate.retorno.dia = Combate.retorno.tirar()
	conferir(not Combate.retorno.dia.sistemas.Combate.has("inicio_dia"), "a foto não carrega outra")
	var b := JSON.stringify(Salvamento.capturar()).length()
	conferir(b < a * 2.3, "tamanho estável (%d para %d)" % [a, b])
