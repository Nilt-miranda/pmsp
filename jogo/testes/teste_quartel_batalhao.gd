extends "res://testes/quartel_base.gd"
## Pontos do batalhão, atraso, armaria, comando e funções na viatura.


func teste_atraso() -> void:
	await iniciar_partida()
	Relogio.correndo = false
	Mundo.sair_interior()
	Relogio.avancar(420 + 25 - Relogio.minutos)
	await _assumir()
	igual(Quartel.turno_atual.get("atraso"), 25, "atraso anotado")
	igual(_comunicacoes(), ["leve"], "comunicação leve")
	conferir(_menus.any(func(m): return m.contains("25 minutos de atraso")), "o sargento cobra")
	Quartel.encerrar_servico()
	# Com amigo na equipe, o próximo atraso curto é coberto.
	Carreira.disciplina.novo_jogo()
	for c: Dictionary in Quartel.Convivio.todos():
		Carreira.relacoes["colega_" + c.id] = 60.0
	Combate.devolver_armas()
	Jogo.jogador.vestir(false)
	var t: Dictionary = Quartel.proximo_turno()
	igual(t.inicio, 420 + 48 * 60, "próximo turno")
	Mundo.sair_interior()
	_ate_minuto(t.inicio + 20)
	await _assumir()
	igual(_comunicacoes(), [], "colega cobriu")
	igual(_faltas, [], "atraso não é falta")


func teste_rancho_escala_e_comando() -> void:
	await iniciar_partida()
	Relogio.correndo = false
	Mundo.sair_interior()
	_menu({"Rancho": "Comer", "Escala": "Trocar", "Trocar": "12x48", "Ten": "Perguntar"})
	Mundo.entrar_interior("batalhao")
	await quadros(5)
	Vida.fome = 20.0
	await usar("rancho")
	conferir(Vida.fome > 20.0, "comeu")
	await usar("escala")
	igual(Quartel.tipo_escala, "12x48", "trocou no quadro")
	await usar("comando")
	conferir(Jogo.controle_livre(), "controle livre")
	# Convívio: responder mexe na relação.
	_menu({})
	var mudou := false
	for c: Dictionary in Quartel.Convivio.todos():
		var r: float = Quartel.Convivio.relacao(c.id)
		await Quartel.convivio.conversar(c.id, "rancho")
		mudou = mudou or Quartel.Convivio.relacao(c.id) != r
	conferir(mudou, "conversa muda a relação")


## Cada função senta no lugar certo; quem dirige é o jogador só como motorista ou na ROCAM.
func teste_funcoes_na_viatura() -> void:
	for caso: Array in [["P2", "tras_esq", 3, true], ["motorista", "motorista", 2, false],
			["encarregado", "passageiro", 2, true], ["rocam", "motorista", 0, false]]:
		Carreira.novo_jogo()
		Quartel.novo_jogo()
		await iniciar_partida()
		Relogio.correndo = false
		Mundo.sair_interior()
		Carreira.funcao = caso[0]
		if caso[0] == "rocam":
			Carreira.pontos = 700
			Carreira.cursos.rocam = true
		await _assumir()
		if not Quartel.em_servico:
			return
		igual(Quartel.turno_atual.posto, "rocam" if caso[0] == "rocam" else "patrulha", "%s: posto" % caso[0])
		igual(Quartel.assento_do_jogador(), caso[1], "%s: assento" % caso[0])
		igual(Quartel.corpos_da_equipe().size(), caso[2], "%s: colegas na viatura" % caso[0])
		conferir(Quartel.viatura.entrar(Jogo.jogador, caso[1]), "%s: embarca" % caso[0])
		igual(Quartel.patrulha.colega_motorista() != "", caso[3], "%s: colega ao volante" % caso[0])
		Quartel.encerrar_servico()
		await quadros(2)
		conferir(Quartel.viatura == null and Quartel.corpos_da_equipe().is_empty(), "%s: tudo recolhido" % caso[0])


