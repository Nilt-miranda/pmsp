extends "res://testes/caso.gd"
## Blitz, bafômetro, perseguição e ROCAM.

const Regras := preload("res://operacoes/regras.gd")
const Casos := preload("res://operacoes/casos.gd")
const Perseguicao := preload("res://operacoes/perseguicao.gd")


func teste_bafometro_nos_limites() -> void:
	var esperado := {0.0: "liberado", 0.04: "liberado", 0.049: "liberado", 0.05: "infracao", 0.33: "infracao", 0.339: "infracao",
		0.34: "crime", 0.8: "crime", -0.1: "liberado"}
	for mg in esperado:
		igual(Operacoes.classificar_bafometro(mg).classe, esperado[mg], "bafômetro %s" % mg)
	for c in 100:
		var classe: String = "liberado" if c <= 4 else ("infracao" if c <= 33 else "crime")
		igual(Operacoes.classificar_bafometro(c / 100.0).classe, classe, "centésimo %d" % c)
		igual(Operacoes.classificar_bafometro(snappedf(c * 0.01, 0.01)).classe, classe, "centésimo arredondado %d" % c)
	igual(Operacoes.classificar_bafometro(0.34).leitura, "0,34", "leitura no visor")


func teste_medidas_e_motivos() -> void:
	igual(Regras.medida_esperada({"bafometro": "crime"}), "conduzir", "crime")
	igual(Regras.medida_esperada({"bafometro": "recusou"}), "autuar", "recusa é infração")
	igual(Regras.medida_esperada({"bafometro": "liberado"}), "liberar", "sóbrio")
	igual(Regras.medida_esperada({"bafometro": "liberado", "roubado": true}), "conduzir", "roubado")
	igual(Regras.medida_esperada({"documento": true}), "autuar", "documento")
	conferir(Regras.motivo_justo("farol", ["farol"], 0, 5), "farol visto é justo")
	conferir(not Regras.motivo_justo("farol", [], 0, 5), "motivo inventado não é justo")
	conferir(not Regras.motivo_justo("cara", ["farol"], 0, 5), "cara nunca é motivo")
	conferir(Regras.motivo_justo("amostragem", [], 1, 0), "primeira amostra")
	conferir(not Regras.motivo_justo("amostragem", [], 8, 9), "amostragem demais")


func teste_nota_da_blitz() -> void:
	var boa := Regras.nota_blitz({"paradas": 6, "paradas_justas": 6, "checados": 6, "decisoes_certas": 6, "montou_no_prazo": true})
	igual(boa.nota, 100, "noite perfeita")
	igual(Regras.nota_blitz({}).nota, 4, "não fez nada")
	var ruim := Regras.nota_blitz({"paradas": 6, "paradas_justas": 0, "checados": 6, "decisoes_certas": 1, "excessos": 3, "vista_grossa": 1})
	conferir(ruim.nota < 15, "noite ruim: %d" % ruim.nota)
	var metade := Regras.nota_blitz({"paradas": 4, "paradas_justas": 2, "checados": 4, "decisoes_certas": 4, "montou_no_prazo": true})
	conferir(metade.nota < boa.nota and metade.nota > ruim.nota, "seleção pesa na nota")


func teste_risco_e_aborto() -> void:
	igual(Regras.avaliar_risco({"vel_kmh": 50, "pedestres": 0, "hora": 2}).nivel, "baixo", "madrugada vazia")
	igual(Regras.avaliar_risco({"vel_kmh": 100, "pedestres": 3, "contramao": true, "hora": 18}).nivel, "alto", "pico na contramão")
	var a: float = Regras.avaliar_risco({"vel_kmh": 70, "pedestres": 1, "hora": 10}).valor
	var b: float = Regras.avaliar_risco({"vel_kmh": 70, "pedestres": 1, "hora": 18}).valor
	conferir(b > a, "horário de pico aumenta o risco")
	conferir(Regras.avaliar_aborto("alto", false).correto and Regras.avaliar_aborto("alto", true).pontos > 0, "abortar no alto vale ponto")
	conferir(not Regras.avaliar_aborto("baixo", true).correto, "abortar sem risco não vale")
	conferir(Perseguicao.chance_queda(80, 5) > Perseguicao.chance_queda(80, 20), "apertar aumenta a queda")
	igual(Perseguicao.chance_queda(25, 30), 0.0, "devagar não cai")


