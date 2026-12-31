extends Node
## O que cada ponto do batalhão faz, e quem está lá dentro.

const Ponto := preload("res://quartel/ponto.gd")
const Convivio := preload("res://quartel/convivio.gd")
const Calendario := preload("res://quartel/calendario.gd")
const Estilo := preload("res://interface/estilo.gd")

const SARGENTO := "Sgt Moraes"
const TENENTE := "Ten Castilho"
const MUNICAO := {"pistola": [15, 30], "fuzil": [30, 60]}
## Quantos minutos antes do fim já dá para passar o serviço.
const ANTECEDENCIA_FIM := 20

var _marcas := {}


## Cria as áreas de interação e as pessoas. Chamado ao entrar no batalhão.
func ligar() -> void:
	_marcas = {}
	var cena: Node = null
	for c: Node in Jogo.principal.interior.get_children():
		if not c.is_queued_for_deletion() and c.has_node("Pontos"):
			cena = c
	if cena == null:
		return
	for m: Node in cena.get_node("Pontos").get_children():
		_marcas[String(m.name)] = m
	_ponto("vestiario", func() -> String: return "Vestir roupa civil" if Jogo.jogador.fardado else "Vestir a farda", vestiario)
	_ponto("armaria", func() -> String: return "Armaria", armaria)
	_ponto("prelecao", func() -> String: return "Participar da preleção", prelecao,
		func() -> bool: return Quartel.na_janela() and not Quartel.preparo.get("prelecao", false))
	_ponto("escala", func() -> String: return "Ver a escala", quadro_de_escala)
	_ponto("comando", func() -> String: return "Falar com o tenente", comando)
	_ponto("rancho", func() -> String: return "Rancho", rancho,
		func() -> bool: return Quartel.em_servico or Quartel.na_janela())
	_ponto("saida_patio", func() -> String: return "Voltar à viatura" if Quartel.em_servico else "Sair com a viatura",
		saida_patio, func() -> bool:
			return Quartel.preparo.get("prelecao", false) or (Quartel.em_servico and not Quartel.turno_atual.devolvida))
	if cena.has_method("definir_escala"):
		cena.call("definir_escala", linhas_do_quadro())
	_povoar()


func _ponto(nome: String, texto: Callable, acao: Callable, pode: Callable = Callable()) -> void:
	if not _marcas.has(nome):
		return
	var p := Ponto.new()
	p.raio = 0.6
	p.texto_vivo = texto
	p.pode = pode
	p.position = Vector3(0, 1.0, -0.7)
	p.acionado.connect(func(_j: Node3D) -> void: Quartel.fazer(acao))
	_marcas[nome].add_child(p)


func passo(texto: String, ponto: String) -> Dictionary:
	var m: Variant = _marcas.get(ponto)
	return {"texto": texto, "pos": m.global_position if is_instance_valid(m) else null}


# --- Pessoas ----------------------------------------------------------------

func _povoar() -> void:
	_pessoa("instrutor_prelecao", {"id": 570001, "nome": "Moraes", "nome_guerra": SARGENTO, "idade": 46, "genero": "m"})
	_pessoa("comandante", {"id": 570002, "nome": "Castilho", "nome_guerra": TENENTE, "idade": 34, "genero": "f"})
	_pessoa("armeiro", {"id": 570003, "nome": "Pacheco", "nome_guerra": "Cb Pacheco", "idade": 50, "genero": "m"})
	var gente := gente_no_rancho()
	if Quartel.na_janela() and not Quartel.preparo.get("prelecao", false):
		for i in Quartel.equipe.size():
			_colega("prelecao_%d" % (i + 1), Quartel.equipe[i].id)
	if not gente.is_empty():
		_colega("rancho_1", gente[0])


func _pessoa(marca: String, dados: Dictionary) -> Node3D:
	if not _marcas.has(marca):
		return null
	var f: Dictionary = Populacao.nova_ficha("policial")
	f.merge(dados, true)
	f.merge({"temperamento": "calmo", "procurado": false, "itens": [], "antecedentes": [], "embriaguez": 0.0}, true)
	var m: Node3D = _marcas[marca]
	var n: Node3D = Populacao.criar(f, m.global_position, "quartel")
	if n:
		n.global_rotation.y = m.global_rotation.y
	return n