## Pausa pedida pela tecla C: sem chamado por uma hora, refeição no rancho e volta à patrulha.
func teste_refeicao_no_turno() -> void:
	await iniciar_partida()
	Relogio.correndo = false
	Mundo.sair_interior()
	await _assumir()
	if not Quartel.em_servico:
		return
	Relogio.avancar(200)
	_menu({"Equipe": "Parar para a refei", "Rancho": "Comer"})
	await Quartel.fazer(Quartel.patrulha.menu)
	conferir(not Quartel.disponivel(), "sem chamado na pausa")
	Mundo.entrar_interior("batalhao")
	await quadros(5)
	Vida.fome = 20.0
	await usar("rancho")
	igual(Quartel.turno_atual.refeicoes, 1, "conta a refeição")
	conferir(Vida.fome > 20.0, "comeu")
	await usar("saida_patio")
	conferir(Quartel.disponivel() and not Mundo.em_interior(), "de volta à patrulha")


## Chamado novo interrompe o trecho adiantado na hora.
func teste_chamado_interrompe_o_adiantamento() -> void:
	await iniciar_partida()
	Relogio.correndo = false
	Mundo.sair_interior()
	await _assumir()
	if not Quartel.em_servico:
		return
	Ocorrencias._proxima = 1 << 40
	Quartel.viatura.entrar(Jogo.jogador, Quartel.assento_do_jogador())
	await quadros(5)
	Relogio.correndo = true
	var antes: int = Relogio.minutos
	Quartel.patrulha.adiantar(120)
	conferir(await ate(func(): return Relogio.minutos >= antes + 10, 20.0), "o tempo corre")
	conferir(Relogio.acelerador > 1.0, "ainda adiantando")
	Ocorrencias._proxima = 0
	conferir(await ate(func(): return Relogio.acelerador == 1.0, 10.0), "o chamado devolve o tempo normal")
	conferir(Relogio.minutos < antes + 60, "parou bem antes das duas horas")
	Relogio.correndo = false


## Fuzil: bloqueado sem o curso; com ele, sai junto da pistola ou no meio do turno, e volta no fim.
func teste_fuzil_na_armaria() -> void:
	await iniciar_partida()
	Relogio.correndo = false
	Mundo.sair_interior()
	conferir(not Carreira.pode_fuzil(), "soldado novo não pode fuzil")
	Mundo.entrar_interior("batalhao")
	await quadros(5)
	Jogo.jogador.vestir(true)
	var travas := []
	# Insiste na opção bloqueada: nada pode sair da carga.
	Interface.responder_teste = func(_t: String, _x: String, opcoes: Array) -> int:
		for i in opcoes.size():
			if String(opcoes[i].texto).contains("fuzil"):
				travas.append(opcoes[i].get("bloqueada", ""))
				return i
		return opcoes.size() - 1
	await usar("armaria")
	conferir(travas.size() == 1 and travas[0] != "", "opção bloqueada com motivo: %s" % [travas])
	igual(Combate.armas_cauteladas, [], "nada sai sem curso")
	Carreira.cursos.fuzil = true
	Carreira.pontos = 300
	conferir(Carreira.pode_fuzil(), "agora pode")
	_menu({"Armaria": "Cautelar pistola e fuzil"})
	await usar("armaria")
	conferir("pistola" in Combate.armas_cauteladas and "fuzil" in Combate.armas_cauteladas, "saiu com as duas: %s" % [Combate.armas_cauteladas])
	_menu({"Armaria": "Devolver"})
	await usar("armaria")
	igual(Combate.armas_cauteladas, [], "devolveu as duas")
	# Só pistola na saída; o fuzil sai no meio do turno e volta no fim.
	_menu({"Armaria": "Cautelar a pistola", "Preleção": "Pronto"})
	await usar("armaria")
	await usar("prelecao")
	await usar("saida_patio")
	Mundo.entrar_interior("batalhao")
	await quadros(5)
	_menu({"Armaria": "Cautelar o fuzil"})
	await usar("armaria")
	conferir("fuzil" in Combate.armas_cauteladas, "fuzil no meio do turno")
	_ate_minuto(Quartel.turno_atual.fim)
	_menu({"Armaria": "Devolver"})
	await usar("armaria")
	conferir(not Quartel.em_servico, "encerrou")
	igual(Combate.armas_cauteladas, [], "tudo de volta à carga")