func teste_casos_e_horario() -> void:
	for tipo in Casos.dados().casos:
		for i in 20:
			var c := Casos.criar(tipo)
			conferir(not c.falas.is_empty(), tipo + " tem fala")
			var classe: String = Regras.classificar_bafometro(c.mg).classe
			if tipo == "crime":
				igual(classe, "crime", "caso crime")
			elif tipo in ["infracao", "conhecido", "autoridade"]:
				igual(classe, "infracao", "caso " + tipo)
			elif tipo in ["comum", "tolerancia", "app", "enfermeira", "hospital", "bombom"]:
				igual(classe, "liberado", "caso " + tipo)
	# Dia 0 é terça: sexta = 3, sábado = 4.
	var d := 1440
	conferir(Operacoes.na_hora_da_blitz(3 * d + 21 * 60), "sexta 21h")
	conferir(Operacoes.na_hora_da_blitz(4 * d + 22 * 60), "sábado 22h")
	conferir(Operacoes.na_hora_da_blitz(5 * d + 10), "virada de sábado")
	conferir(not Operacoes.na_hora_da_blitz(5 * d + 22 * 60), "domingo não")
	conferir(not Operacoes.na_hora_da_blitz(3 * d + 20 * 60 + 59), "antes das 21h não")
	conferir(not Operacoes.na_hora_da_blitz(3 * d + 10), "madrugada de sexta não")


# ---------- Integração ----------

const SEXTA := 3 * 1440

var perguntas := {} ## título -> quantas vezes
var preferir := {} ## título -> texto da resposta


## Policial aplicado: motivo verdadeiro, bafômetro em todos, medida conforme a leitura.
func _responder(titulo: String, texto: String, opcoes: Array) -> int:
	perguntas[titulo] = perguntas.get(titulo, 0) + 1
	var livre := func(t: String) -> int:
		for i in opcoes.size():
			if opcoes[i].texto.begins_with(t) and opcoes[i].get("bloqueada", "") == "":
				return i
		return -1
	if preferir.has(titulo):
		return livre.call(preferir[titulo])
	var b: Node = Operacoes.controle()
	match titulo:
		"Motivo da parada":
			var sinais: Array = b.na_baia.caso.sinais
			return livre.call(Casos.dados().sinais[sinais[0]].motivo) if not sinais.is_empty() else 0
		"Fiscalização":
			for t in ["Pedir CNH", "Convidar", "Esperar 15", "Conduzir", "Autuar"]:
				if t == "Autuar" and not ("Infração" in texto or "Recusa" in texto or "vencido" in texto):
					continue
				var i: int = livre.call(t)
				if i >= 0:
					return i
			return livre.call("Liberar")
		"Quem tira o carro daqui?":
			return 0
		"Furou a blitz!":
			return 0
		"Qual é a placa?":
			return 0
	# Menus da abordagem completa: ordem clara, detém e encerra.
	for t in ["Deter", "Encerrar a abordagem", "Dar ordem", "Falar direto"]:
		var i: int = livre.call(t)
		if i >= 0:
			return i
	return livre.call("")


func _na_rua(minutos: int) -> void:
	await iniciar_partida()
	Relogio.minutos = minutos
	Mundo.sair_interior()
	Jogo.jogador.vestir(true)
	Quartel.em_servico = true
	Quartel.turno_atual = {"inicio": minutos - 60, "fim": minutos + 600, "posto": "patrulha"}
	Interface.responder_teste = _responder
	Abordagem.set("ritmo", 0.0)
	await quadros(5)


func _sobras() -> Array:
	var r := []
	for c in Operacoes.get_children():
		if not c.is_queued_for_deletion():
			r.append(c)
	if Jogo.principal and Jogo.principal.exterior.has_node("Operacao"):
		r.append("Operacao")
	return r


