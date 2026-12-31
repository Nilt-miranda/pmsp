extends Node
## Disciplina: comunicação, ouvida com o sargento, sanção, detenção no batalhão, Corregedoria e expulsão. Filho de Carreira.

const DADOS := "res://carreira/dados/disciplina.json"
const DIA := 1440
const PRAZO_OUVIDA := 3 * DIA
const REPETIDA := 10 ## minutos: a mesma queixa em seguida é um fato só
const PESO := {"leve": 1.0, "media": 2.0, "grave": 3.0, "gravissima": 4.0}
const GRAVIDADE_DA_SANCAO := {"arquivado": 0, "advertencia": 1, "repreensao": 2, "detencao": 4, "afastamento": 5}

## Aguardando defesa: {id, gravidade, motivo, bairro, aberto, prazo, equipe: [ids]}
var processos: Array = []
## Corregedoria: {id, motivo, fim, ouvida: minuto (0 = já falou), prova: 0..1, afasta, confessou}
var apuracoes: Array = []
## Decididas: {quando, sancao, gravidade, motivo, dias}
var sancoes: Array = []
var _seq := 0


func textos() -> Dictionary:
	return Dados.ler(DADOS)


func novo_jogo() -> void:
	processos = []
	apuracoes = []
	sancoes = []
	_seq = 0


func exportar() -> Dictionary:
	return {"processos": processos, "apuracoes": apuracoes, "sancoes": sancoes, "seq": _seq}


func importar(d: Dictionary) -> void:
	processos = Carreira.com_inteiros(d.get("processos", []), ["id", "aberto", "prazo"])
	apuracoes = Carreira.com_inteiros(d.get("apuracoes", []), ["id", "fim", "ouvida"])
	sancoes = Carreira.com_inteiros(d.get("sancoes", []), ["quando", "dias"])
	_seq = int(d.get("seq", 0))


# ---------- Abrir ----------

## Devolve falso quando é a mesma queixa de agora há pouco.
func comunicar(gravidade: String, motivo: String) -> bool:
	for p: Dictionary in processos:
		if p.motivo == motivo and Relogio.minutos - int(p.aberto) < REPETIDA:
			return false
	if gravidade == "gravissima":
		abrir_apuracao(motivo, 0.6, true)
		return true
	_seq += 1
	var ids := Quartel.equipe.map(func(m: Dictionary) -> String: return m.id)
	processos.append({"id": _seq, "gravidade": gravidade, "motivo": motivo, "aberto": Relogio.minutos,
		"prazo": Relogio.minutos + PRAZO_OUVIDA, "equipe": ids, "bairro": _bairro_agora()})
	var t: Dictionary = textos().comunicacao
	Interface.notificar(t.aviso.format({"motivo": _minusculo(motivo), "pontos": int(Carreira.dados().punicoes[gravidade]),
		"quando": t.em_servico if Quartel.em_servico else t.de_folga.format({"prazo": Carreira.data_em(Relogio.minutos + PRAZO_OUVIDA)})}), "ruim")
	return true


func _bairro_agora() -> String:
	if Mundo.em_interior() or not is_instance_valid(Jogo.jogador):
		return ""
	return Mundo.bairro_em(Jogo.jogador.global_position)


## O que aconteceu, quando e onde, em linguagem direta: abre a ouvida antes da fala do sargento.
func resumo(p: Dictionary) -> String:
	var bairros: Dictionary = Dados.mapa().bairros
	var onde: String = p.get("bairro", "")
	return textos().comunicacao.resumo.format({"motivo": _minusculo(p.motivo), "quando": Carreira.data_em(int(p.aberto)),
		"onde": ", " + bairros[onde].nome if bairros.has(onde) else ""})


## prova: 0 a 1, o quanto a Corregedoria consegue demonstrar. afasta: fora da rua até a decisão.
func abrir_apuracao(motivo: String, prova: float, afasta: bool, confessou: bool = false) -> void:
	for a: Dictionary in apuracoes:
		if a.motivo == motivo:
			a.prova = clampf(maxf(a.prova, prova) + 0.1, 0.0, 0.95)
			return
	_seq += 1
	var fim := Relogio.minutos + randi_range(3, 6) * DIA
	apuracoes.append({"id": _seq, "motivo": motivo, "fim": fim, "ouvida": 0 if confessou else Relogio.minutos + randi_range(20, 40) * 60,
		"prova": clampf(prova, 0.05, 0.95), "afasta": afasta, "confessou": confessou})
	Carreira.registrar("disciplina", textos().corregedoria.aviso.format({"motivo": motivo}))
	var aviso: String = textos().corregedoria.aviso.format({"motivo": _minusculo(motivo)})
	if afasta:
		aviso += " " + textos().corregedoria.aviso_afasta.format({"ate": Carreira.data_em(fim)})
	Interface.notificar(aviso, "ruim")
	if afasta:
		Carreira.impedir("afastado", fim)
		_sancionar("afastamento", "gravissima", motivo, ceili(float(fim - Relogio.minutos) / DIA))


