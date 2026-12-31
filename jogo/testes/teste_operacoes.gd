extends "res://testes/base_operacoes.gd"
## Bafômetro, regras da blitz, montagem, fiscalização e save. A noite inteira está em teste_blitz_noite.gd; a perseguição, em teste_perseguicao.gd.

const Regras := preload("res://operacoes/regras.gd")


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
	if is_instance_valid(c.v):
		var falta: float = b.dist_plana(c.v.global_position, b.local(3.0, 2.75))
		conferir(falta < 2.0, "parou no lugar certo: a %.1f m, f=%.1f t=%.1f" % [falta, b.adiante(c.v.global_position), c.t])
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


## Um carro passando já fez o motorista parar antes da baia e a blitz travava: F não alcançava o condutor.
func teste_carro_fechado_termina_de_encostar() -> void:
	await _na_rua(SEXTA + 22 * 60)
	Operacoes.iniciar_blitz("av_sul")
	var b: Node = Operacoes.controle()
	Jogo.jogador.teleportar(Transform3D(Basis.IDENTITY, b.local(-6, 5, 0.3)))
	await quadros(5)
	for item in b._faltam.duplicate():
		item.alvo.interagir(Jogo.jogador)
	b._proximo = 1 << 40
	var c: Dictionary = b.criar_carro(Casos.criar("comum"))
	conferir(await ate(func() -> bool: return b.candidato == c, 40.0), "entrou na zona")
	conferir(Operacoes.usar_tecla_abordar(), "mandou encostar")
	conferir(await ate(func() -> bool: return b.adiante(c.v.global_position) > -5.0, 25.0), "vem para a baia")
	c.v.parar_ia()
	conferir(await ate(func() -> bool: return c.estado == "baia", 20.0), "terminou de encostar (%s)" % c.estado)
	var falta: float = b.dist_plana(c.v.global_position, b.local(3.0, 2.75))
	conferir(falta < 2.6, "chegou à baia: a %.1f m" % falta)
	Jogo.jogador.teleportar(Transform3D(Basis.IDENTITY, b.local(3, 5, 0.3)))
	conferir(Operacoes.usar_tecla_abordar(), "F fala com o condutor")
	conferir(await ate(func() -> bool: return c.estado == "saindo", 60.0), "fiscalizou e liberou")
	Operacoes.encerrar()