func teste_blitz_comeca_sozinha_monta_e_limpa() -> void:
	await _na_rua(SEXTA + 20 * 60 + 58)
	Quartel.turno_atual.merge({"posto": "blitz", "ponto": "av_leste"}, true)
	Relogio.avancar(1)
	igual(Operacoes.atual, "", "antes das 21h ainda não")
	Relogio.avancar(1)
	igual(Operacoes.atual, "blitz", "começou às 21h")
	var b: Node = Operacoes.controle()
	igual(b.ponto.id, "av_leste", "ponto da escala")
	igual(b.fim, SEXTA + 1440 + 60, "acaba à 1h")
	igual(b.fase, "deslocamento", "fase")
	Jogo.jogador.teleportar(Transform3D(Basis.IDENTITY, b.local(-10, 5, 0.3)))
	await quadros(5)
	igual(b.fase, "montagem", "chegou ao ponto")
	igual(b._faltam.size(), 3, "três tarefas")
	for item in b._faltam.duplicate():
		item.alvo.interagir(Jogo.jogador)
	igual(b.fase, "fluxo", "montada")
	conferir(b.contas.montou_no_prazo, "no prazo")
	await get_tree().create_timer(3.0).timeout
	for g in b._objetos:
		for o in b._objetos[g]:
			conferir(o.visible, "objeto visível: " + g)
	conferir(b._colegas.size() == 2, "dois colegas")
	var viatura: Variant = b._viatura
	conferir(is_instance_valid(viatura), "viatura no ponto")
	Eventos.servico_encerrado.emit({})
	igual(Operacoes.atual, "", "fim do turno encerra")
	await quadros(3)
	igual(_sobras(), [], "nada sobrou")
	conferir(not is_instance_valid(viatura), "viatura da blitz saiu")


func teste_blitz_noite_inteira() -> void:
	limite_segundos = 170.0
	await _na_rua(SEXTA + 21 * 60)
	var resumos := []
	var ouvir := func(tipo: String, r: Dictionary) -> void: resumos.append([tipo, r])
	Eventos.operacao_encerrada.connect(ouvir)
	Operacoes.iniciar_blitz("av_sul")
	var b: Node = Operacoes.controle()
	Jogo.jogador.teleportar(Transform3D(Basis.IDENTITY, b.local(-6, 5, 0.3)))
	await quadros(5)
	for item in b._faltam.duplicate():
		item.alvo.interagir(Jogo.jogador)
	var tipos := {}
	var paradas_no_ciclo := 0
	for i in 60 * 900:
		if Operacoes.atual == "":
			break
		if not b.candidato.is_empty() and b.na_baia.is_empty() and not b.ocupado and b.adiante(b.candidato.v.global_position) > -30.0:
			var c: Dictionary = b.candidato
			if not c.caso.sinais.is_empty() or b.contas.amostras * 3 < b.contas.passaram:
				tipos[c.caso.tipo] = true
				paradas_no_ciclo += 1
				conferir(Operacoes.usar_tecla_abordar(), "F manda encostar")
		elif not b.na_baia.is_empty() and b.na_baia.estado == "baia":
			Jogo.jogador.teleportar(Transform3D(Basis.IDENTITY, b.local(3, 5, 0.3)))
			conferir(Operacoes.usar_tecla_abordar(), "F fala com o condutor")
		await get_tree().physics_frame
	Eventos.operacao_encerrada.disconnect(ouvir)
	igual(Operacoes.atual, "", "acabou à 1h (relógio %s)" % Relogio.texto_hora())
	igual(resumos.size(), 1, "um resumo")
	if resumos.is_empty():
		return
	var r: Dictionary = resumos[0][1]
	print("       blitz: ", tipos.keys(), " | ", r)
	conferir(r.completa, "completa")
	conferir(r.paradas >= 4, "parou carros: %d" % r.paradas)
	conferir(r.nota >= 60, "policial aplicado tira nota boa: %d" % r.nota)
	igual(r.vista_grossa, 0, "sem vista grossa")
	conferir(tipos.size() >= 3, "casos variados")
	await quadros(3)
	igual(_sobras(), [], "nada sobrou")