# ---------- Andamento ----------

## Chamado a cada minuto por Carreira quando o jogador está livre. Devolve verdadeiro se abriu alguma conversa.
func tratar(g: int) -> bool:
	for a: Dictionary in apuracoes:
		if int(a.ouvida) > 0 and Relogio.minutos >= int(a.ouvida) and not Quartel.em_servico:
			await _ouvida_corregedoria(a, g)
			return true
	# Ninguém é chamado para uma ouvida ao volante: só a pé e dentro do batalhão.
	if not processos.is_empty() and _no_batalhao() and not Quartel.em_servico and Jogo.jogador.veiculo == null:
		await ouvir(processos[0], g)
		return true
	return false


## Prazos que correm mesmo com o jogador ocupado.
func vencer_prazos() -> void:
	for a: Dictionary in apuracoes.duplicate():
		if Relogio.minutos >= int(a.fim):
			_decidir_apuracao(a)
			if Jogo.estado == Jogo.Estado.FIM:
				return
	if Quartel.em_servico:
		return
	for p: Dictionary in processos.duplicate():
		if Relogio.minutos >= int(p.prazo):
			processos.erase(p)
			var r := _sancao_por_peso(_peso(p) + 0.3)
			Interface.notificar(textos().revelia.format({"sancao": nome_sancao(r.sancao, r.dias)}), "ruim")
			_aplicar(p, r)


func _no_batalhao() -> bool:
	return Mundo.em_interior() and Mundo.interior_atual == "batalhao"


## Punições de verdade nos últimos dias (orientação verbal não conta).
func reincidencia(dias: int = 30) -> int:
	return sancoes.filter(func(s: Dictionary) -> bool:
		return s.sancao != "arquivado" and Relogio.minutos - int(s.quando) < dias * DIA).size()


func _peso(p: Dictionary) -> float:
	var n := reincidencia()
	return float(PESO[p.gravidade]) + (1.0 if n >= 3 else 0.5 if n >= 1 else 0.0)


## Conversa com o sargento: a defesa do jogador muda o peso da sanção.
func ouvir(p: Dictionary, g: int) -> void:
	var t: Dictionary = textos().ouvida
	var texto: String = t.abertura.pick_random().format({"motivo": _minusculo(p.motivo)})
	if reincidencia() > 0:
		texto = t.reincidente + " " + texto
	texto = resumo(p) + "\n\n" + texto
	var opcoes := [{"texto": t.opcoes.verdade, "dica": t.dica_verdade}]
	var acoes := ["verdade"]
	for id: String in p.equipe.slice(0, 3):
		var c := _colega(id)
		if not c.is_empty():
			opcoes.append({"texto": t.opcoes.testemunha.format({"nome": _chamado(c)}), "dica": Carreira.palavra(t.relacao, Carreira.relacao("colega_" + id))})
			acoes.append(id)
	opcoes.append({"texto": t.opcoes.contestar, "dica": t.dica_contestar})
	opcoes.append({"texto": t.opcoes.calar})
	acoes.append_array(["contestar", "calar"])
	var i: int = await Interface.escolher(t.quem + ", comunicação disciplinar", texto, opcoes)
	if not Carreira.vale(g):
		return
	var peso := _peso(p)
	var fala := ""
	match acoes[i] if i >= 0 else "calar":
		"verdade":
			peso -= 1.0 if p.gravidade != "grave" and reincidencia() == 0 else 0.5
			Vida.mudar_atributo("disciplina", 0.5)
			fala = t.verdade.pick_random()
		"contestar":
			var chance := clampf(0.12 + Vida.atributo("comunicacao") / 100.0 * 0.6, 0.1, 0.75)
			var colou := randf() < chance
			peso += -0.9 if colou else 0.7
			fala = (t.contestar_boa if colou else t.contestar_ruim).pick_random()
		"calar":
			fala = t.calar.pick_random()
		var id:
			var r := testemunho(id)
			peso += float(r.peso)
			fala = t[r.fala].pick_random().format({"nome": _chamado(_colega(id)), "guerra": Jogo.nome_guerra.capitalize()})
	processos.erase(p)
	Interface.legenda(t.quem if not fala.contains(": “") else "", fala, 5.0)
	await get_tree().create_timer(2.5).timeout
	if not Carreira.vale(g):
		return
	var s := _sancao_por_peso(peso)
	Audio.tocar("carimbo")
	Interface.legenda(t.quem, textos().decisao[s.sancao].format({"dias": dias_texto(s.dias)}), 6.0)
	_aplicar(p, s)


