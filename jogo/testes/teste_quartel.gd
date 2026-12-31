extends "res://testes/caso.gd"
## Escala, turno e batalhão. Os pontos do interior são usados como o jogador usa (interagir).

const DIA := 1440
var _faltas := []
var _menus := []
var _respostas := {} ## título (ou começo) -> texto da opção


func _init() -> void:
	limite_segundos = 280.0


func _enter_tree() -> void:
	Eventos.falta_no_servico.connect(_ouvir_falta)
	Carreira.novo_jogo()
	Quartel.novo_jogo()


func _exit_tree() -> void:
	Eventos.falta_no_servico.disconnect(_ouvir_falta)
	Interface.responder_teste = Callable()


func _ouvir_falta(t: Dictionary) -> void:
	_faltas.append(t.inicio)


## Gravidade das comunicações abertas contra o jogador (a sanção só sai depois da ouvida).
func _comunicacoes() -> Array:
	return Carreira.disciplina.processos.map(func(p: Dictionary) -> String: return p.gravidade)


# --- Escala -----------------------------------------------------------------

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


func _ate_minuto(m: int) -> void:
	if m > Relogio.minutos:
		# Salto de dias sem dormir: com o controle preso o jogador não apaga de cansaço no caminho.
		Jogo.travar("teste_quartel")
		Relogio.avancar(m - Relogio.minutos)
		Jogo.destravar("teste_quartel")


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


func teste_equipe_varia() -> void:
	var vistos := {}
	var iguais := 0
	var antes := []
	for funcao: String in ["P3", "P2", "motorista", "encarregado"]:
		for k in 30:
			var t := {"inicio": 420 + k * 48 * 60}
			var e: Array = Quartel.Convivio.montar_equipe(t, funcao)
			var ids: Array = e.map(func(m): return m.id)
			igual(ids, Quartel.Convivio.montar_equipe(t, funcao).map(func(m): return m.id), "equipe estável no mesmo turno")
			igual(e.size(), 3 if funcao in ["P3", "P2"] else 2, "tamanho da equipe")
			for m: Dictionary in e:
				var c: Dictionary = Quartel.Convivio.colega(m.id)
				conferir(m.funcao != "motorista" or c.motorista, "motorista habilitado")
				conferir(m.funcao != "encarregado" or c.grad != "Sd", "encarregado graduado")
				vistos[m.id] = true
			conferir(ids.size() == ids.reduce(func(a, x): a[x] = 1; return a, {}).size(), "sem repetido")
			iguais += int(ids == antes)
			antes = ids
	conferir(vistos.size() >= 9, "gente variada: %d" % vistos.size())
	conferir(iguais < 25, "a equipe muda: %d repetições em 120" % iguais)


func teste_falas() -> void:
	var d: Dictionary = Dados.ler("res://quartel/dados/falas.json")
	conferir(d.falas.size() >= 80, "%d falas" % d.falas.size())
	igual(Quartel.Convivio.todos().size(), 12, "colegas")
	for c: Dictionary in Quartel.Convivio.todos():
		for s in ["viatura", "noite", "rancho", "inicio", "fim", "atrito", "omissao", "aviso_atraso", "cobriu", "apoio",
				"pos_ocorrencia", "excesso", "rumo_ok", "rumo_ruim", "ocupado"]:
			for i in 12:
				conferir(Quartel.convivio.fala(s, c.id) != "", "%s sem fala de %s" % [c.id, s])
		var x: String = Quartel.convivio.fala("aviso_placa", c.id, {"placa": "ABC1D23", "modelo": "hatch", "cor": "prata"})
		conferir(x.contains("ABC1D23") and not x.contains("{"), "placa na fala: " + x)


func teste_descricao_de_veiculo() -> void:
	igual(Quartel.batalhao.descrever({"modelo": "moto", "cor": "branco"}), "moto branca", "concorda")
	igual(Quartel.batalhao.descrever({"modelo": "suv", "cor": "preto"}), "SUV preto", "sigla")
	igual(Quartel.batalhao.descrever({"modelo": "van", "cor": "prata"}), "van prata", "cor sem gênero")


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


# --- Batalhão ---------------------------------------------------------------

func _menu(respostas: Dictionary) -> void:
	_respostas = respostas
	Interface.responder_teste = func(titulo: String, texto: String, opcoes: Array) -> int:
		_menus.append(titulo + "\n" + texto)
		for t: String in _respostas:
			if titulo.begins_with(t):
				for i in opcoes.size():
					if String(opcoes[i].texto).begins_with(_respostas[t]):
						if opcoes[i].get("bloqueada", "") != "":
							erros.append("opção bloqueada: %s (%s)" % [opcoes[i].texto, opcoes[i].bloqueada])
						return i
				erros.append("menu '%s' sem a opção '%s': %s" % [titulo, _respostas[t], opcoes])
		return opcoes.size() - 1


