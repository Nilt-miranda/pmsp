extends "res://vida/pontos.gd"
## Farmácia Boa Hora: balcão com itens sem receita, usados na hora. Preço, efeito e horário em dados/farmacia.json.

const NOMES := {"saude": "Saúde", "fome": "Alimentação", "estresse": "Estresse", "fadiga": "Cansaço muscular"}

## Levou dano e ainda não fez curativo nem sarou.
var ferido := false
## {id do item: minuto total do último uso}
var _usos := {}


func _ready() -> void:
	super()
	Eventos.jogador_ferido.connect(func(_dano: float, _autor: Node) -> void: ferido = true)


func novo_jogo() -> void:
	ferido = false
	_usos = {}


func ligar_pontos(id: String) -> void:
	if id == "farmacia":
		ligar("balcao", "Falar no balcão", atender)


func regras() -> Dictionary:
	return Dados.ler("res://vida/dados/farmacia.json")


func aberta() -> bool:
	return Relogio.entre(regras().abre, regras().fecha)


func atender() -> void:
	var r := regras()
	if not aberta():
		Interface.notificar("Farmácia fechada. Abre às %dh." % int(r.abre), "ruim")
		return
	var opcoes: Array[Dictionary] = []
	for id: String in r.ordem:
		opcoes.append({"texto": "%s, %s" % [r.itens[id].nome, Vida.reais(r.itens[id].preco)],
			"dica": "%s." % texto_efeitos(r.itens[id].efeitos), "bloqueada": impedimento(id)})
	var i := await Interface.escolher("Farmácia Boa Hora", "Só itens sem receita, para usar agora. Aberta das %dh às %dh. Saldo: %s." % [
		int(r.abre), int(r.fecha), Vida.reais(Vida.dinheiro)], opcoes, 0.0, true)
	if i < 0 or Jogo.estado != Jogo.Estado.JOGANDO:
		return
	var item: Dictionary = r.itens[r.ordem[i]]
	var mudou := comprar(r.ordem[i])
	if mudou.is_empty():
		return
	Audio.tocar("maquina_cartao")
	Relogio.avancar(int(r.minutos))
	Interface.notificar("%s %s." % [item.feito, texto_efeitos(mudou)], "bom")


## Motivo para não levar o item agora; "" = pode.
func impedimento(id: String) -> String:
	var item: Dictionary = regras().itens[id]
	var libera := int(_usos.get(id, -(1 << 40))) + int(item.intervalo_horas) * 60
	if Relogio.minutos < libera:
		return "Você já usou. De novo só daqui a %s." % Vida.texto_duracao(libera - Relogio.minutos)
	if (item.get("so_ferido", false) and not ferido) or _mudancas(item.efeitos).is_empty():
		return item.sem_efeito
	return "" if Vida.dinheiro >= item.preco else "Seu saldo é %s." % Vida.reais(Vida.dinheiro)


## Paga e usa na hora. Devolve o que mudou de fato, {necessidade: quanto}; {} = não levou.
func comprar(id: String) -> Dictionary:
	var item: Dictionary = regras().itens[id]
	if impedimento(id) != "" or not Vida.pagar(item.preco, "Farmácia Boa Hora"):
		return {}
	var mudou := _mudancas(item.efeitos)
	for n: String in mudou:
		Vida.call("mudar_" + n, mudou[n])
	_usos[id] = Relogio.minutos
	if item.get("so_ferido", false):
		ferido = false
	return mudou


## Efeitos que ainda cabem entre 0 e 100. Menos de meio ponto não conta.
func _mudancas(efeitos: Dictionary) -> Dictionary:
	var r := {}
	for n: String in efeitos:
		var agora: float = Vida.get(n)
		var d := clampf(agora + efeitos[n], 0.0, 100.0) - agora
		if absf(d) >= 0.5:
			r[n] = d
	return r


static func texto_efeitos(efeitos: Dictionary) -> String:
	var partes: PackedStringArray = []
	for n: String in efeitos:
		partes.append("%s %s%d" % [NOMES[n], "+" if efeitos[n] > 0.0 else "−", roundi(absf(efeitos[n]))])
	return ", ".join(partes)


func exportar() -> Dictionary:
	return {"ferido": ferido, "usos": _usos.duplicate()}


## Save anterior à 0.4 não sabe a causa da saúde baixa: na dúvida, o curativo fica liberado.
func importar(d: Dictionary) -> void:
	novo_jogo()
	ferido = d.get("ferido", Vida.saude < 90.0)
	for id: String in d.get("usos", {}):
		_usos[id] = int(d.usos[id])