## O que o colega diz depende de como vocês se dão. Pedir gasta um pouco do crédito.
func testemunho(id: String) -> Dictionary:
	var rel: float = Carreira.relacao("colega_" + id)
	Carreira.mudar_relacao("colega_" + id, -2.0)
	var sorte := randf()
	if rel < -10.0 and sorte < 0.7:
		return {"peso": 0.6, "fala": "testemunha_ruim"}
	if sorte < clampf(0.35 + rel / 80.0, 0.0, 0.95):
		return {"peso": -1.2 if rel >= 40.0 else -0.8, "fala": "testemunha_boa"}
	return {"peso": 0.0, "fala": "testemunha_neutra"}


func _sancao_por_peso(peso: float) -> Dictionary:
	if peso < 0.7:
		return {"sancao": "arquivado", "dias": 0}
	if peso < 1.6:
		return {"sancao": "advertencia", "dias": 0}
	if peso < 2.4:
		return {"sancao": "repreensao", "dias": 0}
	if peso < 3.9:
		return {"sancao": "detencao", "dias": clampi(1 + int((peso - 2.4) / 0.35), 1, 5)}
	return {"sancao": "afastamento", "dias": 0}


func _aplicar(p: Dictionary, s: Dictionary) -> void:
	if s.sancao == "afastamento":
		abrir_apuracao(p.motivo, 0.45, true)
		return
	if s.sancao == "detencao":
		Carreira.impedir("detido", Relogio.minutos + int(s.dias) * DIA)
	_sancionar(s.sancao, p.gravidade, p.motivo, int(s.dias))


func _sancionar(sancao: String, gravidade: String, motivo: String, dias: int) -> void:
	sancoes.append({"quando": Relogio.minutos, "sancao": sancao, "gravidade": gravidade, "motivo": motivo, "dias": dias})
	Carreira.registrar("disciplina", "%s. %s" % [nome_sancao(sancao, dias), motivo])
	Eventos.punicao_aplicada.emit({"gravidade": gravidade, "motivo": motivo, "sancao": sancao, "dias": dias, "ate": Carreira.detido_ate})


# ---------- Corregedoria ----------

func _ouvida_corregedoria(a: Dictionary, g: int) -> void:
	var t: Dictionary = textos().corregedoria
	Audio.tocar("celular_toque")
	var opcoes := []
	for o: Dictionary in t.opcoes:
		var sem: bool = o.id == "advogado" and Vida.dinheiro < float(t.custas)
		opcoes.append({"texto": o.texto, "dica": o.dica, "bloqueada": "Falta dinheiro." if sem else ""})
	var i: int = await Interface.escolher(t.quem, t.chamada.format({"motivo": _minusculo(a.motivo)}), opcoes)
	if not Carreira.vale(g):
		return
	a.ouvida = 0
	var fala: String = t.resposta.verdade
	match t.opcoes[i].id if i >= 0 else "verdade":
		"verdade":
			a.prova = clampf(a.prova - 0.15, 0.05, 0.95)
			a.confessou = a.prova > 0.4
		"advogado":
			if Vida.pagar(float(t.custas), "Custas do advogado"):
				a.prova = clampf(a.prova - 0.25, 0.05, 0.95)
				fala = t.resposta.advogado
		"negar":
			var colou: bool = randf() > a.prova
			a.prova = clampf(a.prova + (-0.2 if colou else 0.2), 0.05, 0.95)
			fala = t.resposta.negar_boa if colou else t.resposta.negar_ruim
	Vida.mudar_estresse(8.0)
	Interface.legenda(t.quem, fala, 6.0)


func _decidir_apuracao(a: Dictionary) -> void:
	apuracoes.erase(a)
	var t: Dictionary = textos().corregedoria
	var sorte := randf()
	if a.afasta and Carreira.situacao == "afastado":
		Carreira.liberar()
	# Quem confessa não é expulso: cumpre detenção.
	if sorte < a.prova * 0.55 and not a.confessou:
		var motivo: String = t.expulso.format({"motivo": _minusculo(a.motivo)})
		_sancionar("expulsao", "gravissima", a.motivo, 0)
		Jogo.terminar(motivo)
	elif sorte < a.prova or a.confessou:
		var dias := randi_range(3, 5) if a.confessou else randi_range(5, 8)
		Interface.notificar(t.punida.format({"motivo": a.motivo, "dias": dias_texto(dias)}), "ruim")
		Carreira.impedir("detido", Relogio.minutos + dias * DIA)
		_sancionar("detencao", "gravissima", a.motivo, dias)
	else:
		Interface.notificar(t.arquivada.format({"motivo": a.motivo}), "bom")
		_sancionar("arquivado", "gravissima", a.motivo, 0)