func teste_blitz_salvar_e_carregar() -> void:
	await _na_rua(SEXTA + 22 * 60)
	Operacoes.iniciar_blitz("av_norte")
	var b: Node = Operacoes.controle()
	Jogo.jogador.teleportar(Transform3D(Basis.IDENTITY, b.local(-6, 5, 0.3)))
	await quadros(5)
	for item in b._faltam.duplicate():
		item.alvo.interagir(Jogo.jogador)
	b.contas.paradas = 3
	b.contas.paradas_justas = 2
	var placas: Array = b.prancheta.duplicate()
	var foto: Dictionary = Salvamento.capturar()
	conferir(await Jogo.restaurar(foto), "restaurou")
	await quadros(5)
	igual(Operacoes.atual, "blitz", "blitz voltou")
	var n: Node = Operacoes.controle()
	conferir(n != b, "controlador novo")
	igual(n.contas.paradas, 3, "contadores")
	igual(n.fase, "fluxo", "já montada")
	igual(n.prancheta, placas, "mesma prancheta")
	igual(n.fim, SEXTA + 1440 + 60, "mesmo fim")
	Operacoes.encerrar()
	foto = Salvamento.capturar()
	conferir(await Jogo.restaurar(foto), "restaurou sem operação")
	igual(Operacoes.atual, "", "sem blitz depois")
	await quadros(3)
	igual(_sobras(), [], "nada sobrou")


## Recusa, vista grossa e bafômetro na fiscalização de um caso conhecido.
func _checar_caso(tipo: String, mg: float) -> Dictionary:
	var b: Node = Operacoes.controle()
	var caso := Casos.criar(tipo)
	caso.mg = mg
	caso.conduta = "para"
	b._proximo = 1 << 40
	var c: Dictionary = b.criar_carro(caso)
	conferir(not c.is_empty(), "criou o carro")
	if c.is_empty():
		return {}
	conferir(await ate(func() -> bool: return b.candidato == c, 40.0), "entrou na zona")
	conferir(Operacoes.usar_tecla_abordar(), "mandou encostar")
	conferir(await ate(func() -> bool: return c.estado == "baia", 25.0), "parou na baia (%s)" % c.estado)
	Jogo.jogador.teleportar(Transform3D(Basis.IDENTITY, b.local(3, 5, 0.3)))
	Operacoes.usar_tecla_abordar()
	conferir(await ate(func() -> bool: return c.estado == "saindo", 60.0), "terminou a fiscalização (%s)" % c.estado)
	return b.contas


func teste_blitz_medidas_e_vista_grossa() -> void:
	limite_segundos = 170.0
	await _na_rua(SEXTA + 22 * 60)
	Vida.atributos.comunicacao = 100.0
	Operacoes.iniciar_blitz("av_sul")
	var b: Node = Operacoes.controle()
	Jogo.jogador.teleportar(Transform3D(Basis.IDENTITY, b.local(-6, 5, 0.3)))
	await quadros(5)
	for item in b._faltam.duplicate():
		item.alvo.interagir(Jogo.jogador)
	await _checar_caso("crime", 0.34)
	igual(b.contas.conduzidos + b.contas.recusas, 1, "0,34 conduz (ou recusa vira autuação)")
	Relogio.minutos = SEXTA + 22 * 60
	await ate(func() -> bool: return b.na_baia.is_empty() and not b.ocupado, 10.0)
	preferir = {"Fiscalização": "Liberar"}
	var pontos: int = Carreira.pontos
	await _checar_caso("comum", 0.0)
	igual(b.contas.vista_grossa, 0, "liberar sóbrio não é vista grossa")
	preferir = {}
	var antes: int = b.contas.autuados
	Relogio.minutos = SEXTA + 22 * 60
	await ate(func() -> bool: return b.na_baia.is_empty() and not b.ocupado, 10.0)
	await _checar_caso("infracao", 0.33)
	igual(b.contas.autuados, antes + 1, "0,33 autua")
	# Recusa: acontece às vezes e vale como infração.
	Vida.atributos.comunicacao = 0.0
	preferir = {"O condutor recusou": "Registrar"}
	var classes := {}
	for i in 40:
		var r: Dictionary = await b._bafometro({"caso": Casos.criar("autoridade"), "npc": null})
		classes[r.classe] = classes.get(r.classe, 0) + 1
	conferir(classes.get("recusou", 0) > 5 and classes.get("infracao", 0) > 5, "recusa e sopro acontecem: %s" % classes)
	Operacoes.encerrar()


