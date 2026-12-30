extends "res://vida/telas/tela.gd"
## Prateleiras do mercado: lista de preços e cupom da cesta. Decide com {id: embalagens} ou null.

var _cesta := {}
var _quantos := {}
var _total: Label
var _saldo: Label


func _init(cesta: Dictionary) -> void:
	super()
	_cesta = cesta.duplicate()
	var f := Folha.new("Mercado Bom Dia", "Marque o que vai para a cesta. Paga no caixa.", 980, 860)
	add_child(f)
	var itens: Dictionary = Vida.comidas().itens
	for id: String in Vida.comidas().mercado.ordem:
		f.corpo.add_child(_linha(id, itens[id]))
	var soma := Estilo.coluna(0)
	_total = Estilo.texto("", "Subtitulo")
	_saldo = Estilo.texto("", "Nota")
	soma.add_child(_total)
	soma.add_child(_saldo)
	f.rodape.add_child(soma)
	f.rodape.add_child(Estilo.botao("Levar a cesta", func() -> void: decidir(_cesta)))
	f.rodape.add_child(Estilo.botao("Voltar", func() -> void: decidir(null)))
	_somar()


func _linha(id: String, item: Dictionary) -> Control:
	var h := Estilo.fileira(14)
	var nome := Estilo.coluna(0)
	nome.add_child(Estilo.texto(item.nome, "Forte"))
	var em_casa := int(Vida.estoque.get(id, 0))
	nome.add_child(Estilo.texto(item.venda + (". Em casa: %d %s" % [em_casa, "porção" if em_casa == 1 else "porções"] if em_casa > 0 else ""), "Nota"))
	h.add_child(nome)
	var preco := Estilo.texto(Vida.reais(item.preco), "Mono")
	preco.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(preco)
	var quantos := Estilo.texto("0", "Mono")
	quantos.custom_minimum_size.x = 40
	quantos.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	quantos.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_quantos[id] = quantos
	h.add_child(Estilo.botao("−", mudar.bind(id, -1)))
	h.add_child(quantos)
	h.add_child(Estilo.botao("+", mudar.bind(id, 1)))
	return h


func mudar(id: String, d: int) -> void:
	_cesta[id] = clampi(int(_cesta.get(id, 0)) + d, 0, 9)
	if _cesta[id] == 0:
		_cesta.erase(id)
	_somar()


func _somar() -> void:
	var t := 0.0
	for id: String in _quantos:
		var n := int(_cesta.get(id, 0))
		_quantos[id].text = str(n)
		t += Vida.comidas().itens[id].preco * n
	_total.text = "Cesta: %s" % Vida.reais(t)
	_saldo.text = "Saldo no banco: %s" % Vida.reais(Vida.dinheiro)
	_saldo.theme_type_variation = "Alerta" if t > Vida.dinheiro else "Nota"
