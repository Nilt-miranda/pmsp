extends "res://testes/ocorrencias_comum.gd"
## O gerador durante 30 turnos: ritmo, variedade, lugares e índice de crime.


func teste_30_turnos() -> void:
	await _partida()
	Quartel.encerrar_servico()
	var por_turno: Array[int] = []
	var tipos := {}
	var esperas: Array[int] = []
	var maximo_fundo := 0
	for turno in 30:
		# Metade de dia, metade de noite.
		var alvo: int = (Relogio.dia() + 1) * 1440 + (420 if turno % 2 == 0 else 1140)
		Relogio.avancar(alvo - Relogio.minutos)
		Quartel.novo_jogo()
		Quartel.iniciar_servico()
		Quartel.turno_atual.fim = Relogio.minutos + 720
		var quantas := 0
		var ultima := -1
		for m in 720:
			Relogio.avancar(1)
			maximo_fundo = maxi(maximo_fundo, Ocorrencias.fundo_ativas().size())
			if not Ocorrencias.ativa.is_empty():
				var oc: Dictionary = Ocorrencias.ativa
				quantas += 1
				tipos[oc.tipo] = tipos.get(oc.tipo, 0) + 1
				if ultima >= 0:
					esperas.append(Relogio.minutos - ultima)
				ultima = Relogio.minutos
				conferir(Mundo.bairro_em(oc.pos) == oc.bairro and oc.endereco != "", "lugar coerente")
				conferir(oc.tipo != "furto_comercio" or Relogio.hora() >= 6, "comércio fechado de madrugada")
				Relogio.avancar(45)
				Ocorrencias.encerrar({"exito": true, "nota": 80, "detidos": 0, "resumo": "teste"})
		por_turno.append(quantas)
		if quantas == 0:
			erros.append("turno %d vazio: serviço %s, disponível %s, estado %s, interior '%s', oferecendo %s, próxima em %d, operação '%s'" % [
				turno, Quartel.em_servico, Quartel.disponivel(), Jogo.estado, Mundo.interior_atual, Ocorrencias._oferecendo.size(),
				Ocorrencias._proxima - Relogio.minutos, Operacoes.atual])
		Quartel.em_servico = false
	var total: int = por_turno.reduce(func(s: int, n: int) -> int: return s + n, 0)
	print("       por turno: %s | total %d | tipos %s" % [por_turno, total, tipos])
	print("       intervalo mín %d máx %d | fundo máx %d" % [esperas.min(), esperas.max(), maximo_fundo])
	conferir(total >= 75 and total <= 165, "ritmo: %d em 30 turnos" % total)
	conferir(esperas.min() >= 100, "respiro de quase 2 h entre ocorrências")
	conferir(tipos.size() >= 7, "variedade de tipos")
	conferir(maximo_fundo > 0 and maximo_fundo < 15, "ocorrências de fundo em número razoável")
	for b in Dados.mapa().bairros:
		var i: float = Ocorrencias.indice_crime(b)
		conferir(i >= 0.0 and i <= 3.0, "índice de crime de %s: %.2f" % [b, i])
