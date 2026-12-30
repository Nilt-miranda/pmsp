extends VBoxContainer
## Contas do mês, saldo e extrato. Serve de aba da ficha, app do celular e folha na mesa de casa.

const Estilo := preload("res://interface/estilo.gd")
const Tela := preload("res://vida/telas/tela.gd")


## A mesma coisa numa folha própria, para abrir com abrir_painel.
static func em_folha() -> Tela:
	var tela := Tela.new()
	var f := Tela.Folha.new("Contas da casa", "", 860, 820)
	tela.add_child(f)
	f.corpo.add_child(new())
	f.rodape.add_child(Estilo.botao("Fechar", func() -> void: tela.decidir(true)))
	return tela


func _init() -> void:
	add_theme_constant_override("separation", 12)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_montar()


func _montar() -> void:
	Estilo.limpar(self)
	var c := Vida.contas
	var topo := Estilo.fileira(16)
	topo.add_child(Estilo.campo("Saldo", Vida.reais(Vida.dinheiro), true))
	topo.add_child(Estilo.campo("Salário em %s" % c.texto_dia(c.proximo_salario()), Vida.reais(c.salario_liquido()), true))
	add_child(topo)
	add_child(Estilo.texto("A pagar", "Subtitulo"))
	if c.abertas.is_empty():
		add_child(Estilo.texto("Nada vencendo.", "Nota"))
	for conta: Dictionary in c.abertas:
		add_child(_linha_conta(conta))
	if c.luz_cortada:
		add_child(Estilo.texto("Casa sem luz: banho gelado e TV desligada até pagar.", "Alerta", true))
	var auto := CheckBox.new()
	auto.text = "Débito automático"
	auto.button_pressed = c.debito_automatico
	auto.toggled.connect(func(sim: bool) -> void: Vida.contas.debito_automatico = sim)
	add_child(auto)
	add_child(Estilo.texto("Extrato", "Subtitulo"))
	if c.extrato.is_empty():
		add_child(Estilo.texto("Sem movimento.", "Nota"))
	for m: Dictionary in c.extrato.slice(0, 12):
		add_child(_linha_extrato(m))


func _linha_conta(conta: Dictionary) -> Control:
	var h := Estilo.fileira(12)
	var v := Estilo.coluna(0)
	v.add_child(Estilo.texto(conta.nome, "Forte"))
	var vencida := int(conta.vence) < Relogio.dia()
	v.add_child(Estilo.texto(("Venceu em %s" if vencida else "Vence em %s") % Vida.contas.texto_dia(int(conta.vence)), "Alerta" if vencida else "Nota"))
	h.add_child(v)
	var valor := Estilo.texto(Vida.reais(conta.valor), "Mono")
	valor.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(valor)
	var b := Estilo.botao("Pagar", func() -> void:
		if Vida.contas.pagar(conta):
			Audio.tocar("papel")
			_montar.call_deferred())
	b.disabled = Vida.dinheiro < conta.valor
	h.add_child(b)
	return h


func _linha_extrato(m: Dictionary) -> Control:
	var h := Estilo.fileira(12)
	h.add_child(Estilo.texto(Vida.contas.texto_dia(int(m.dia)), "Mono"))
	h.add_child(Estilo.texto(m.motivo, "", true))
	h.add_child(Estilo.texto(("+" if m.valor > 0.0 else "") + Vida.reais(m.valor), "Mono"))
	return h
