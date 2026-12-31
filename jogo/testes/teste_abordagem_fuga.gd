extends "res://testes/abordagem_comum.gd"
## Carro furtado abordado do começo ao fim, com veículos de verdade: preso no trânsito, encostando e fugindo.
## O que o rádio e a tela dizem tem de ser o que o carro está fazendo.

const SUL := Vector3(0, 0, 1)

var _ladrao: Node3D
var _outros: Array[Node3D] = []
var _seguir := false ## o jogador do teste vai até a janela quando o carro para
var _radio: Array[Dictionary] = [] ## {"texto", "vel", "andou"} de cada fala que diz "em fuga"
var _origem := Vector3.ZERO


func _preparar(pos: Vector3) -> void:
	await iniciar_partida()
	Relogio.reiniciar(12, 0)
	Mundo.sair_interior()
	Veiculos.transito.ligado = false
	for v in Veiculos.lista():
		if v.reciclavel:
			Veiculos.remover(v)
	Ocorrencias.novo_jogo()
	Jogo.jogador.teleportar(Transform3D(Basis.IDENTITY, pos))
	Jogo.jogador.vestir(true)
	Abordagem.novo_jogo()
	Abordagem.ritmo = 0.2
	Copom.automatico = true
	_robo = Robo.new()
	Interface.responder_teste = _robo.responder
	Eventos.abordagem_iniciada.connect(_ini)
	Eventos.abordagem_encerrada.connect(_fim)
	Eventos.npc_detido.connect(_detido)
	Eventos.radio_transmitido.connect(_ao_radio)
	await quadros(5)


func _exit_tree() -> void:
	if Eventos.radio_transmitido.is_connected(_ao_radio):
		Eventos.radio_transmitido.disconnect(_ao_radio)
	Veiculos.transito.ligado = true
	super()


func _ao_radio(_quem: String, texto: String) -> void:
	if texto.contains("em fuga") and is_instance_valid(_ladrao):
		_radio.append({"texto": texto, "vel": _ladrao.velocidade_kmh(), "andou": _ladrao.global_position.distance_to(_origem)})


func _physics_process(_delta: float) -> void:
	if _seguir and is_instance_valid(_ladrao) and _ladrao.parado() and not _ladrao.em_fuga and _ladrao.abordado() \
			and Jogo.jogador.global_position.distance_to(_ladrao.global_position) > 4.0:
		Jogo.jogador.teleportar(Transform3D(Basis.IDENTITY, _ladrao.global_position - _ladrao.global_basis.x * 2.0 + Vector3.UP * 0.2))


func _criar(modelo: String, pos: Vector3, ficha: Dictionary = {}) -> Node3D:
	var v: Node3D = Veiculos.criar(modelo, Transform3D(Basis.looking_at(SUL), pos), ficha)
	_outros.append(v)
	return v


func _criar_ladrao(pos: Vector3, resposta: String) -> void:
	_origem = pos
	_ladrao = _criar("hatch", pos, {"placa": "FUR7A10", "modelo": "hatch", "cor": "prata", "ano": 2020, "situacao": "furtado",
		"resposta": resposta, "condutor": _ficha({"id": 91, "cooperacao": 90.0, "cnh": true})})
	_ladrao.tem_condutor = true
	Veiculos.registro["FUR7A10"] = _ladrao.ficha


## Consulta a placa e prende: o roteiro que um jogador faria.
func _roteiro() -> void:
	_robo.plano = ["firme", "motivo", "papeis", "placa"]
	_robo.depois = ["decidir", "detido", "firme"]


func _conferir_prisao(r: Dictionary) -> void:
	igual(r.decisao, "detido", "terminou em prisão")
	conferir(r.provas.has("veículo produto de crime"), "prova do furto: %s" % [r.provas])
	conferir(r.correto, "decisão correta: %s %s" % [r.explicacao, r.excessos_lista])
	conferir(r.desembarcou, "condutor saiu do carro")
	conferir(is_instance_valid(r.condutor) and r.condutor.algemado, "algemado de verdade")
	await _livre()


func _limpar_rua() -> void:
	for v in _outros:
		if is_instance_valid(v):
			Veiculos.remover(v)
	_outros.clear()