func _colega(marca: String, id: String) -> void:
	var n := _pessoa(marca, Convivio.ficha_corpo(id))
	if n:
		conversavel(n, id, "rancho")


## Deixa conversar com o colega pela tecla E.
func conversavel(n: Node3D, id: String, lugar: String) -> void:
	var p := Ponto.new()
	p.raio = 0.45
	p.position.y = 1.1
	p.texto_vivo = func() -> String: return "Conversar com " + Convivio.chamado(id)
	p.pode = func() -> bool: return n.veiculo == null and n.estado not in ["caido", "morto", "agredindo"] \
		and Quartel.convivio.pode_conversar(id) and Ocorrencias.ativa.is_empty()
	p.acionado.connect(func(_j: Node3D) -> void:
		Quartel.fazer(func() -> void: await Quartel.convivio.conversar(id, lugar)))
	n.add_child(p)


## Ids de quem está comendo agora: a própria equipe durante o turno; fora dele, quem está de serviço.
func gente_no_rancho() -> Array:
	if Quartel.em_servico:
		return Quartel.equipe.map(func(m: Dictionary) -> String: return m.id)
	var da_equipe: Array = Quartel.equipe.map(func(m: Dictionary) -> String: return m.id)
	var r: Array = Convivio.todos().filter(func(c: Dictionary) -> bool:
		return Convivio.turno_de(c, Relogio.minutos) >= 0 and not da_equipe.has(c.id))
	return r.map(func(c: Dictionary) -> String: return c.id)


# --- Vestiário --------------------------------------------------------------

func vestiario() -> void:
	var j := Jogo.jogador
	if j.fardado:
		if not Combate.armas_cauteladas.is_empty():
			Interface.notificar("Devolva a arma na armaria antes de tirar a farda.")
			return
		if Quartel.em_servico:
			Interface.notificar("Você ainda está de serviço.")
			return
		await Interface.transicao(func() -> void: Jogo.jogador.vestir(false))
		return
	if not Quartel.em_servico and not Quartel.na_janela():
		Interface.notificar("Você está de folga. Próximo turno: %s." % Quartel.escala.texto_turno(Quartel.proximo_turno()))
		return
	Audio.tocar("porta", j.global_position)
	await Interface.transicao(func() -> void: Jogo.jogador.vestir(true))


# --- Armaria ----------------------------------------------------------------

func armaria() -> void:
	if Quartel.em_servico:
		await _armaria_de_servico()
	elif not Combate.armas_cauteladas.is_empty():
		var i: int = await Interface.escolher("Armaria", "O armeiro abre o livro de carga.",
			[{"texto": "Devolver as armas"}, {"texto": "Voltar"}], 0.0, true)
		if i == 0 and _jogando():
			_devolver()
	elif not Quartel.na_janela():
		Interface.notificar("Arma da carga só sai com quem está de serviço.")
	elif not Jogo.jogador.fardado:
		Interface.notificar("Vista a farda primeiro.")
	else:
		var sem_fuzil := "" if Carreira.pode_fuzil() else "Falta curso e tempo de serviço."
		var i: int = await Interface.escolher("Armaria", "“Confere e assina a cautela.”", [
			{"texto": "Cautelar a pistola .40", "dica": "45 cartuchos"},
			{"texto": "Cautelar pistola e fuzil 5,56", "dica": "45 e 90 cartuchos", "bloqueada": sem_fuzil},
			{"texto": "Voltar"}], 0.0, true)
		if not _jogando():
			return
		if i == 0 or (i == 1 and sem_fuzil == ""):
			_entregar("pistola")
			if i == 1:
				_entregar("fuzil")


func _entregar(arma: String) -> void:
	Combate.receber_arma(arma, MUNICAO[arma][0], MUNICAO[arma][1])
	Audio.tocar("recarga_pistola", Jogo.jogador.global_position)
	Interface.notificar("Você assinou a cautela: %s." % arma, "bom")


func _devolver() -> void:
	Combate.devolver_armas()
	Audio.tocar("carimbo", Jogo.jogador.global_position)
	Interface.notificar("Carga conferida e devolvida.")


