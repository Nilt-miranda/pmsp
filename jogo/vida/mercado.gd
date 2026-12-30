extends "res://vida/pontos.gd"
## Mercado Bom Dia: enche a cesta nas prateleiras e paga no caixa. As compras vão para a cozinha de casa.

const Compras := preload("res://vida/telas/compras.gd")

## {id do item: embalagens}
var cesta := {}


func _ready() -> void:
	super()
	Eventos.interior_saiu.connect(_saiu)


func novo_jogo() -> void:
	cesta = {}


func ligar_pontos(id: String) -> void:
	if id != "mercado":
		return
	ligar("prateleiras", func() -> String: return "Pegar compras" if cesta.is_empty() else "Mexer na cesta (%s)" % Vida.reais(total()), escolher_compras)
	ligar("caixa", func() -> String: return "Pagar %s" % Vida.reais(total()), passar_no_caixa, func() -> bool: return not cesta.is_empty())


func regras() -> Dictionary:
	return Vida.comidas().mercado


func aberto() -> bool:
	return Relogio.entre(regras().abre, regras().fecha)


func total() -> float:
	var t := 0.0
	for id: String in cesta:
		t += Vida.comidas().itens[id].preco * cesta[id]
	return t


func escolher_compras() -> void:
	if not aberto():
		Interface.notificar("Mercado fechado. Abre às %dh." % int(regras().abre), "ruim")
		return
	var r: Variant = await perguntar(Compras.new(cesta))
	if r is Dictionary and Jogo.estado == Jogo.Estado.JOGANDO:
		cesta = r
		if not cesta.is_empty():
			Interface.notificar("Cesta: %s. Pague no caixa." % Vida.reais(total()))


func passar_no_caixa() -> void:
	if not aberto():
		Interface.notificar("Caixa fechado. Abre às %dh." % int(regras().abre), "ruim")
		return
	var valor := total()
	if not comprar():
		Interface.notificar("Faltam %s. Tire alguma coisa da cesta." % Vida.reais(valor - Vida.dinheiro), "ruim")
		return
	Audio.tocar("maquina_cartao")
	Relogio.avancar(10)
	Interface.notificar("%s em compras. Já está tudo na cozinha." % Vida.reais(valor), "bom")


## Paga a cesta e guarda no estoque de casa.
func comprar() -> bool:
	if cesta.is_empty() or not Vida.pagar(total(), "Mercado Bom Dia"):
		return false
	for id: String in cesta:
		Vida.estoque[id] = int(Vida.estoque.get(id, 0)) + int(Vida.comidas().itens[id].porcoes) * int(cesta[id])
	cesta = {}
	return true


func _saiu(id: String) -> void:
	if id == "mercado" and not cesta.is_empty():
		cesta = {}
		Interface.notificar("Você deixou a cesta no mercado.")
