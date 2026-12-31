extends "res://carreira/lugar.gd"
## Bar do Tonhão: amigos de folga, sinuca, bebida com consequência e o risco de ser reconhecido à paisana.

const DADOS := "res://carreira/dados/bar.json"
const Sinuca := preload("res://carreira/sinuca.gd")
const LIMITE_VOLANTE := 0.05
const CHEIO := 6.0
const RESSACA := 4.0
const BAIRRO := "vila_operaria"

## Em doses; o corpo elimina uma por hora.
var alcool := 0.0
var pico := 0.0
var pico_em := 0
var mesa: Array = [] ## amigos presentes: {id, nome, completo, idade, genero, relacao: chave em Carreira}
var _reconhecido_hoje := -1
var _papo_em := -9999
var _entrou_em := 0
## Em teste: resultado da sinuca sem abrir a tela.
var resultado_teste := ""


func _ready() -> void:
	lugar = "bar"


func textos() -> Dictionary:
	return Dados.ler(DADOS)


func novo_jogo() -> void:
	soltar()
	alcool = 0.0
	pico = 0.0
	pico_em = 0
	mesa = []
	_reconhecido_hoje = -1
	_papo_em = -9999
	_entrou_em = 0


func exportar() -> Dictionary:
	return {"alcool": alcool, "pico": pico, "pico_em": pico_em, "reconhecido": _reconhecido_hoje, "papo_em": _papo_em}


func importar(d: Dictionary) -> void:
	soltar()
	alcool = float(d.get("alcool", 0.0))
	pico = float(d.get("pico", 0.0))
	pico_em = int(d.get("pico_em", 0))
	mesa = []
	_reconhecido_hoje = int(d.get("reconhecido", -1))
	_papo_em = int(d.get("papo_em", -9999))
	_entrou_em = Relogio.minutos


# ---------- Bebida ----------

func pode_dirigir() -> bool:
	return alcool <= LIMITE_VOLANTE


func beber(doses: float) -> void:
	if alcool <= 0.0:
		pico = 0.0
	alcool += doses
	if alcool > pico:
		pico = alcool
		pico_em = Relogio.minutos
	if alcool >= CHEIO:
		Interface.notificar(textos().bebado, "ruim")


func minuto() -> void:
	alcool = maxf(0.0, alcool - 1.0 / 60.0)


## Quem pega serviço ainda com bebida responde por isso; quem exagerou na véspera trabalha moído.
func ao_iniciar_servico() -> void:
	var t: Dictionary = textos().turno
	if alcool > 0.3:
		Carreira.punir("media", t.motivo)
		Vida.mudar_energia(-12.0)
	elif pico >= RESSACA and Relogio.minutos - pico_em < 14 * 60:
		Vida.mudar_energia(-15.0)
		Vida.mudar_estresse(6.0)
		Interface.notificar(t.ressaca, "ruim")
	pico = alcool


# ---------- Entrar ----------

func ao_entrar() -> void:
	soltar()
	_entrou_em = Relogio.minutos
	por_pessoa(textos().dono, "atendente")
	_chamar_amigos()
	ligar("balcao", func() -> String: return "Falar com Tonhão", _balcao)
	ligar("mesa_1", _texto_mesa, _sentar)
	ligar("mesa_2", func() -> String: return "Sentar um pouco", _sozinho)
	ligar("sinuca", func() -> String: return "Jogar sinuca: ficha %s" % Carreira.reais(textos().ficha_sinuca), _jogar)
	dizer(textos().dono, textos().saudacoes.pick_random())


## Amigos só aparecem no fim do dia, e só quem está de folga.
func _chamar_amigos() -> void:
	mesa = []
	if not Relogio.entre(16.0, 3.0) or Quartel.em_servico:
		return
	var possiveis: Array = []
	for c: Dictionary in Quartel.colegas_de_folga():
		if Carreira.relacao("colega_" + c.id) >= 0.0:
			possiveis.append({"id": "colega_" + c.id, "nome": c.guerra, "completo": c.nome, "idade": c.idade, "genero": c.genero, "relacao": "colega_" + c.id})
	possiveis.shuffle()
	var civis: Array = textos().amigos.duplicate(true)
	civis.shuffle()
	mesa = possiveis.slice(0, 1 + randi() % 2)
	if mesa.is_empty() or randf() < 0.7:
		var a: Dictionary = civis[0]
		a.relacao = "amigo_" + a.id
		mesa.append(a)
	mesa = mesa.slice(0, 2)
	for i in mesa.size():
		var p: Dictionary = mesa[i].duplicate()
		p.papel = "civil"
		var n := por_pessoa(p, "mesa_1")
		if n != null:
			sentar(n, assento("mesa_1", i))


# ---------- Balcão ----------