func usar(ponto: String) -> void:
	var marca: Node3D = Jogo.principal.interior.get_child(-1).get_node("Pontos/" + ponto)
	var p: Node = null
	for f: Node in marca.get_children():
		if f.is_in_group("interativo"):
			p = f
	conferir(p != null, "ponto ligado: " + ponto)
	if p == null:
		return
	conferir(p.pode_interagir(Jogo.jogador), "dá para usar " + ponto)
	p.interagir(Jogo.jogador)
	conferir(await ate(func(): return not Quartel._ocupado, 30.0), "ação de %s termina" % ponto)
	await quadros(2)


func _assumir() -> void:
	_menu({"Armaria": "Cautelar a pistola", "Preleção": "Pronto"})
	Mundo.entrar_interior("batalhao")
	await quadros(5)
	await usar("vestiario")
	conferir(Jogo.jogador.fardado, "fardado")
	await usar("armaria")
	conferir("pistola" in Combate.armas_cauteladas, "armado")
	await usar("prelecao")
	conferir(Quartel.preparo.get("prelecao", false), "ouviu a preleção")
	await usar("saida_patio")
	conferir(Quartel.em_servico, "em serviço")
	conferir(is_instance_valid(Quartel.viatura), "com viatura")


func teste_turno_completo() -> void:
	await iniciar_partida()
	Relogio.correndo = false
	Mundo.sair_interior()
	await _assumir()
	if not Quartel.em_servico:
		return
	conferir(not Mundo.em_interior(), "no pátio")
	Ocorrencias._proxima = 1 << 40 # sem chamado: aqui interessa a patrulha calma
	igual(Quartel.turno_atual.atraso, 0, "sem atraso")
	igual(Relogio.minutos, 420, "a preleção vai até a hora do turno")
	igual(Quartel.turno_atual.viatura, Quartel.viatura.ficha.prefixo, "prefixo")
	igual(Quartel.turno_atual.placas.size(), Veiculos.roubados_do_dia().size(), "placas anotadas")
	igual(Quartel.corpos_da_equipe().size(), 3, "três colegas")
	conferir(Quartel.corpos_da_equipe().all(func(n): return n.veiculo == Quartel.viatura), "colegas sentados")
	igual(Quartel.assento_do_jogador(), "tras_dir", "P3 atrás")
	conferir(Quartel.disponivel(), "disponível para ocorrência")
	# Embarca: o colega dirige sozinho até o primeiro ponto do cartão.
	conferir(Quartel.viatura.entrar(Jogo.jogador, Quartel.assento_do_jogador()), "embarcou")
	Relogio.correndo = true
	var origem: Vector3 = Quartel.viatura.global_position
	conferir(await ate(func(): return Quartel.viatura.global_position.distance_to(origem) > 40.0, 60.0), "o colega sai dirigindo")
	conferir(await ate(func(): return Quartel.turno_atual.metas_feitas >= 1, 240.0), "cumpre o primeiro ponto do cartão")
	# Desce com a equipe e volta.
	Quartel.viatura.parar_ia()
	conferir(await ate(func(): return Quartel.viatura.parado(), 15.0), "parou")
	Quartel.viatura.sair(Jogo.jogador)
	await quadros(5)
	igual(Quartel.corpos_da_equipe().filter(func(n): return n.veiculo == null).size(), 2, "dois descem, o motorista fica")
	Quartel.viatura.entrar(Jogo.jogador, Quartel.assento_do_jogador())
	conferir(await ate(func(): return Quartel.corpos_da_equipe().all(func(n): return n.veiculo == Quartel.viatura), 12.0), "todos embarcam de novo")
	# Conversa e rumo pela tecla C.
	_menu({"Equipe": "Sugerir", "Para onde": "Rodar por Centro"})
	await Quartel.fazer(Quartel.patrulha.menu)
	igual(Quartel.patrulha.rumo.get("tipo"), "livre", "rumo sugerido")
	# Trecho calmo adiantado para no limite.
	var antes: int = Relogio.minutos
	Quartel.patrulha.adiantar(30)
	conferir(Relogio.acelerador > 1.0, "acelerou")
	conferir(await ate(func(): return Relogio.acelerador == 1.0, 30.0), "voltou ao normal")
	conferir(Relogio.minutos >= antes + 30 and Relogio.minutos <= antes + 40, "adiantou meia hora")
	# Fim do turno.
	Relogio.correndo = false
	_ate_minuto(Quartel.turno_atual.fim)
	await quadros(3)
	igual(Quartel.patrulha.rumo.get("tipo"), "patio", "o colega recolhe no fim do turno")
	conferir(await ate(func(): return Quartel.patrulha.viatura_no_patio() and Quartel.viatura.parado(), 300.0),
		"a viatura volta ao pátio dirigida pelo colega: parou em %s" % Quartel.viatura.global_position)
	Quartel.viatura.sair(Jogo.jogador)
	_menu({"Armaria": "Devolver"})
	Mundo.entrar_interior("batalhao")
	await quadros(5)
	conferir(Quartel.turno_atual.devolvida, "viatura entregue")
	await usar("armaria")
	conferir(not Quartel.em_servico, "turno encerrado")
	igual(Combate.armas_cauteladas, [], "arma devolvida")
	igual(Quartel.ultimo_resumo.situacao, "cumprido", "resumo")
	conferir(_menus.back().begins_with("Fim do turno"), "mostra o resumo")
	igual(_comunicacoes(), [], "sem comunicação")
	await usar("vestiario")
	conferir(not Jogo.jogador.fardado, "à paisana")
	igual(Quartel.proximo_turno().inicio, 420 + 48 * 60, "próximo turno")
	conferir(Jogo.controle_livre(), "controle livre")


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


