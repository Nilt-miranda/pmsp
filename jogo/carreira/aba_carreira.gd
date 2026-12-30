extends VBoxContainer
## Aba "Carreira" da ficha: função, o que falta, cursos, bairros e o histórico assinado.

const Estilo := preload("res://interface/estilo.gd")
const VISIVEIS := 40


func _ready() -> void:
	add_theme_constant_override("separation", 14)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var d := Carreira.dados()
	var f: Dictionary = d.funcoes[Carreira.funcao]
	var topo := Estilo.fileira(24)
	topo.add_child(Estilo.campo("Função", f.nome))
	topo.add_child(Estilo.campo("Pontos", str(Carreira.pontos), true))
	topo.add_child(Estilo.campo("Ocorrências", str(Carreira.ocorrencias_atendidas), true))
	topo.add_child(Estilo.campo("Comportamento", Carreira.disciplina.comportamento()))
	add_child(topo)
	if Carreira.situacao != "":
		add_child(Estilo.texto("%s até %s." % ["Detenção" if Carreira.situacao == "detido" else "Afastamento", Carreira.data_em(Carreira.detido_ate)], "Alerta", true))
	_proxima(d)
	_cursos(d)
	_bairros(d)
	_pendencias()
	_historico()


func _proxima(d: Dictionary) -> void:
	var p: Dictionary = Carreira.proxima_funcao()
	if p.is_empty():
		return
	add_child(Estilo.texto("Próxima função: %s" % d.funcoes[p.id].nome, "Subtitulo"))
	add_child(Estilo.texto(d.funcoes[p.id].resumo, "Nota", true))
	if p.faltas.is_empty():
		add_child(Estilo.texto("Tudo pronto. Sai no fim do próximo turno.", "", true))
	for t: String in p.faltas:
		add_child(Estilo.texto("Falta: " + t, "", true))


func _cursos(d: Dictionary) -> void:
	add_child(Estilo.texto("Cursos", "Subtitulo"))
	for id: String in d.cursos:
		var estado := "concluído"
		if not Carreira.cursos[id]:
			var falta: String = Carreira.falta_curso(id)
			estado = "inscrição no comando do batalhão" if falta == "" else falta.left(1).to_lower() + falta.substr(1).trim_suffix(".")
		add_child(Estilo.texto("%s: %s" % [d.cursos[id].nome, estado], "", true))


func _bairros(d: Dictionary) -> void:
	add_child(Estilo.texto("Nos bairros", "Subtitulo"))
	for id: String in Carreira.reputacao:
		var linha := Estilo.fileira(24)
		linha.add_child(Estilo.campo(Dados.mapa().bairros[id].nome, Carreira.palavra(d.palavras_reputacao, Carreira.reputacao[id])))
		linha.add_child(Estilo.campo("Seu rosto por lá", Carreira.palavra(d.palavras_exposicao, Carreira.exposicao[id])))
		add_child(linha)


func _pendencias() -> void:
	var t := []
	for p: Dictionary in Carreira.disciplina.processos:
		t.append("Defesa pendente no batalhão até %s: %s." % [Carreira.data_em(p.prazo), p.motivo])
	for a: Dictionary in Carreira.disciplina.apuracoes:
		t.append("Corregedoria decide até %s: %s." % [Carreira.data_em(a.fim), a.motivo])
	if t.is_empty():
		return
	add_child(Estilo.texto("Em aberto", "Subtitulo"))
	for x: String in t:
		add_child(Estilo.texto(x, "Alerta", true))


func _historico() -> void:
	add_child(Estilo.texto("Histórico", "Subtitulo"))
	if Carreira.historico.is_empty():
		add_child(Estilo.texto("Ficha em branco. O primeiro turno começa a escrever.", "Nota", true))
		return
	var tabela := GridContainer.new()
	tabela.columns = 3
	tabela.add_theme_constant_override("h_separation", 24)
	tabela.add_theme_constant_override("v_separation", 6)
	var ultimos: Array = Carreira.historico.slice(-VISIVEIS)
	ultimos.reverse()
	for h: Dictionary in ultimos:
		tabela.add_child(Estilo.texto(Carreira.data_em(h.quando), "Mono"))
		tabela.add_child(Estilo.texto(h.texto, "", true))
		tabela.add_child(Estilo.texto("%+d" % int(h.pontos) if int(h.pontos) != 0 else "", "Mono"))
	add_child(tabela)