func _balcao() -> void:
	var t := textos()
	var g: int = Carreira.geracao
	var seco: bool = Jogo.jogador.fardado or Quartel.em_servico
	var opcoes: Array = t.cardapio.map(func(x: Dictionary) -> Dictionary:
		var trava := ""
		if x.has("alcool") and seco:
			trava = "De serviço ou de farda, não."
		elif float(x.preco) > Vida.dinheiro:
			trava = "Falta dinheiro."
		return {"texto": x.nome, "dica": Carreira.reais(x.preco), "bloqueada": trava})
	var i: int = await Interface.escolher(t.dono.nome, t.fardado if seco else "“O que vai ser?”", opcoes, 0.0, true)
	if i < 0 or not Carreira.vale(g):
		return
	var item: Dictionary = t.cardapio[i]
	if item.has("alcool") and seco:
		dizer(t.dono, t.fardado)
		return
	if item.has("alcool") and alcool >= CHEIO:
		dizer(t.dono, t.cheio)
		return
	if not Vida.pagar(float(item.preco), "Bar do Tonhão"):
		return
	Audio.tocar("xicara", Jogo.jogador.global_position)
	Carreira.mudar_relacao("tonhao", 0.5)
	await consumir(item)
	if Carreira.vale(g) and item.has("alcool"):
		beber(float(item.alcool))


# ---------- Mesa ----------

func _nomes() -> String:
	return " e ".join(mesa.map(func(a: Dictionary) -> String: return a.nome))


func _texto_mesa() -> String:
	return "Sentar com %s" % _nomes() if not mesa.is_empty() else "Sentar um pouco"


func _sozinho() -> void:
	await Interface.transicao(func() -> void: Relogio.avancar(15), "Quinze minutos sem pressa")
	Vida.mudar_estresse(-3.0)


func _sentar() -> void:
	if mesa.is_empty():
		await _sozinho()
		return
	var t := textos()
	var g: int = Carreira.geracao
	var rodada := 13.0 * mesa.size() + 7.0
	var seco: bool = Jogo.jogador.fardado or Quartel.em_servico
	var i: int = await Interface.escolher(_nomes(), "Tem uma cadeira vaga.", [
		{"texto": "Jogar conversa fora", "dica": "Quarenta minutos."},
		{"texto": "Pagar uma rodada e tomar guaraná", "dica": Carreira.reais(rodada), "bloqueada": "" if Vida.dinheiro >= rodada else "Falta dinheiro."},
		{"texto": "Pagar uma rodada e beber junto", "dica": Carreira.reais(rodada), "bloqueada": "De serviço ou de farda, não." if seco else "" if Vida.dinheiro >= rodada else "Falta dinheiro."}], 0.0, true)
	if i < 0 or not Carreira.vale(g):
		return
	var a: Dictionary = mesa.pick_random()
	if i > 0:
		if not Vida.pagar(rodada, "Rodada no Tonhão"):
			return
		Audio.tocar("talher", Jogo.jogador.global_position)
	await Interface.transicao(func() -> void: Relogio.avancar(40), "Quarenta minutos depois")
	if not Carreira.vale(g):
		return
	# Conversa repetida na mesma noite ainda relaxa, mas não aproxima mais.
	var fresca := Relogio.minutos - _papo_em > 300
	_papo_em = Relogio.minutos
	for m: Dictionary in mesa:
		Carreira.mudar_relacao(m.relacao, (2.0 if fresca else 0.0) + (1.5 if i > 0 else 0.0))
	Vida.mudar_estresse(-9.0 if fresca else -4.0)
	if i == 2:
		beber(1.5)
	dizer(a, (t.rodada if i > 0 else t.papos.pick_random()).format({"nome": a.nome}), 6.0)


# ---------- Sinuca ----------

func _jogar() -> void:
	var t := textos()
	var g: int = Carreira.geracao
	if not Vida.pagar(float(t.ficha_sinuca), "Ficha da sinuca"):
		return
	var contra: Dictionary = mesa.pick_random() if not mesa.is_empty() else {"nome": t.dono.nome, "relacao": "tonhao"}
	var r := await _partida(contra.nome, 0.8 if mesa.is_empty() else 0.45)
	if not Carreira.vale(g) or r == "largou":
		return
	Relogio.avancar(10)
	Carreira.mudar_relacao(contra.relacao, 1.0)
	Vida.mudar_estresse(-7.0 if r == "venceu" else -4.0)
	Interface.legenda("", (t.sinuca.vitoria if r == "venceu" else t.sinuca.derrota).format({"nome": contra.nome}), 5.0)


func _partida(nome: String, habilidade: float) -> String:
	if resultado_teste != "":
		await get_tree().process_frame
		return resultado_teste
	var s := Sinuca.new(nome, habilidade)
	Interface.abrir_painel(s)
	var r: String = await s.terminou
	if is_instance_valid(s) and not s.is_queued_for_deletion():
		Interface.fechar_painel()
	return r


# ---------- Reconhecido ----------