func _armaria_de_servico() -> void:
	var t: Dictionary = Quartel.turno_atual
	var cedo: bool = Relogio.minutos < t.fim - ANTECEDENCIA_FIM
	var em_curso := "" if Ocorrencias.ativa.is_empty() else "Termine a ocorrência primeiro."
	var acoes := []
	var opcoes := []
	var por := func(acao: String, texto: String, dica := "", bloqueada := "") -> void:
		acoes.append(acao)
		opcoes.append({"texto": texto, "dica": dica, "bloqueada": bloqueada})
	if not cedo:
		por.call("fim", "Devolver as armas e encerrar o turno", "", em_curso)
	por.call("municao", "Completar a munição")
	if not Combate.armas_cauteladas.has("fuzil") and Carreira.pode_fuzil():
		por.call("fuzil", "Cautelar o fuzil 5,56")
	if cedo:
		por.call("abandono", "Largar o serviço agora", "O turno vai até as %s. Dá punição." % Quartel.hora_texto(t.fim), em_curso)
	por.call("", "Voltar")
	var i: int = await Interface.escolher("Armaria", "“Pois não?”", opcoes, 0.0, true)
	if i < 0 or not _jogando() or not Quartel.em_servico:
		return
	match acoes[i]:
		"municao":
			for a: String in Combate.armas_cauteladas:
				Combate.receber_arma(a, MUNICAO[a][0], MUNICAO[a][1])
			Interface.notificar("Munição completa.")
		"fuzil":
			_entregar("fuzil")
		"fim":
			if em_curso == "":
				await _encerrar("cumprido")
		"abandono":
			if em_curso != "":
				return
			var certeza: int = await Interface.escolher(SARGENTO, "“Vai largar o serviço com a equipe na rua?”",
				[{"texto": "Vou."}, {"texto": "Não. Voltar ao serviço."}], 0.0, true)
			if certeza == 0 and _jogando():
				await _encerrar("abandono")


func _encerrar(situacao: String) -> void:
	if Quartel.turno_atual.saiu and not Quartel.turno_atual.devolvida and not Quartel.patrulha.viatura_no_patio():
		var i: int = await Interface.escolher(SARGENTO, "“Arma eu recebo. E a viatura, ficou na rua?”", [
			{"texto": "Buscar a viatura e trazer ao pátio"},
			{"texto": "Encerrar assim mesmo", "dica": "Vai para o livro como falta média."}], 0.0, true)
		if i != 1 or not _jogando() or not Quartel.em_servico:
			return
		Carreira.punir("media", "Deixou a viatura na rua")
	_devolver()
	Quartel.encerrar_servico(situacao)
	Audio.tocar("papel", Jogo.jogador.global_position)
	await Interface.escolher("Fim do turno", texto_do_resumo(Quartel.ultimo_resumo), [{"texto": "Assinar e fechar"}])


static func texto_do_resumo(r: Dictionary) -> String:
	var l := PackedStringArray()
	l.append("%s às %s, com %s." % [Quartel.hora_texto(r.inicio), Quartel.hora_texto(r.encerrado), _lista(r.equipe)])
	l.append("Ocorrências: %d, %d bem resolvidas. Abordagens: %d. Detidos: %d." % [r.ocorrencias, r.exitos, r.abordagens, r.detidos])
	if r.metas_total > 0:
		l.append("Cartão de patrulha: %d de %d pontos." % [r.metas_feitas, r.metas_total])
	if r.radio.get("contatos", 0) > 0:
		l.append("Rádio: nota %d." % int(r.radio.nota))
	if r.atraso > Quartel.FOLGA_ATRASO:
		l.append("Atraso de %d minutos." % r.atraso)
	if r.extra_min > 0:
		l.append("Hora extra: %d min." % r.extra_min)
	if r.valor_extra > 0:
		l.append("A receber: R$ %d." % r.valor_extra)
	if r.excessos > 0:
		l.append("Excessos em abordagem: %d." % r.excessos)
	if r.punicoes > 0:
		l.append("Comunicações disciplinares no turno: %d." % r.punicoes)
	l.append("Pontos: %+d." % r.pontos)
	return "\n".join(l)


static func _lista(nomes: Array) -> String:
	if nomes.size() < 2:
		return "".join(nomes)
	return ", ".join(nomes.slice(0, -1)) + " e " + nomes.back()


# --- Preleção ---------------------------------------------------------------

