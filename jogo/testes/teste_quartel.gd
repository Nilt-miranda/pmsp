extends "res://testes/quartel_base.gd"
## Escala, faltas, folgas e hora extra.


func teste_60_dias_12x36() -> void:
	_sessenta_dias("12x36", 48)


func teste_60_dias_12x24() -> void:
	_sessenta_dias("12x24", 36)


func teste_60_dias_12x48() -> void:
	_sessenta_dias("12x48", 60)


func teste_60_dias_24x48() -> void:
	_sessenta_dias("24x48", 72)


## Anda os 60 dias minuto a minuto no Relogio, cumprindo os turnos ímpares e faltando aos pares.
func _sessenta_dias(tipo: String, ciclo_h: int) -> void:
	Relogio.reiniciar(5, 30)
	# Só o calendário interessa aqui: com a apuração já aberta e sem afastar, faltar muito não tira da escala.
	Carreira.disciplina.abrir_apuracao("Falta ao serviço", 0.0, false)
	Quartel.mudar_escala(tipo)
	igual(Quartel.proximo_turno().inicio, 420, "primeiro turno dia 1 às 7h")
	var esperados := []
	var i := 420
	while i < 60 * DIA:
		esperados.append(i)
		i += ciclo_h * 60
	var duracao: int = Quartel.ESCALAS[tipo][0] * 60
	var faltas := []
	for k in esperados.size():
		var ini: int = esperados[k]
		var t: Dictionary = Quartel.proximo_turno()
		igual(t.inicio, ini, "%s: turno %d" % [tipo, k])
		igual(t.fim, ini + duracao, "%s: fim do turno %d" % [tipo, k])
		_ate_minuto(ini)
		if k % 2 == 0:
			Quartel.iniciar_servico()
			conferir(Quartel.em_servico, "entrou em serviço")
			_ate_minuto(ini + duracao)
			Quartel.encerrar_servico()
		else:
			faltas.append(ini)
			_ate_minuto(ini + 120)
	igual(_faltas, faltas, "%s: só os turnos perdidos contam falta" % tipo)
	# O calendário mostra os mesmos turnos nos mesmos dias, em todos os meses.
	var vistos := []
	var hoje: Dictionary = Relogio.data()
	for desloc in range(1 - int(hoje.month), 1):
		var m: Dictionary = Quartel.escala.mes(Relogio.minutos, desloc)
		igual(m.dias.size(), [31, 28, 31, 30][m.mes - 1], "dias de " + m.nome)
		for d: Dictionary in m.dias:
			var real := Time.get_datetime_dict_from_unix_time(Relogio.INICIO_UNIX + d.minuto * 60)
			conferir(real.day == d.dia and real.weekday == d.semana, "%s: dia %d no lugar certo" % [m.nome, d.dia])
			for t: Dictionary in d.turnos:
				if t.inicio < 60 * DIA:
					vistos.append(t.inicio)
					igual(t.situacao, "falta" if faltas.has(t.inicio) else "cumprido", "%s: marca do dia %d" % [m.nome, d.dia])
	igual(vistos, esperados, "%s: calendário igual ao que aconteceu" % tipo)


func teste_virada_de_mes_e_troca() -> void:
	Relogio.reiniciar(5, 30)
	# Troca no dia 30: o passado fica, o próximo turno marcado inaugura a escala nova.
	Quartel.escala.ultimo_tratado = 420 + 28 * DIA
	Relogio.minutos = 29 * DIA + 600
	var proximo: int = Quartel.proximo_turno().inicio
	igual(Relogio.texto_data(), "quarta, 30/01", "hoje")
	igual(proximo, 30 * DIA + 420, "próximo na 12x36: dia 31")
	igual(Quartel.mudar_escala("24x48").inicio, proximo, "troca vale do próximo turno")
	var dias := []
	for desloc in 2:
		for d: Dictionary in Quartel.escala.mes(Relogio.minutos, desloc).dias:
			for t: Dictionary in d.turnos:
				dias.append("%d/%d" % [d.dia, desloc + 1])
	igual(dias.slice(13, 20), ["27/1", "29/1", "31/1", "3/2", "6/2", "9/2", "12/2"], "janeiro na antiga, fevereiro na nova")
	# Nenhuma sobreposição em qualquer sequência de trocas, de dia ou de noite.
	for tipo: String in ["12x24", "12x36", "24x48", "12x48", "12x36", "12x24", "24x48"]:
		for noite: Variant in [null, true, false]:
			Relogio.minutos += 500
			Quartel.escala.ultimo_tratado = Quartel.proximo_turno().inicio
			Quartel.mudar_escala(tipo, noite)
			var antes := -1
			for t: Dictionary in Quartel.escala.turnos_entre(0, Relogio.minutos + 40 * DIA):
				conferir(t.inicio >= antes, "%s: turno às %d começa antes do anterior acabar (%d)" % [tipo, t.inicio, antes])
				antes = t.fim
			if noite != null and tipo != "24x48":
				igual((Quartel.escala.trechos.back().ancora / 60) % 24, 19 if noite else 7, "hora pedida")