## A queixa do diretor: furtado, parado no trânsito na frente dele, e o jogo dizia "em fuga".
func teste_preso_no_transito_nao_e_fuga() -> void:
	await _preparar(Vector3(-6.3, 0.2, 60))
	_criar("van", Vector3(-4, 0.05, 66))
	_criar_ladrao(Vector3(-4, 0.05, 60), "fugiu")
	_criar("suv", Vector3(-4, 0.05, 54.5))
	_criar("pickup", Vector3(-1.2, 0.05, 61))
	await quadros(30)
	_seguir = true
	_roteiro()
	var r: Dictionary = await Abordagem.abordar(_ladrao)
	igual(_radio.size(), 0, "não anunciou fuga de carro parado: %s" % [_radio])
	conferir(_ladrao.global_position.distance_to(_origem) < 3.0, "o carro não saiu do lugar")
	conferir(r.provas.has("desobediência"), "tentativa de fuga registrada: %s" % [r.provas])
	await _conferir_prisao(r)
	_limpar_rua()


## Andando na rua, obedece: encosta, espera o jogador na janela e a conversa segue até a prisão.
func teste_encosta_e_espera() -> void:
	await _preparar(Vector3(-9, 0.2, 40))
	_criar_ladrao(Vector3(-4, 0.05, 20), "obedeceu")
	_ladrao.circular(35.0)
	conferir(await ate(func() -> bool: return _ladrao.velocidade_kmh() > 20.0, 8.0), "carro andando")
	_seguir = true
	_roteiro()
	var r: Dictionary = await Abordagem.abordar(_ladrao)
	igual(_radio.size(), 0, "ninguém falou em fuga")
	await _conferir_prisao(r)
	_limpar_rua()


## Rua livre: o rádio só fala em fuga com o carro indo embora. Quando ele para, a abordagem recomeça e termina.
func teste_foge_de_verdade_e_depois_para() -> void:
	await _preparar(Vector3(-9, 0.2, 30))
	_criar_ladrao(Vector3(-4, 0.05, 20), "fugiu")
	_ladrao.circular(35.0)
	await ate(func() -> bool: return _ladrao.velocidade_kmh() > 12.0, 8.0)
	_origem = _ladrao.global_position
	var r: Dictionary = await Abordagem.abordar(_ladrao)
	igual(r.decisao, "fugiu", "fugiu")
	igual(_radio.size(), 1, "um aviso de fuga no rádio")
	conferir(not _radio.is_empty() and (_radio[0].vel > 20.0 or _radio[0].andou > 10.0), "anunciou com o carro indo embora: %s" % [_radio])
	await _livre()
	await quadros(60)
	conferir(_ladrao.em_fuga, "continua fugindo")
	# Insistir com ele em movimento não repete o rádio.
	var de_novo: Dictionary = await Abordagem.abordar(_ladrao)
	igual(de_novo.decisao, "fugiu", "ainda foge")
	igual(_radio.size(), 1, "a mesma fuga não é anunciada duas vezes")
	# Bateu feio e parou (o condutor confere o dano sozinho).
	_ladrao.definir_dano(90.0)
	conferir(await ate(func() -> bool:
		_ladrao.linear_velocity *= 0.95
		return not _ladrao.em_fuga and _ladrao.parado(), 10.0), "parou depois da batida")
	conferir(Abordagem._fugas.is_empty(), "fuga encerrada")
	_seguir = true
	_roteiro()
	var fim: Dictionary = await Abordagem.abordar(_ladrao)
	igual(_radio.size(), 1, "sem novo aviso de fuga")
	await _conferir_prisao(fim)
	_limpar_rua()


## Já na janela, o condutor engata a marcha mas está fechado: a conversa continua, sem "em fuga".
func teste_reacao_na_janela_fechado() -> void:
	await _preparar(Vector3(-6.3, 0.2, 60))
	_criar("van", Vector3(-4, 0.05, 66))
	_criar_ladrao(Vector3(-4, 0.05, 60), "obedeceu")
	_criar("suv", Vector3(-4, 0.05, 54.5))
	_criar("pickup", Vector3(-1.2, 0.05, 61))
	await quadros(30)
	_ladrao.mandar_encostar()
	var s: RefCounted = Abordagem.Sessao.new(_ladrao, {}, Abordagem)
	s._ficha = _ladrao.ficha_condutor()
	s._preparar_conversa()
	igual(await s._apos_reacao("fuga", false), "", "conversa continua")
	conferir(not _ladrao.em_fuga and _ladrao.parado(), "carro parado")
	conferir(s._conversa.contido and s._conversa.tem_fato("fuga_carro"), "tentativa anotada")
	igual(_radio.size(), 0, "sem aviso de fuga")
	Jogo.destravar("abordagem")
	_limpar_rua()