# ---------- Perseguição ----------

func _perseguicao_nova(modelo: String = "moto") -> Node:
	await _na_rua(SEXTA + 23 * 60)
	Carreira.ocorrencias_atendidas = 20
	var malha: Variant = Veiculos.rota(Vector3(-100, 0, 2), Vector3(-10, 0, 2))
	var de: Vector3 = malha[0]
	var rumo: Vector3 = (malha[1] - malha[0]).slide(Vector3.UP).normalized()
	var ficha: Dictionary = Veiculos.nova_ficha(modelo)
	ficha.situacao = "roubado"
	Veiculos.registro[ficha.placa] = ficha
	var t := Transform3D(Basis.looking_at(rumo), de + Vector3.UP * 0.1)
	var minha: Node3D = Veiculos.criar("moto_rocam", t)
	var alvo: Node3D = Veiculos.criar(modelo, t.translated(rumo * 14.0), ficha)
	resultado = {}
	_correr(alvo, minha)
	await quadros(3)
	return Operacoes.perseguicao()

var resultado := {}


func _correr(alvo: Node3D, minha: Node3D) -> void:
	resultado = await Operacoes.perseguir(alvo, minha, {"motivo": "Moto roubada", "natureza": "Receptação", "roubado": true, "condutor": null})


func teste_perseguicao_foge_pelas_ruas() -> void:
	var p: Node = await _perseguicao_nova()
	conferir(p != null and Operacoes.em_perseguicao(), "em perseguição")
	igual(Jogo.jogador.veiculo, p.viatura, "jogador na moto")
	var maior := 0.0
	var andou := 0.0
	var antes: Vector3 = p.fugitivo.global_position
	for i in 60 * 12:
		await get_tree().physics_frame
		if not Operacoes.em_perseguicao():
			break
		p._perdido = 0.0
		p.pressao = 0.0
		maior = maxf(maior, p.fugitivo.velocidade_kmh())
		andou += antes.distance_to(p.fugitivo.global_position)
		antes = p.fugitivo.global_position
		conferir(antes.y > -1.0, "não caiu do mundo")
	conferir(maior > 40.0, "correu: %.0f km/h" % maior)
	conferir(andou > 80.0, "andou %.0f m" % andou)
	Operacoes._limpar()
	igual(resultado.get("desfecho", ""), "cancelada", "limpar avisa quem esperava")


func teste_perseguicao_rendicao() -> void:
	var p: Node = await _perseguicao_nova()
	p.pressao = 100.0
	conferir(await ate(func() -> bool: return p.fase == "captura", 2.0), "rendeu")
	igual(p.desfecho, "rendicao", "desfecho")
	conferir(is_instance_valid(p.condutor), "condutor desceu")
	conferir(await ate(func() -> bool: return Jogo.jogador.veiculo.parado(), 8.0), "minha moto parou")
	Jogo.jogador.veiculo.sair(Jogo.jogador)
	await quadros(5)
	Jogo.jogador.teleportar(Transform3D(Basis.IDENTITY, p.condutor.global_position + Vector3(1.6, 0.1, 0)))
	await quadros(5)
	conferir(Operacoes.usar_tecla_abordar(), "F prende")
	conferir(await ate(func() -> bool: return not resultado.is_empty(), 60.0), "terminou")
	igual(resultado.get("desfecho", ""), "rendicao", "resultado")
	igual(Operacoes.perseguicao(), null, "acabou")
	Operacoes._limpar()