# ---------- Detenção ----------

## Leva o jogador à cela e deixa ele gastar as horas. Termina quando a detenção acaba.
func cumprir(g: int) -> void:
	var t: Dictionary = textos().detencao
	Jogo.travar("detencao")
	await Interface.transicao(func() -> void: _levar("cela"), "Batalhão, ala da detenção")
	if not Carreira.vale(g):
		return
	Audio.tocar("portao")
	var texto: String = t.chegada
	while Carreira.situacao == "detido" and Relogio.minutos < Carreira.detido_ate:
		var opcoes := []
		for a: Dictionary in t.atividades:
			opcoes.append({"texto": a.texto, "dica": "1 hora" if int(a.horas) == 1 else "%d horas" % int(a.horas)})
		opcoes.append({"texto": t.resto})
		var i: int = await Interface.escolher(t.titulo, "%s\n%s, %s. %s." % [texto, Relogio.texto_data(), Relogio.texto_hora(),
			_falta_texto(Carreira.detido_ate - Relogio.minutos)], opcoes)
		if not Carreira.vale(g):
			Jogo.destravar("detencao")
			return
		if i < 0 or i >= t.atividades.size():
			await Interface.transicao(func() -> void: _passar(Carreira.detido_ate - Relogio.minutos), "Dias depois")
		else:
			var a: Dictionary = t.atividades[i]
			var quanto := mini(int(a.horas) * 60, Carreira.detido_ate - Relogio.minutos)
			await Interface.transicao(func() -> void: _passar(quanto))
			_efeito(a)
			texto = a.falas.pick_random()
			if Vida.fome < 45.0:
				_refeicao()
				texto += " " + t.refeicao
		if not Carreira.vale(g):
			Jogo.destravar("detencao")
			return
	Carreira.liberar()
	Vida.tomou_banho()
	Audio.tocar("portao")
	await Interface.transicao(func() -> void: _levar("cadeia"), t.saida)
	Jogo.destravar("detencao")


## Passa o tempo em pedaços, com refeição, para a fome não derrubar quem escolhe esperar.
func _passar(minutos: int) -> void:
	while minutos > 0:
		var parte := mini(minutos, 360)
		Relogio.avancar(parte)
		minutos -= parte
		if Vida.fome < 40.0:
			_refeicao()
		if Vida.energia < 35.0:
			Vida.mudar_energia(45.0)


func _refeicao() -> void:
	Vida.comer("rancho", false)


func _efeito(a: Dictionary) -> void:
	if a.has("atributo"):
		Vida.mudar_atributo(a.atributo, float(a.ganho))
	Vida.mudar_energia(float(a.get("energia", 0.0)))
	Vida.mudar_estresse(float(a.get("estresse", 0.0)))


func _levar(ponto: String) -> void:
	var j := Jogo.jogador
	if j.veiculo != null:
		j.veiculo.sair(j)
	Mundo.entrar_interior("batalhao")
	for cena: Node in Jogo.principal.interior.get_children():
		if not cena.is_queued_for_deletion() and cena.has_node("Pontos/" + ponto):
			j.teleportar(cena.get_node("Pontos/" + ponto).global_transform.orthonormalized())


# ---------- Palavras ----------

func nome_sancao(sancao: String, dias: int = 0) -> String:
	var n: String = textos().sancoes[sancao]
	return n if dias <= 0 else "%s, %s" % [n, dias_texto(dias)]


static func dias_texto(dias: int) -> String:
	return "1 dia" if dias == 1 else "%d dias" % dias


static func _falta_texto(minutos: int) -> String:
	if minutos >= 2 * DIA:
		return "Faltam %d dias" % roundi(float(minutos) / DIA)
	return "Falta 1 hora" if minutos < 90 else "Faltam %d horas" % roundi(minutos / 60.0)


## Só abaixa a inicial de palavra comum ("Atraso" → "atraso").
static func _minusculo(t: String) -> String:
	return t.left(1).to_lower() + t.substr(1)


func _colega(id: String) -> Dictionary:
	for c: Dictionary in Dados.ler("res://quartel/dados/colegas.json").colegas:
		if c.id == id:
			return c
	return {}


func _chamado(c: Dictionary) -> String:
	return "%s %s" % [c.grad, c.guerra]


## Classificação de comportamento que vai na ficha.
func comportamento() -> String:
	var soma := 0
	for s: Dictionary in sancoes:
		if Relogio.minutos - int(s.quando) < 60 * DIA:
			soma += int(GRAVIDADE_DA_SANCAO.get(s.sancao, 0))
	if soma == 0:
		return "Excelente" if Relogio.dia() >= 30 else "Bom"
	return "Bom" if soma <= 1 else "Regular" if soma <= 4 else "Mau"
