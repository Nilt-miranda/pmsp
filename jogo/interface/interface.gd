extends CanvasLayer
## CONTRATO do agente `interface`. Todo sistema fala com o jogador só por aqui.
## Versão provisória simples; as assinaturas não mudam.

signal _escolhido(indice: int)

## Em testes, respostas automáticas para escolher(): lista de índices consumida em ordem.
var respostas_teste: Array[int] = []
var ultimo_aviso := ""
var _aviso: Label
var _painel: Control


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	_aviso = Label.new()
	_aviso.position = Vector2(40, 40)
	add_child(_aviso)


func abrir_menu_principal() -> void:
	Jogo.novo_jogo()


## Aviso curto no canto. tipo: "info", "bom", "ruim", "radio".
func notificar(texto: String, tipo: String = "info") -> void:
	ultimo_aviso = texto
	_aviso.text = texto


## Fala de personagem (legenda inferior).
func legenda(quem: String, texto: String, segundos: float = 4.0) -> void:
	_aviso.text = "%s: %s" % [quem, texto]


## Objetivo atual ("" limpa) e marcador opcional no mapa/bússola.
func definir_objetivo(texto: String, destino: Variant = null) -> void:
	pass


## Pergunta com opções; pausa o controle do jogador e devolve o índice escolhido (-1 = cancelou/tempo esgotado).
## Cada opção: {"texto": String, "dica": String, "bloqueada": String}. Uso: var i := await Interface.escolher(...)
## segundos > 0: tempo limite em segundos reais.
func escolher(titulo: String, texto: String, opcoes: Array, segundos: float = 0.0, cancelavel: bool = false) -> int:
	if not respostas_teste.is_empty():
		await get_tree().process_frame
		return respostas_teste.pop_front()
	Jogo.travar("interface")
	var cx := VBoxContainer.new()
	cx.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	var t := Label.new()
	t.text = titulo + "\n" + texto
	cx.add_child(t)
	for i in opcoes.size():
		var b := Button.new()
		b.text = opcoes[i].texto
		b.disabled = opcoes[i].get("bloqueada", "") != ""
		b.pressed.connect(func(): _escolhido.emit(i))
		cx.add_child(b)
	add_child(cx)
	if segundos > 0.0:
		get_tree().create_timer(segundos).timeout.connect(func(): if is_instance_valid(cx): _escolhido.emit(-1))
	var r: int = await _escolhido
	cx.queue_free()
	Jogo.destravar("interface")
	return r


## Abre um Control de tela cheia feito por outro sistema (rádio, vestiário, ficha...). Libera o mouse e trava o jogador.
func abrir_painel(painel: Control) -> void:
	fechar_painel()
	_painel = painel
	add_child(painel)
	Jogo.travar("painel")


func fechar_painel() -> void:
	if is_instance_valid(_painel):
		_painel.queue_free()
	_painel = null
	Jogo.destravar("painel")


func painel_aberto() -> bool:
	return is_instance_valid(_painel)


## Escurece, executa a ação e clareia: await Interface.transicao(func(): ..., "8 horas depois")
func transicao(acao: Callable, texto: String = "") -> void:
	await acao.call()


## Registra app do celular (tecla T). `criar` devolve um Control.
func registrar_app(id: String, nome: String, criar: Callable) -> void:
	pass


## Registra uma aba da ficha do policial (tecla Tab). `criar` devolve um Control.
func registrar_aba_ficha(id: String, nome: String, criar: Callable) -> void:
	pass


## Registra elemento fixo do HUD, ex.: munição. zona: "sup_esq","sup_dir","inf_esq","inf_dir","centro".
func registrar_hud(id: String, controle: Control, zona: String) -> void:
	pass