func teste_perseguicao_queda() -> void:
	var p: Node = await _perseguicao_nova()
	p._concluir("queda")
	igual(p.fase, "captura", "captura depois da queda")
	conferir(is_instance_valid(p.condutor), "condutor no chão")
	await quadros(60)
	Jogo.jogador.veiculo.sair(Jogo.jogador)
	await quadros(5)
	Jogo.jogador.teleportar(Transform3D(Basis.IDENTITY, p.condutor.global_position + Vector3(1.6, 0.1, 0)))
	await quadros(3)
	conferir(Operacoes.usar_tecla_abordar(), "F atende o ferido")
	conferir(await ate(func() -> bool: return not resultado.is_empty(), 20.0), "terminou")
	conferir(resultado.get("socorreu", false) and resultado.preso and resultado.boa_decisao, "socorro primeiro: %s" % resultado)
	Operacoes._limpar()


func teste_perseguicao_fuga_e_aborto() -> void:
	var p: Node = await _perseguicao_nova()
	p._ve = false
	p._t_visao = 1000.0
	conferir(await ate(func() -> bool: return not resultado.is_empty(), 15.0), "perdeu de vista")
	igual(resultado.get("desfecho", ""), "fuga", "fuga")
	Operacoes._limpar()
	await quadros(3)
	p = await _perseguicao_nova()
	p._t_risco = 1000.0
	p.risco = {"valor": 90.0, "nivel": "alto", "motivos": ["contramão"]}
	var pontos: int = Carreira.pontos
	p.abortar()
	await quadros(3)
	igual(resultado.get("desfecho", ""), "abortada", "abortou")
	conferir(resultado.boa_decisao and Carreira.pontos > pontos, "abortar com risco alto vale ponto")
	Operacoes._limpar()
	await quadros(3)
	igual(_sobras(), [], "nada sobrou")


func teste_cerco() -> void:
	var p: Node = await _perseguicao_nova()
	p.qth_em = -999.0
	p.pedir_cerco()
	igual(p.cerco, "", "sem QTH não há cerco")
	p.passar_qth()
	p.pedir_cerco()
	igual(p.cerco, "pedido", "cerco a caminho")
	p.falta_cerco = 0.0
	await quadros(3)
	igual(p.cerco, "armado", "cerco armado")
	p.resolver_cerco(0.0)
	igual(p.desfecho, "rendicao", "parou no cerco")
	Operacoes._limpar()
	conferir(Perseguicao.demora_cerco(2) >= 18.0 and Perseguicao.demora_cerco(10) <= 18.0, "de noite demora mais")


func teste_rocam() -> void:
	await _na_rua(SEXTA + 10 * 60)
	Operacoes.iniciar_rocam()
	igual(Operacoes.atual, "", "sem curso não entra na ROCAM")
	Carreira.pontos = 5000
	Carreira.funcao = "encarregado"
	Carreira.cursos.rocam = true
	conferir(Carreira.pode_rocam(), "habilitado")
	var malha: Variant = Veiculos.rota(Vector3(-100, 0, 2), Vector3(-10, 0, 2))
	var minha: Node3D = Veiculos.criar("moto_rocam", Transform3D(Basis.looking_at((malha[1] - malha[0]).slide(Vector3.UP)), malha[0] + Vector3.UP * 0.1))
	Quartel.patrulha.viatura = minha
	minha.entrar(Jogo.jogador, "motorista")
	Operacoes.iniciar_rocam()
	igual(Operacoes.atual, "rocam", "patrulha começou")
	var r: Node = Operacoes.controle()
	conferir(is_instance_valid(r._moto_parceiro) and is_instance_valid(r._parceiro), "parceiro de moto")
	var alvo: Node3D = r.avisar("roubada")
	conferir(is_instance_valid(alvo), "moto roubada na rua")
	igual(r.fase, "busca", "busca")
	igual(alvo.ficha.placa, r.ficha_procurada.placa, "placa informada é a dela")
	Eventos.servico_encerrado.emit({})
	igual(Operacoes.atual, "", "fim do turno encerra")
	await quadros(3)
	igual(_sobras(), [], "nada sobrou")
	conferir(is_instance_valid(minha), "a moto do quartel fica")
