extends "res://carreira/lugar.gd"
## Padaria Estrela da Manhã. Pede no balcão, come ali ou na mesa, paga no caixa. A relação com seu Joaquim cresce devagar.

const DADOS := "res://carreira/dados/padaria.json"
const PRAZO_CALOTE := 2880 ## dois dias até ele ligar para o batalhão

var conta := 0.0 ## desta visita
var divida := 0.0 ## saiu sem pagar
var divida_desde := 0
var divida_denunciada := false
var prontos: Array = [] ## ids servidos e ainda não consumidos
var _dia_visita := -1
var _dia_oferta := -1
var _dia_conversa := -1
var _conversas: Array = [] ## índices já usados


func _ready() -> void:
	lugar = "padaria"


func textos() -> Dictionary:
	return Dados.ler(DADOS)


func novo_jogo() -> void:
	soltar()
	conta = 0.0
	divida = 0.0
	divida_desde = 0
	divida_denunciada = false
	prontos = []
	_dia_visita = -1
	_dia_oferta = -1
	_dia_conversa = -1
	_conversas = []


func exportar() -> Dictionary:
	return {"conta": conta, "divida": divida, "divida_desde": divida_desde, "divida_denunciada": divida_denunciada, "prontos": prontos,
		"dia_visita": _dia_visita, "dia_oferta": _dia_oferta, "dia_conversa": _dia_conversa, "conversas": _conversas}


func importar(d: Dictionary) -> void:
	soltar()
	conta = float(d.get("conta", 0.0))
	divida = float(d.get("divida", 0.0))
	divida_desde = int(d.get("divida_desde", 0))
	divida_denunciada = bool(d.get("divida_denunciada", false))
	prontos = d.get("prontos", [])
	_dia_visita = int(d.get("dia_visita", -1))
	_dia_oferta = int(d.get("dia_oferta", -1))
	_dia_conversa = int(d.get("dia_conversa", -1))
	_conversas = d.get("conversas", []).map(func(x: Variant) -> int: return int(x))


func relacao() -> float:
	return Carreira.relacao("joaquim")


## De madrugada quem atende é o sobrinho.
func dono_presente() -> bool:
	return Relogio.entre(5.0, 21.0)


func atendente() -> Dictionary:
	return textos().dono if dono_presente() else textos().noite


# ---------- Entrar e sair ----------

func ao_entrar() -> void:
	soltar()
	por_pessoa(atendente(), "atendente_balcao")
	if dono_presente():
		por_pessoa(textos().caixa, "atendente_caixa")
	ligar("balcao", _texto_balcao, _balcao)
	ligar("caixa", _texto_caixa, _pagar)
	for m: String in ["mesa_1", "mesa_2"]:
		ligar(m, func() -> String: return _texto_comer("Sentar"), func() -> void: await _comer(m))
	if _dia_visita != Relogio.dia():
		_dia_visita = Relogio.dia()
		if dono_presente() and divida <= 0.0:
			Carreira.mudar_relacao("joaquim", 1.5)
	dizer(atendente(), _cumprimento())


func _cumprimento() -> String:
	var t := textos()
	if divida > 0.0:
		return (t.cobranca if relacao() >= 0.0 else t.cobranca_seca).format({"valor": Carreira.reais(divida)})
	if not dono_presente():
		return t.papo_noite[0]
	var falas: Array = []
	for c: Dictionary in t.cumprimentos:
		if relacao() >= float(c.relacao):
			falas = c.falas
	return falas.pick_random()


func ao_sair() -> void:
	prontos = []
	if conta <= 0.0:
		return
	if divida <= 0.0:
		divida_desde = Relogio.minutos
		divida_denunciada = false
	divida += conta
	conta = 0.0
	# Freguês antigo ganha o benefício da dúvida; de farda pega pior.
	Carreira.mudar_relacao("joaquim", (-3.0 if relacao() >= 50.0 else -9.0) - (6.0 if Jogo.jogador.fardado else 0.0))
	Interface.notificar(textos().saiu_sem_pagar.format({"valor": Carreira.reais(divida)}), "ruim")