func area_do_dia(t: Dictionary) -> String:
	var ordem := bairros_por_crime()
	return ordem[[0, 0, 0, 0, 1, 1, 1, 2, 2, 3][absi(hash("area%d" % t.inicio)) % 10]]


## Ids dos bairros, do mais ao menos movimentado agora.
func bairros_por_crime() -> Array:
	var ids: Array = Dados.mapa().bairros.keys()
	ids.sort_custom(func(a: String, b: String) -> bool: return Ocorrencias.indice_crime(a) > Ocorrencias.indice_crime(b))
	return ids


static func nome_bairro(id: String) -> String:
	return Dados.mapa().bairros[id].nome


## Fichas dos veículos roubados e furtados circulando.
static func procurados() -> Array:
	return Veiculos.roubados_do_dia()


func prelecao() -> void:
	if not Jogo.jogador.fardado:
		Interface.legenda(SARGENTO, "Sem farda não tem preleção. Vestiário, rápido.")
		return
	if Combate.armas_cauteladas.is_empty():
		Interface.legenda(SARGENTO, "Cadê sua arma? Passa na armaria e volta.")
		return
	Quartel.marcar_chegada()
	var t: Dictionary = Quartel.proximo_turno()
	var atraso: int = Quartel.calcular_atraso()
	Quartel.preparo.atraso = atraso
	var bronca: String = Quartel.cobrar_atraso(atraso)
	var area := area_do_dia(t)
	var i: int = await Interface.escolher("Preleção — " + SARGENTO, _texto_prelecao(t, area, bronca),
		[{"texto": "Pronto. Anotar as placas", "dica": "Vão para a caderneta, no celular."}, {"texto": "Só ouvir"}])
	if not _jogando():
		return
	var p: Dictionary = Quartel.preparo
	p.prelecao = true
	p.turno = t
	p.area = area
	if i == 0:
		p.placas = procurados().map(func(f: Dictionary) -> String: return f.placa)
		Vida.mudar_atributo("percepcao", 0.2)
	Audio.tocar("papel", Jogo.jogador.global_position)
	# A equipe sai em forma na hora do turno; quem chegou atrasado ouve o resumo.
	var espera: int = maxi(5, t.inicio - Relogio.minutos)
	await Interface.transicao(func() -> void: Relogio.avancar(espera), "Preleção")


func _texto_prelecao(t: Dictionary, area: String, bronca: String) -> String:
	var l := PackedStringArray()
	if bronca != "":
		l.append(bronca)
	l.append("Área de hoje: %s." % nome_bairro(area))
	var ordem := bairros_por_crime()
	l.append("Mais ocorrência nos últimos dias: %s e %s." % [nome_bairro(ordem[0]), nome_bairro(ordem[1])])
	for r: Dictionary in Copom.reforcos_ativos():
		l.append("%s está com reforço de viatura." % r.nome)
	var lista := procurados()
	if lista.is_empty():
		l.append("Nenhum veículo novo na lista de roubo e furto.")
	else:
		l.append("Veículos na lista (%d):" % lista.size())
		for f: Dictionary in lista:
			l.append("   %s   %s" % [f.placa, descrever(f)])
	if t.posto == "blitz":
		l.append("Hoje é blitz, das 21h à 1h.")
	elif t.has("blitz_em") and t.posto == "patrulha":
		l.append("Às 21h a equipe apoia a blitz. Depois volta à patrulha.")
	l.append("Com você: %s." % _lista(Quartel.equipe.map(func(m: Dictionary) -> String:
		return "%s (%s%s)" % [m.nome, m.funcao, ", em permuta" if m.permuta else ""])))
	return "\n".join(l)


static func descrever(f: Dictionary) -> String:
	return "%s %s" % [nome_modelo(f), nome_cor(f)]


## "hatch", "picape", "SUV" (sigla fica em maiúscula).
static func nome_modelo(f: Dictionary) -> String:
	var tipos: Dictionary = Dados.ler("res://veiculos/dados/tipos.json")
	var nome: String = tipos.get(f.modelo, {}).get("nome", f.modelo)
	return nome if nome == nome.to_upper() else nome.to_lower()