func teste_dispensa_extra_e_afastamento() -> void:
	Relogio.reiniciar(5, 30)
	var vagas: Array = Quartel.escala.vagas_de_blitz(Relogio.minutos)
	conferir(vagas.size() == 3, "três noites livres")
	for v: int in vagas:
		conferir(Quartel.escala.semana(v / DIA) in [5, 6] and v % DIA == 21 * 60, "sexta ou sábado às 21h")
	conferir(Quartel.escala.acrescentar(vagas[0], vagas[0] + 240, "blitz", "voluntario"), "inscreveu")
	conferir(not Quartel.escala.acrescentar(vagas[0], vagas[0] + 240, "blitz", "voluntario"), "não inscreve duas vezes")
	conferir(not Quartel.escala.acrescentar(400, 700, "blitz", "voluntario"), "não bate com a escala")
	# Dispensado: o próximo passa a ser o seguinte e não há falta.
	Quartel.escala.dispensar(420)
	igual(Quartel.proximo_turno().inicio, 420 + 48 * 60, "pula o dispensado")
	Relogio.avancar(DIA)
	igual(_faltas, [], "dispensa não é falta")
	Quartel.afastar(3, "teste")
	Relogio.avancar(2 * DIA)
	igual(_faltas, [], "afastado não falta")
	conferir(Quartel.proximo_turno().inicio >= Quartel.afastado_ate, "volta depois do afastamento")
	igual(Quartel.escala.mes(Relogio.minutos).dias[0].turnos[0].situacao, "dispensado", "marca no calendário")


func teste_falta() -> void:
	await iniciar_partida()
	Relogio.correndo = false
	Mundo.sair_interior()
	Relogio.avancar(420 + 119 - Relogio.minutos)
	igual(_faltas, [], "ainda dá para chegar")
	Relogio.avancar(1)
	igual(_faltas, [420], "falta")
	igual(_comunicacoes(), ["grave"], "comunicação grave")
	igual(Quartel.proximo_turno().inicio, 420 + 48 * 60, "segue para o próximo")


## A terceira falta vira apuração com afastamento: a escala só volta depois dela, sem contar novas faltas.
func teste_tres_faltas_afastam() -> void:
	Relogio.reiniciar(5, 30)
	for k in 3:
		_ate_minuto(420 + k * 48 * 60 + 120)
	igual(_faltas.size(), 3, "três faltas")
	igual(_comunicacoes(), ["grave", "grave"], "as duas primeiras")
	igual(Carreira.disciplina.apuracoes.size(), 1, "a terceira abre apuração")
	conferir(Carreira.detido_ate > Relogio.minutos, "afastado")
	conferir(Quartel.proximo_turno().inicio >= Carreira.detido_ate, "só volta depois do afastamento")
	_ate_minuto(Carreira.detido_ate)
	igual(_faltas.size(), 3, "afastado não falta")


func teste_hora_extra_e_demora() -> void:
	Relogio.reiniciar(7, 0)
	Quartel.iniciar_servico()
	Relogio.avancar(720)
	Ocorrencias.ativa = {"id": 1, "tipo": "perturbacao", "pos": Vector3.ZERO, "bairro": "centro", "prioridade": 1, "estado": "no_local",
		"natureza": "", "endereco": "", "criada": 0, "prazo": 99999, "dados": {}}
	for i in 60:
		Quartel._ao_minuto(Relogio.minutos + 1 + i)
	igual(Quartel.turno_atual.extra_min, 60, "uma hora extra")
	Ocorrencias.ativa = {}
	var antes: float = Vida.dinheiro
	Quartel.encerrar_servico()
	igual(Quartel.ultimo_resumo.valor_extra, Quartel.VALOR_HORA_EXTRA, "valor")
	conferir(Vida.dinheiro - antes >= Quartel.VALOR_HORA_EXTRA - 0.01, "recebeu")
	# Sem ocorrência, segurar a viatura dá punição e o turno acaba à força.
	igual(_comunicacoes(), [], "hora extra não é falta")
	_ate_minuto(Quartel.proximo_turno().inicio)
	Quartel.iniciar_servico()
	_ate_minuto(Quartel.turno_atual.fim + 240)
	conferir(not Quartel.em_servico, "recolhido à força")
	igual(_comunicacoes(), ["leve", "grave"], "comunicações por demora")
	igual(Quartel.ultimo_resumo.punicoes, 2, "o resumo conta as duas")