func hora() -> void:
	if divida > 0.0 and not divida_denunciada and Relogio.minutos - divida_desde >= PRAZO_CALOTE:
		divida_denunciada = true
		Carreira.mudar_relacao("joaquim", -15.0)
		Carreira.mudar_reputacao("jardim_palmeiras", -5.0)
		Carreira.punir("media", textos().motivo_denuncia)


# ---------- Balcão ----------

func _texto_balcao() -> String:
	return "Falar com %s" % atendente().nome


func _balcao() -> void:
	var g: int = Carreira.geracao
	var a := atendente()
	if dono_presente() and divida <= 0.0:
		await _oferecer()
		if not Carreira.vale(g):
			return
	var acoes := ["pedir", "conversar"]
	var opcoes := [{"texto": "Pedir"}, {"texto": "Conversar"}]
	if not prontos.is_empty():
		acoes.push_front("comer")
		opcoes.push_front({"texto": _texto_comer("Comer aqui")})
	acoes.append("")
	opcoes.append({"texto": "Só olhando"})
	var i: int = await Interface.escolher(a.nome, _situacao_da_conta(), opcoes, 0.0, true)
	if not Carreira.vale(g):
		return
	match acoes[i] if i >= 0 else "":
		"comer":
			await _comer("")
		"pedir":
			await _pedir()
		"conversar":
			await _conversar()


func _situacao_da_conta() -> String:
	if divida > 0.0:
		return "Conta atrasada: %s. Acerte no caixa." % Carreira.reais(divida + conta)
	return "Sua conta está em %s." % Carreira.reais(conta) if conta > 0.0 else "Vitrine cheia, chapa quente."


func _pedir() -> void:
	var g: int = Carreira.geracao
	var h := Relogio.hora()
	var cardapio: Array = textos().cardapio.filter(func(x: Dictionary) -> bool:
		return not x.has("desde") or (h >= int(x.desde) and h < int(x.ate)))
	var opcoes: Array = cardapio.map(func(x: Dictionary) -> Dictionary: return {"texto": x.nome, "dica": Carreira.reais(x.preco)})
	var i: int = await Interface.escolher("Cardápio", "Paga no caixa, na saída.", opcoes, 0.0, true)
	if i < 0 or not Carreira.vale(g):
		return
	conta += float(cardapio[i].preco)
	await _servir(cardapio[i], g)


func _servir(item: Dictionary, g: int) -> void:
	var onde: Variant = marcador("balcao").global_position if marcador("balcao") else null
	if item.get("chapa", false):
		Audio.tocar("chapa", onde)
	else:
		Audio.tocar("cafe_maquina" if item.id in ["cafe", "pingado"] else "talher", onde)
	await get_tree().create_timer(2.2 if item.get("chapa", false) else 1.2).timeout
	Audio.parar("chapa")
	if not Carreira.vale(g):
		return
	Audio.tocar("xicara" if item.get("bebe", false) else "talher", onde)
	prontos.append(item.id)
	Interface.notificar("%s no balcão. Coma aqui ou leve para a mesa." % item.nome)


func _oferecer() -> void:
	if _dia_oferta == Relogio.dia():
		return
	var melhor := oferta_do_dia()
	if melhor.is_empty():
		return
	var g: int = Carreira.geracao
	_dia_oferta = Relogio.dia()
	var item := item_de(textos().cardapio, melhor.item)
	var i: int = await Interface.escolher(textos().dono.nome, melhor.fala, [{"texto": "Aceitar"}, {"texto": "Agradecer e recusar"}])
	if not Carreira.vale(g):
		return
	if i == 0:
		Carreira.mudar_relacao("joaquim", 1.0)
		dizer(textos().dono, textos().aceitar.pick_random())
		await _servir(item, g)
	else:
		dizer(textos().dono, textos().recusar.pick_random())