## Quem está de folga e à paisana pode ser reconhecido; quanto mais exposto no bairro, mais cedo.
func chance_por_minuto() -> float:
	var e: float = maxf(Carreira.exposicao[BAIRRO], Carreira.nivel_exposicao() * 0.6)
	return clampf((e - 20.0) / 80.0, 0.0, 1.0) * 0.03


## Chamado a cada minuto com o jogador livre dentro do bar.
func tratar(g: int) -> bool:
	if not dentro() or Jogo.jogador.fardado or _reconhecido_hoje == Relogio.dia() or Relogio.minutos - _entrou_em < 5:
		return false
	if randf() >= chance_por_minuto():
		return false
	await reconhecer(g)
	return true


func reconhecer(g: int) -> void:
	_reconhecido_hoje = Relogio.dia()
	var t: Dictionary = textos().reconhecido
	var amigo := _amigo_disponivel()
	Audio.tocar("notificacao_ruim")
	var i: int = await Interface.escolher(t.titulo, t.textos.pick_random(), [
		{"texto": t.sair, "dica": t.sair_dica},
		{"texto": t.ligar.format({"nome": amigo.get("nome", "um amigo")}), "dica": t.ligar_dica, "bloqueada": t.ligar_sem if amigo.is_empty() else ""},
		{"texto": t.policia, "dica": t.policia_dica},
		{"texto": t.encarar, "dica": t.encarar_dica}])
	if not Carreira.vale(g):
		return
	Vida.mudar_estresse(5.0)
	match i:
		1:
			await _ligar(amigo, g)
		2:
			var minutos: int = randi_range(6, 14)
			await Interface.transicao(func() -> void: Relogio.avancar(minutos), "%d minutos olhando a porta" % minutos)
			Carreira.mudar_exposicao(BAIRRO, 5.0)
			Interface.legenda("", t.r_policia.format({"minutos": minutos}), 6.0)
		3:
			await _encarar(g)
		_:
			var seguido := randf() < Carreira.nivel_exposicao() / 200.0
			Mundo.sair_interior()
			Carreira.mudar_exposicao(BAIRRO, 2.0 if seguido else -2.0)
			Interface.legenda("", t.r_sair_seguido if seguido else t.r_sair, 6.0)


## Quem atende depende da relação: o melhor amigo que não esteja já na mesa.
func _amigo_disponivel() -> Dictionary:
	var melhor := {}
	for c: Dictionary in Quartel.colegas_de_folga():
		var r: float = Carreira.relacao("colega_" + c.id)
		if r >= 10.0 and (melhor.is_empty() or r > melhor.forca):
			melhor = {"nome": c.guerra, "relacao": "colega_" + c.id, "forca": r}
	if melhor.is_empty():
		var a: Dictionary = textos().amigos[0]
		melhor = {"nome": a.nome, "relacao": "amigo_" + a.id, "forca": 15.0 + Carreira.relacao("amigo_" + a.id)}
	return melhor


func _ligar(amigo: Dictionary, g: int) -> void:
	var t: Dictionary = textos().reconhecido
	Audio.tocar("celular_toque")
	if randf() < clampf(0.45 + float(amigo.forca) / 100.0, 0.2, 0.95):
		await Interface.transicao(func() -> void: Relogio.avancar(15), "Quinze minutos")
		if not Carreira.vale(g):
			return
		Carreira.mudar_relacao(amigo.relacao, 1.0)
		Carreira.mudar_exposicao(BAIRRO, -1.0)
		Interface.legenda("", t.r_ligar.format({"nome": amigo.nome}), 6.0)
	else:
		Interface.legenda("", t.r_ligar_nao, 5.0)
		Vida.mudar_estresse(6.0)


func _encarar(g: int) -> void:
	var t: Dictionary = textos().reconhecido
	var calma := clampf((Vida.atributo("comunicacao") + Vida.atributo("controle_emocional")) / 220.0 - alcool * 0.08 - Vida.estresse / 400.0, 0.05, 0.85)
	if randf() < calma:
		Interface.legenda("", t.r_encarar_calmo, 6.0)
		Carreira.mudar_exposicao(BAIRRO, 2.0)
		return
	Interface.legenda("", t.r_encarar_briga, 4.0)
	Audio.tocar("queda")
	var brigao := _por_brigao()
	if brigao != null:
		await Combate.lutar(brigao)
		if not Carreira.vale(g):
			return
	Carreira.mudar_exposicao(BAIRRO, 9.0)
	Carreira.mudar_reputacao(BAIRRO, -4.0)
	Carreira.punir("leve", t.motivo)


func _por_brigao() -> Node3D:
	var m := marcador("mesa_2")
	if m == null:
		return null
	var f: Dictionary = Populacao.nova_ficha("civil")
	f.merge({"genero": "m", "idade": 34, "temperamento": "agressivo", "armado": "", "embriaguez": 0.4, "reacao_forcada": "reagiu", "conhece_jogador": true}, true)
	return Populacao.criar(f, m.global_position, "carreira")
