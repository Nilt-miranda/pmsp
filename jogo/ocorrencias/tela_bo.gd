extends "res://interface/folha.gd"
## Folha do boletim de ocorrência. Só desenha os campos de bo.gd e devolve as marcações em `assinado`.

signal assinado(respostas: Dictionary)
signal guardado(respostas: Dictionary)

const LARGURA := 1780.0
const COLUNA_ROTULO := 200.0
const LARGURA_CADERNETA := 450.0

var _campos: Array
var _marcas := {} ## id do campo -> [CheckBox]
var _aviso: Label
var _botao: Button


## cabecalho: {"numero", "local", "quando", "viatura", "pendencias": [ids], "avisos": [String], "respostas": {},
## "caderneta": Bo.caderneta(), "falas": [{"h", "t"}]}
func _init(campos: Array, cabecalho: Dictionary) -> void:
	super("Boletim de ocorrência", "Polícia Militar do Estado de São Paulo · 57º BPM/M", LARGURA, 980.0)
	_campos = campos
	_por_caderneta(cabecalho.get("caderneta", []), cabecalho.get("falas", []), cabecalho.get("pendencias", []))
	var topo := Estilo.fileira(26)
	topo.add_child(Estilo.campo("Talão", cabecalho.numero, true))
	topo.add_child(Estilo.campo("Data e hora", cabecalho.quando, true))
	topo.add_child(Estilo.campo("Viatura", cabecalho.viatura, true))
	corpo.add_child(topo)
	corpo.add_child(Estilo.campo("Local", cabecalho.local))
	var pendencias: Array = cabecalho.get("pendencias", [])
	if not pendencias.is_empty():
		var devolvido := Estilo.fileira(24)
		devolvido.add_child(Estilo.carimbo("Devolvido"))
		devolvido.add_child(Estilo.texto("Corrija o que está em vermelho. A resposta está na sua caderneta.", "Alerta", true))
		corpo.add_child(devolvido)
	var antes: Dictionary = cabecalho.get("respostas", {})
	for c in campos:
		_linha(c, antes.get(c.id, -1), pendencias.has(c.id))
	_aviso = Estilo.texto("", "Nota", true)
	rodape.add_child(_aviso)
	rodape.add_child(Estilo.botao("Terminar depois", _guardar))
	_botao = Estilo.botao("Assinar", _assinar)
	rodape.add_child(_botao)
	_conferir()


## Folha arrancada da caderneta, ao lado do BO: o que aconteceu, na ordem dos campos, e as últimas falas.
func _por_caderneta(notas: Array, falas: Array, pendencias: Array) -> void:
	var rolagem: Control = corpo.get_parent().get_parent()
	var pai := rolagem.get_parent()
	var lado := Estilo.fileira(26)
	lado.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pai.add_child(lado)
	pai.move_child(lado, rolagem.get_index())
	rolagem.reparent(lado, false)
	rolagem.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# O foco inicial fica na folha: amarelo em cima da primeira opção parecia resposta.
	rolagem.focus_mode = Control.FOCUS_ALL
	rolagem.ready.connect(rolagem.grab_focus, CONNECT_ONE_SHOT)
	var folha_nota := Estilo.moldura("Talao")
	folha_nota.custom_minimum_size.x = LARGURA_CADERNETA
	folha_nota.size_flags_horizontal = Control.SIZE_SHRINK_END
	lado.add_child(folha_nota)
	var r := ScrollContainer.new()
	r.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	folha_nota.add_child(r)
	var v := Estilo.coluna(10)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r.add_child(v)
	v.add_child(Estilo.texto("Sua caderneta", "Subtitulo"))
	for n: Dictionary in notas:
		v.add_child(Estilo.texto("%s: %s" % [n.rotulo, n.t], "Alerta" if pendencias.has(n.campo) else "", true))
	if not falas.is_empty():
		v.add_child(Estilo.linha())
		v.add_child(Estilo.texto("O que ouvi", "Forte"))
		for f: Dictionary in falas.slice(-6):
			v.add_child(Estilo.texto("%s  %s" % [f.h, f.t], "Nota", true))


func _linha(c: Dictionary, valor: Variant, pendente: bool) -> void:
	corpo.add_child(Estilo.linha())
	var f := Estilo.fileira(20)
	var rotulo := Estilo.texto(c.rotulo, "Alerta" if pendente else "Forte", true)
	rotulo.custom_minimum_size.x = COLUNA_ROTULO
	rotulo.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	rotulo.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	f.add_child(rotulo)
	var longo: bool = c.id == "historico"
	var caixa: Container
	if longo:
		caixa = Estilo.coluna(4)
	else:
		caixa = HFlowContainer.new()
		caixa.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		caixa.add_theme_constant_override("h_separation", 16)
		caixa.add_theme_constant_override("v_separation", 2)
	f.add_child(caixa)
	corpo.add_child(f)
	if c.tipo == "varios":
		corpo.add_child(Estilo.texto("Marque só o que você recolheu. Se não recolheu nada, deixe em branco.", "Nota", true))
	var grupo := ButtonGroup.new() if c.tipo == "um" else null
	var marcadas: Array = valor if valor is Array else [valor]
	_marcas[c.id] = []
	for i in c.opcoes.size():
		var b := CheckBox.new()
		b.text = _maiuscula(c.opcoes[i])
		if longo:
			b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.button_group = grupo
		b.button_pressed = marcadas.any(func(m: Variant) -> bool: return int(m) == i)
		b.toggled.connect(_conferir.unbind(1))
		caixa.add_child(b)
		_marcas[c.id].append(b)


static func _maiuscula(t: String) -> String:
	return t.left(1).to_upper() + t.substr(1)


func respostas() -> Dictionary:
	var r := {}
	for c in _campos:
		var lista: Array = []
		for i in _marcas[c.id].size():
			if _marcas[c.id][i].button_pressed:
				lista.append(i)
		if c.tipo == "varios":
			r[c.id] = lista
		else:
			r[c.id] = lista[0] if not lista.is_empty() else -1
	return r


## Rótulos dos campos ainda em branco.
func _faltando() -> PackedStringArray:
	var r := respostas()
	var l := PackedStringArray()
	for c in _campos:
		if c.tipo == "um" and int(r[c.id]) < 0:
			l.append(c.rotulo)
	return l


func _conferir() -> void:
	if _botao == null:
		return
	var falta := _faltando()
	_botao.disabled = not falta.is_empty()
	_aviso.text = "Você responde pelo que assina." if falta.is_empty() else "Falta preencher: %s." % ", ".join(falta)


func _assinar() -> void:
	if _faltando().is_empty():
		assinado.emit(respostas())


func _guardar() -> void:
	guardado.emit(respostas())