## O que ele oferece hoje, conforme a amizade. {} = nada ainda.
func oferta_do_dia() -> Dictionary:
	var melhor := {}
	for o: Dictionary in textos().ofertas:
		if relacao() >= float(o.relacao):
			melhor = o
	return melhor


func _conversar() -> void:
	var t := textos()
	if not dono_presente():
		dizer(t.noite, t.papo_noite.pick_random())
		return
	if _dia_conversa == Relogio.dia():
		dizer(t.dono, t.ja_conversou.pick_random())
		return
	var servem := []
	for i in t.conversas.size():
		if relacao() >= float(t.conversas[i].min) and not _conversas.has(i):
			servem.append(i)
	if servem.is_empty():
		_conversas = []
		servem = range(t.conversas.size()).filter(func(i: int) -> bool: return relacao() >= float(t.conversas[i].min))
	var qual: int = servem.pick_random()
	var c: Dictionary = t.conversas[qual]
	var g: int = Carreira.geracao
	var r: int = await Interface.escolher(t.dono.nome, c.fala, c.o.map(func(o: Array) -> Dictionary: return {"texto": o[0]}), 0.0, true)
	if r < 0 or not Carreira.vale(g):
		return
	_dia_conversa = Relogio.dia()
	_conversas.append(qual)
	Relogio.avancar(6)
	Carreira.mudar_relacao("joaquim", float(c.o[r][1]))
	Vida.mudar_estresse(-3.0)
	dizer(t.dono, c.o[r][2], 5.0)


# ---------- Comer e pagar ----------

func _texto_comer(verbo: String) -> String:
	if prontos.is_empty():
		return ""
	return "%s: %s" % [verbo, item_de(textos().cardapio, prontos[0]).nome.to_lower()]


func _comer(mesa: String) -> void:
	if prontos.is_empty():
		return
	await consumir(item_de(textos().cardapio, prontos.pop_front()), mesa)


func _texto_caixa() -> String:
	return "Pagar %s" % Carreira.reais(conta + divida) if conta + divida > 0.0 else ""


func _pagar() -> void:
	var t := textos()
	var g: int = Carreira.geracao
	var total := conta + divida
	var quem: Dictionary = t.caixa if dono_presente() else t.noite
	if Vida.pagar(total, "Padaria Estrela da Manhã"):
		Audio.tocar("maquina_cartao", Jogo.jogador.global_position)
		_quitar()
		dizer(quem, t.pagar.pick_random())
		return
	var i: int = await Interface.escolher(quem.nome, "São %s. Você tem %s." % [Carreira.reais(total), Carreira.reais(Vida.dinheiro)], [
		{"texto": "Lavar a louça para acertar", "dica": "Uma hora."},
		{"texto": "Pedir para anotar", "bloqueada": "" if relacao() >= 20.0 and divida <= 0.0 else "Ainda não te conhecem para isso."},
		{"texto": "Voltar depois"}], 0.0, true)
	if not Carreira.vale(g):
		return
	if i == 0:
		Audio.tocar("talher", Jogo.jogador.global_position)
		await Interface.transicao(func() -> void: Relogio.avancar(60), "Uma hora de pia")
		if not Carreira.vale(g):
			return
		_quitar()
		Vida.mudar_energia(-6.0)
		Carreira.mudar_relacao("joaquim", 2.0)
		Interface.legenda("", t.louca, 5.0)
	elif i == 1:
		divida = conta
		divida_desde = Relogio.minutos + PRAZO_CALOTE # fiado combinado tem o dobro do prazo
		divida_denunciada = false
		conta = 0.0
		dizer(quem, t.fiado)


func _quitar() -> void:
	if divida > 0.0:
		Carreira.mudar_relacao("joaquim", 3.0)
	conta = 0.0
	divida = 0.0
	divida_denunciada = false