## A cor concordando com o modelo: "hatch branco", "moto branca".
static func nome_cor(f: Dictionary) -> String:
	var cor := String(f.cor)
	return cor.trim_suffix("o") + "a" if f.modelo in ["moto", "pickup", "van"] and cor.ends_with("o") else cor


# --- Escala -----------------------------------------------------------------

func linhas_do_quadro() -> PackedStringArray:
	var r := PackedStringArray(["Escala " + Quartel.tipo_escala])
	for t: Dictionary in Quartel.escala.turnos_entre(Relogio.minutos - 720, Relogio.minutos + 12 * 1440).slice(0, 5):
		r.append(Quartel.escala.texto_turno(t))
	return r


func quadro_de_escala() -> void:
	var t: Dictionary = Quartel.proximo_turno()
	var vagas: Array = Quartel.escala.vagas_de_blitz(Relogio.minutos)
	var sem_vaga := ""
	if Relogio.minutos < Quartel.sem_extra_ate:
		sem_vaga = "Suspenso do serviço extra por falta."
	elif vagas.is_empty():
		sem_vaga = "Nenhuma noite de sexta ou sábado livre."
	var i: int = await Interface.escolher("Escala de serviço",
		"Escala %s.\nPróximo turno: %s." % [Quartel.tipo_escala, Quartel.escala.texto_turno(t)], [
			{"texto": "Ver o calendário do mês"}, {"texto": "Trocar de escala"},
			{"texto": "Pedir serviço extra na blitz", "dica": "Sexta ou sábado, 21h à 1h. R$ %d." % Quartel.VALOR_BLITZ, "bloqueada": sem_vaga},
			{"texto": "Voltar"}], 0.0, true)
	if not _jogando():
		return
	match i:
		0:
			var f: Control = Interface.folha("Escala de serviço", "57º BPM/M", 940.0, 860.0)
			f.corpo.add_child(Calendario.new())
			f.rodape.add_child(Estilo.botao("Fechar", Interface.fechar_painel))
			Interface.abrir_painel(f)
		1:
			await _trocar_escala()
		2:
			if sem_vaga == "":
				await _pedir_blitz(vagas)


func _trocar_escala() -> void:
	var tipos := ["12x36", "12x36", "12x24", "12x48", "24x48"]
	var noites := [false, true, null, null, null]
	var i: int = await Interface.escolher("Trocar de escala", "Vale a partir do próximo turno marcado.", [
		{"texto": "12x36 de dia", "dica": "7h às 19h, dia sim, dia não"},
		{"texto": "12x36 de noite", "dica": "19h às 7h, dia sim, dia não"},
		{"texto": "12x24", "dica": "Um turno de dia, o seguinte de noite"},
		{"texto": "12x48", "dica": "Dois dias de folga entre os turnos"},
		{"texto": "24x48", "dica": "Das 7h às 7h, a cada três dias"},
		{"texto": "Voltar"}], 0.0, true)
	if i < 0 or i >= tipos.size() or not _jogando():
		return
	var r: Dictionary = Quartel.mudar_escala(tipos[i], noites[i])
	if r.is_empty():
		Interface.notificar("Agora não dá: você já está escalado para o turno de hoje.")
		return
	Audio.tocar("carimbo", Jogo.jogador.global_position)
	var aviso := "Escala %s a partir de %s." % [tipos[i], Quartel.escala.texto_turno({"inicio": r.inicio,
		"fim": r.inicio + Quartel.ESCALAS[tipos[i]][0] * 60})]
	if r.extras_cancelados > 0:
		aviso += " Serviço extra que batia com ela foi cancelado."
	Interface.notificar(aviso, "bom")


func _pedir_blitz(vagas: Array) -> void:
	var opcoes := vagas.map(func(v: int) -> Dictionary:
		return {"texto": Quartel.escala.texto_turno({"inicio": v, "fim": v + 240})})
	opcoes.append({"texto": "Voltar"})
	var i: int = await Interface.escolher("Serviço extra", "Quem se inscreve e falta fica 30 dias sem poder pedir.", opcoes, 0.0, true)
	if i < 0 or i >= vagas.size() or not _jogando():
		return
	if Quartel.escala.acrescentar(vagas[i], vagas[i] + 240, "blitz", "voluntario"):
		Interface.notificar("Inscrito na blitz de %s." % Quartel.escala.texto_turno({"inicio": vagas[i], "fim": vagas[i] + 240}), "bom")