func teste_salvar_no_meio() -> void:
	await iniciar_partida()
	Relogio.correndo = false
	Mundo.sair_interior()
	await _assumir()
	if not Quartel.em_servico:
		return
	Quartel.viatura.entrar(Jogo.jogador, Quartel.assento_do_jogador())
	Relogio.avancar(95)
	Quartel.convivio.devendo["prado"] = 1
	Quartel.mudar_escala("12x48")
	var antes := JSON.stringify(Quartel.exportar())
	var prefixo: String = Quartel.turno_atual.viatura
	conferir(Salvamento.salvar(9), "salvou")
	Quartel.encerrar_servico()
	Relogio.avancar(3000)
	conferir(await Jogo.carregar_jogo(9), "carregou")
	Relogio.correndo = false
	igual(JSON.stringify(Quartel.exportar()), antes, "estado volta igual")
	await quadros(5)
	conferir(Quartel.em_servico, "de serviço")
	conferir(is_instance_valid(Quartel.viatura) and Quartel.viatura.ficha.prefixo == prefixo, "mesma viatura")
	igual(Quartel.corpos_da_equipe().size(), 3, "colegas de volta")
	conferir(Quartel.corpos_da_equipe().all(func(n): return n.veiculo == Quartel.viatura), "sentados")
	igual(Jogo.jogador.veiculo, Quartel.viatura, "jogador na viatura")
	igual(Quartel.proximo_turno().inicio, 420 + 48 * 60, "próximo turno da escala nova")
	DirAccess.remove_absolute(Salvamento.caminho(9))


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


## Colega com relação ruim fica na viatura na ocorrência; com relação boa, desce junto.
func teste_convivio_na_ocorrencia() -> void:
	await iniciar_partida()
	Relogio.correndo = false
	Mundo.sair_interior()
	await _assumir()
	if not Quartel.em_servico:
		return
	for ruim: bool in [true, false]:
		for m: Dictionary in Quartel.equipe:
			Carreira.relacoes["colega_" + m.id] = -60.0 if ruim else 60.0
		Quartel.viatura.entrar(Jogo.jogador, Quartel.assento_do_jogador())
		conferir(await ate(func(): return Quartel.corpos_da_equipe().all(func(n): return n.veiculo == Quartel.viatura), 12.0), "embarcados")
		Ocorrencias.ativa = {"id": 1, "tipo": "perturbacao", "pos": Quartel.viatura.global_position, "bairro": "centro",
			"prioridade": 1, "estado": "no_local", "natureza": "", "endereco": "", "criada": 0, "prazo": 99999, "dados": {}}
		Quartel.viatura.sair(Jogo.jogador)
		await quadros(5)
		var fora: int = Quartel.corpos_da_equipe().filter(func(n): return n.veiculo == null).size()
		igual(fora, 0 if ruim else 3, "omissão" if ruim else "apoio")
		igual(Quartel.apoio_da_equipe(), 0.0 if ruim else 1.0, "medida do apoio")
		Ocorrencias.ativa = {}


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
