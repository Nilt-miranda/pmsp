extends "res://testes/quartel_base.gd"
## Blitz e ROCAM vistas do quartel: troca de posto, serviço extra e volta à patrulha.


## Anda o relógio em passos curtos, com quadros no meio para as cenas acompanharem.
func _andar_ate(m: int) -> void:
	while Relogio.minutos < m:
		Relogio.avancar(mini(5, m - Relogio.minutos))
		await quadros(4)


func _responder_tudo() -> void:
	Interface.responder_teste = func(_t: String, _x: String, opcoes: Array) -> int: return opcoes.size() - 1


## Turno normal de sexta ou sábado: patrulha, blitz das 21h à 1h e patrulha de novo.
func teste_blitz_no_meio_do_turno() -> void:
	await iniciar_partida()
	Relogio.correndo = false
	Mundo.sair_interior()
	Quartel.mudar_escala("12x36", true)
	var alvo := {}
	for t: Dictionary in Quartel.escala.turnos_entre(Relogio.minutos, 60 * DIA):
		if t.has("blitz_em"):
			alvo = t
			break
	conferir(not alvo.is_empty(), "há turno com blitz em 60 dias")
	if alvo.is_empty():
		return
	Quartel.escala.ultimo_tratado = alvo.inicio - 1
	Relogio.minutos = alvo.inicio - 40
	await _assumir()
	if not Quartel.em_servico:
		return
	Ocorrencias._proxima = 1 << 40
	igual(Quartel.turno_atual.posto, "patrulha", "sai em patrulha")
	conferir(Quartel.viatura.entrar(Jogo.jogador, Quartel.assento_do_jogador()), "embarcou")
	_responder_tudo()
	await quadros(5)
	await _andar_ate(alvo.blitz_em - 11)
	igual(Quartel.turno_atual.posto, "patrulha", "ainda patrulha 11 min antes")
	await _andar_ate(alvo.blitz_em - 10)
	igual(Quartel.turno_atual.posto, "blitz", "posto muda 10 min antes")
	igual(Quartel.patrulha.rumo.get("tipo"), "blitz", "o colega vai para o ponto")
	conferir(not Quartel.disponivel(), "sem chamado na blitz")
	var ponto: Vector3 = Quartel.patrulha._pos_blitz()
	conferir(await ate(func(): return Quartel.viatura.global_position.distance_to(ponto) < 40.0, 150.0),
		"a viatura chega ao ponto: parou a %d m" % Quartel.viatura.global_position.distance_to(ponto))
	await _andar_ate(alvo.blitz_em)
	igual(Operacoes.atual, "blitz", "a blitz começa às 21h")
	await _andar_ate(alvo.blitz_em + 241)
	igual(Operacoes.atual, "", "acaba à 1h")
	igual(Quartel.turno_atual.operacao, "blitz", "fica no resumo")
	igual(Quartel.turno_atual.posto, "patrulha", "volta à patrulha")
	conferir(Quartel.disponivel(), "volta a receber chamado")
	await quadros(10)
	conferir(Jogo.controle_livre(), "controle livre")
	Relogio.avancar(30)
	igual(Quartel.turno_atual.posto, "patrulha", "não volta para a blitz na mesma noite")
	igual(Operacoes.atual, "", "nem recomeça")
	Quartel.encerrar_servico()
	igual(Quartel.ultimo_resumo.valor_extra, 0, "blitz da escala não é serviço extra")


## Serviço extra: inscrição no quadro, blitz do começo ao fim e pagamento.
func teste_servico_extra_na_blitz() -> void:
	await iniciar_partida()
	Relogio.correndo = false
	Mundo.sair_interior()
	Mundo.entrar_interior("batalhao")
	await quadros(5)
	var vaga: int = Quartel.escala.vagas_de_blitz(Relogio.minutos)[0]
	_menu({"Escala": "Pedir serviço extra", "Serviço extra": Quartel.escala.texto_turno({"inicio": vaga, "fim": vaga + 240})})
	await usar("escala")
	igual(Quartel.escala.extras.size(), 1, "inscrito")
	Mundo.sair_interior()
	Quartel.escala.ultimo_tratado = vaga - 1
	Relogio.minutos = vaga - 40
	igual(Quartel.proximo_turno().posto, "blitz", "o próximo turno é a blitz")
	await _assumir()
	if not Quartel.em_servico:
		return
	Quartel.viatura.entrar(Jogo.jogador, Quartel.assento_do_jogador())
	_responder_tudo()
	await _andar_ate(vaga + 1)
	igual(Operacoes.atual, "blitz", "a blitz começa")
	await _andar_ate(vaga + 240)
	igual(Operacoes.atual, "", "acaba à 1h")
	igual(Quartel.turno_atual.posto, "blitz", "o serviço extra é só a blitz")
	var antes: float = Vida.dinheiro
	Quartel.encerrar_servico()
	igual(Vida.dinheiro - antes, float(Quartel.VALOR_BLITZ), "recebeu o extra")
	igual(Quartel.ultimo_resumo.valor_extra, Quartel.VALOR_BLITZ, "vai no resumo")
	igual(Quartel.ultimo_resumo.operacao, "blitz", "operação no resumo")
	igual(_comunicacoes(), [], "sem comunicação")


## ROCAM: começa com o serviço, acaba com ele, e quem pede para sair volta à viatura.
func teste_rocam_do_inicio_ao_fim() -> void:
	await iniciar_partida()
	Relogio.correndo = false
	Mundo.sair_interior()
	Carreira.funcao = "encarregado"
	Carreira.pontos = 700
	Carreira.cursos.rocam = true
	_menu({"Ten": "Pedir vaga na ROCAM"})
	Mundo.entrar_interior("batalhao")
	await quadros(5)
	await usar("comando")
	igual(Carreira.funcao, "rocam", "entrou na ROCAM pelo comando")
	Mundo.sair_interior()
	await _assumir()
	if not Quartel.em_servico:
		return
	igual(Quartel.turno_atual.posto, "rocam", "posto")
	igual(Operacoes.atual, "rocam", "a operação começa com o serviço")
	igual(Quartel.equipe.size(), 1, "um parceiro")
	conferir(Quartel.viatura.entrar(Jogo.jogador, "motorista"), "monta na moto")
	conferir(not Quartel.disponivel(), "a rede comum não despacha a ROCAM")
	_responder_tudo()
	await _andar_ate(Relogio.minutos + 20)
	Quartel.encerrar_servico()
	igual(Operacoes.atual, "", "acaba com o serviço")
	igual(Quartel.ultimo_resumo.operacao, "rocam", "operação no resumo")
	conferir(Quartel.viatura == null, "moto recolhida")
	Combate.devolver_armas()
	_menu({"Ten": "Voltar para a patrulha"})
	Mundo.entrar_interior("batalhao")
	await quadros(5)
	await usar("comando")
	igual(Carreira.funcao, "encarregado", "saiu da ROCAM")
	igual(Quartel.proximo_turno().posto, "patrulha", "próximo turno de viatura")