# --- Comando ----------------------------------------------------------------

func comando() -> void:
	var na_rocam: bool = Carreira.funcao == "rocam"
	var sem_folga := "Só fora do turno." if Quartel.em_servico else ""
	var sem_rocam := sem_folga
	if sem_rocam == "" and not na_rocam and not Carreira.pode_rocam():
		sem_rocam = "Precisa do curso, de pontos e de ter sido encarregado."
	var acoes := ["funcao", "cursos", "rocam", "dispensa", "cobertura", ""]
	var opcoes := [{"texto": "Perguntar o que falta para subir de função"}, {"texto": "Cursos e disciplina"},
		{"texto": "Voltar para a patrulha de viatura" if na_rocam else "Pedir vaga na ROCAM", "bloqueada": sem_rocam},
		{"texto": "Pedir dispensa do próximo turno", "bloqueada": sem_folga},
		{"texto": "Pedir para um colega cobrir o próximo turno", "bloqueada": sem_folga}, {"texto": "Voltar"}]
	var i: int = await Interface.escolher(TENENTE, "“Entra. Fala.”", opcoes, 0.0, true)
	if i < 0 or not _jogando() or opcoes[i].get("bloqueada", "") != "":
		return
	match acoes[i]:
		"funcao":
			Interface.legenda(TENENTE, _conselho(), 7.0)
		"cursos":
			await Carreira.abrir_comando()
		"rocam":
			if na_rocam:
				Carreira.sair_da_rocam()
			else:
				Carreira.entrar_na_rocam()
			Quartel.refazer_preparo()
			Interface.legenda(TENENTE, "Certo. Volta para a viatura." if na_rocam else "Fechado. No próximo turno você sai de moto.")
		"dispensa":
			_pedir_dispensa()
		"cobertura":
			await _pedir_cobertura()


func _conselho() -> String:
	match Quartel.funcao_no_turno():
		"P3":
			return "Você está no banco de trás para aprender. Atende bem as próximas ocorrências e passa para a frente."
		"P2":
			return "Mais algumas ocorrências bem resolvidas e eu te coloco para dirigir."
		"motorista":
			return "Dirige bem e fala melhor ainda no rádio. Encarregado é quem decide, não quem corre."
	return "Você já responde por uma equipe. Cuida do pessoal e pensa na ROCAM."


func _pedir_dispensa() -> void:
	var t: Dictionary = Quartel.proximo_turno()
	var agora: int = Relogio.minutos
	if t.motivo != "escala":
		Interface.legenda(TENENTE, "Esse turno você assumiu com alguém. Eu não mexo.")
	elif agora >= t.inicio:
		Interface.legenda(TENENTE, "Esse turno já começou.")
	elif Quartel.escala.contar("falta", agora, 30) > 0 or Quartel.escala.contar_atrasos(agora, 30) > 1:
		Interface.legenda(TENENTE, "Com essa ficha no mês? Não. Vai trabalhar.")
	elif Quartel.escala.dispensas.any(func(d: int) -> bool: return d > agora - 30 * 1440):
		Interface.legenda(TENENTE, "Já teve uma este mês.")
	elif Vida.atributo("disciplina") < 45.0:
		Interface.legenda(TENENTE, "Arruma sua conduta primeiro. Depois a gente fala de folga.")
	else:
		_dispensar(t)
		Interface.legenda(TENENTE, "Está dispensado do turno de %s. Uma por mês." % Quartel.escala.texto_turno(t), 6.0)


func _dispensar(t: Dictionary) -> void:
	Quartel.escala.dispensar(t.inicio)
	Quartel.refazer_preparo()


func _pedir_cobertura() -> void:
	var t: Dictionary = Quartel.proximo_turno()
	var gente: Array = Quartel.convivio.quem_cobre(t) if t.motivo == "escala" and Relogio.minutos < t.inicio else []
	if gente.is_empty():
		Interface.legenda(TENENTE, "Traz alguém que tope cobrir e eu assino. Hoje não tem ninguém.")
		return
	var opcoes := gente.map(func(id: String) -> Dictionary:
		return {"texto": Convivio.chamado(id), "dica": "Está te devendo uma" if Quartel.convivio.devendo.get(id, 0) > 0 else "Faz por amizade"})
	opcoes.append({"texto": "Voltar"})
	var i: int = await Interface.escolher("Cobertura", "Turno de %s." % Quartel.escala.texto_turno(t), opcoes, 0.0, true)
	if i < 0 or i >= gente.size() or not _jogando():
		return
	Quartel.convivio.cobrar_cobertura(gente[i])
	_dispensar(t)
	Interface.legenda(Convivio.chamado(gente[i]), "Deixa comigo. Descansa.")