## Dispensa pela mesa do comando: uma por mês, negada com falta recente ou conduta ruim.
func teste_dispensa_pelo_comando() -> void:
	await _no_comando()
	var primeiro: int = Quartel.proximo_turno().inicio
	Vida.mudar_atributo("disciplina", 20.0 - Vida.atributo("disciplina"))
	_menu({"Ten": "Pedir dispensa"})
	await usar("comando")
	igual(Quartel.proximo_turno().inicio, primeiro, "conduta ruim: negada")
	Vida.mudar_atributo("disciplina", 60.0 - Vida.atributo("disciplina"))
	Quartel.escala.registrar({"inicio": primeiro - 2880, "fim": primeiro - 2160, "posto": "patrulha", "ponto": "", "motivo": "escala"}, "falta")
	await usar("comando")
	igual(Quartel.proximo_turno().inicio, primeiro, "falta no mês: negada")
	Quartel.escala.historico.clear()
	await usar("comando")
	var segundo: int = Quartel.proximo_turno().inicio
	igual(segundo, primeiro + 2880, "dispensado do turno")
	await usar("comando")
	igual(Quartel.proximo_turno().inicio, segundo, "uma por mês")
	Mundo.sair_interior()
	_ate_minuto(primeiro + 300)
	igual(_faltas, [], "dispensa não vira falta")


## Cobertura: sem ninguém, nada muda; quem deve favor paga; quem é amigo faz, mas custa relação.
func teste_cobertura_pelo_comando() -> void:
	await _no_comando()
	var primeiro: int = Quartel.proximo_turno().inicio
	_menu({"Ten": "Pedir para um colega"})
	await usar("comando")
	igual(Quartel.proximo_turno().inicio, primeiro, "ninguém para cobrir")
	var livres: Array = Quartel.Convivio.todos().filter(func(c: Dictionary) -> bool:
		return Quartel.Convivio.turno_de(c, primeiro) < 0 and Quartel.Convivio.turno_de(c, primeiro + 719) < 0)
	conferir(not livres.is_empty(), "alguém está de folga nesse turno")
	if livres.is_empty():
		return
	var id: String = livres[0].id
	var nome: String = Quartel.Convivio.chamado(id)
	Quartel.convivio.devendo[id] = 1
	_menu({"Ten": "Pedir para um colega", "Cobertura": nome})
	await usar("comando")
	igual(Quartel.convivio.devendo[id], 0, "pagou o favor")
	igual(Quartel.Convivio.relacao(id), 0.0, "sem custo de relação")
	var segundo: int = Quartel.proximo_turno().inicio
	igual(segundo, primeiro + 2880, "turno coberto")
	# Agora por amizade.
	for c: Dictionary in Quartel.Convivio.todos():
		Carreira.relacoes["colega_" + c.id] = 0.0
	livres = Quartel.Convivio.todos().filter(func(c: Dictionary) -> bool:
		return Quartel.Convivio.turno_de(c, segundo) < 0 and Quartel.Convivio.turno_de(c, segundo + 719) < 0)
	id = livres[0].id
	Carreira.relacoes["colega_" + id] = 60.0
	_menu({"Ten": "Pedir para um colega", "Cobertura": Quartel.Convivio.chamado(id)})
	await usar("comando")
	igual(Quartel.Convivio.relacao(id), 50.0, "amizade tem custo")
	igual(Quartel.proximo_turno().inicio, segundo + 2880, "segundo turno coberto")
	Mundo.sair_interior()
	_ate_minuto(segundo + 300)
	igual(_faltas, [], "turno coberto não vira falta")


func _no_comando() -> void:
	await iniciar_partida()
	Relogio.correndo = false
	Mundo.sair_interior()
	# Na véspera do segundo turno, longe da janela de apresentação.
	Quartel.escala.ultimo_tratado = 420
	_ate_minuto(1440 + 600)
	Mundo.entrar_interior("batalhao")
	await quadros(5)