# --- Rancho -----------------------------------------------------------------

func refeicoes_do_turno() -> int:
	return 1 if Quartel.turno_atual.fim - Quartel.turno_atual.inicio <= 720 else 3


func rancho() -> void:
	var em_servico: bool = Quartel.em_servico
	var ja := ""
	if em_servico and Quartel.turno_atual.refeicoes >= refeicoes_do_turno():
		ja = "Você já comeu neste turno."
	elif em_servico and not Ocorrencias.ativa.is_empty():
		ja = "Tem ocorrência esperando."
	var gente := gente_no_rancho()
	var i: int = await Interface.escolher("Rancho", "Mesa do canto livre.", [
		{"texto": "Comer com o pessoal", "dica": "Meia hora", "bloqueada": ja},
		{"texto": "Puxar conversa", "bloqueada": "" if not gente.is_empty() else "Não tem ninguém aqui."},
		{"texto": "Voltar"}], 0.0, true)
	if not _jogando():
		return
	if i == 0 and ja == "":
		if em_servico:
			Quartel.turno_atual.refeicoes += 1
			Quartel.turno_atual.pausa_ate = Relogio.minutos + 60
		await Vida.comer("rancho")
		if not _jogando():
			return
		if em_servico and Quartel.em_servico:
			Quartel.turno_atual.pausa_ate = 0
		Vida.mudar_estresse(-4.0)
		gente.shuffle()
		for id: String in gente.slice(0, 2):
			Convivio.mudar(id, 1.0)
	if i in [0, 1] and not gente.is_empty():
		var livres := gente.filter(func(id: String) -> bool: return Quartel.convivio.pode_conversar(id))
		await Quartel.convivio.conversar((livres if not livres.is_empty() else gente).pick_random(), "rancho")


# --- Pátio ------------------------------------------------------------------

func saida_patio() -> void:
	if not Jogo.jogador.fardado:
		Interface.notificar("Vista a farda antes de sair.")
		return
	if not Quartel.em_servico and Combate.armas_cauteladas.is_empty():
		Interface.notificar("Retire a arma antes de sair.")
		return
	Audio.tocar("porta", Jogo.jogador.global_position)
	if Quartel.em_servico:
		await Interface.transicao(func() -> void: Quartel.patrulha.voltar_ao_patio())
	else:
		await Interface.transicao(func() -> void: Quartel.patrulha.sair_do_patio())


# --- Caderneta (celular) ----------------------------------------------------

func criar_caderneta() -> Control:
	var v := Estilo.coluna(10)
	var t: Dictionary = Quartel.turno_atual if Quartel.em_servico else Quartel.preparo
	if t.get("area", "") == "":
		v.add_child(Estilo.texto("Nada anotado. A caderneta é preenchida na preleção.", "", true))
		return v
	v.add_child(Estilo.texto("Área: " + nome_bairro(t.area), "Forte", true))
	v.add_child(Estilo.texto("Placas da preleção", "Subtitulo"))
	if t.placas.is_empty():
		v.add_child(Estilo.texto("Você não anotou nenhuma.", "Nota", true))
	for placa: String in t.placas:
		var f: Dictionary = Veiculos.registro.get(placa, {})
		v.add_child(Estilo.texto(placa, "Mono"))
		if not f.is_empty():
			v.add_child(Estilo.texto(descrever(f) if f.situacao in ["roubado", "furtado"] else "Recuperado", "Nota", true))
	v.add_child(Estilo.texto("Equipe", "Subtitulo"))
	for m: Dictionary in Quartel.equipe:
		v.add_child(Estilo.texto("%s, %s" % [m.nome, m.funcao], "", true))
	return v


func _jogando() -> bool:
	return Jogo.estado == Jogo.Estado.JOGANDO and Jogo.jogador != null
