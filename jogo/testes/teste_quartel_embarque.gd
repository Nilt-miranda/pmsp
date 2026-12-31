extends "res://testes/quartel_base.gd"
## A viatura não sai sem o jogador, em nenhuma função: nem com ele a pé, nem no instante em que embarca.

const CENTRO := Vector3(-60, 0, 120)

var _vtr: Node3D
var _andou_sem_ele := 0.0
var _pos_antes := Vector3.INF
var _vigiando := false


## A cada quadro de física: quanto a viatura andou enquanto o jogador não estava sentado nela.
func _physics_process(_delta: float) -> void:
	if not _vigiando or not is_instance_valid(_vtr):
		return
	var p: Vector3 = _vtr.global_position * Vector3(1, 0, 1)
	if Jogo.jogador.veiculo != _vtr and _pos_antes != Vector3.INF:
		_andou_sem_ele += p.distance_to(_pos_antes)
	_pos_antes = p


func _turno(funcao: String) -> bool:
	await iniciar_partida()
	Relogio.correndo = false
	Mundo.sair_interior()
	Carreira.funcao = funcao
	if funcao == "rocam":
		Carreira.pontos = 700
		Carreira.cursos.rocam = true
	await _assumir()
	if not Quartel.em_servico:
		return false
	Veiculos.transito.ligado = false
	Ocorrencias._proxima = 1 << 40
	_vtr = Quartel.viatura
	await quadros(30) # assenta na suspensão
	_vigiando = true
	return true


func _porta() -> Node3D:
	for p: Node in _vtr.get_node("Portas").get_children():
		if p.assento == Quartel.assento_do_jogador():
			return p
	return null


## Embarca pela porta, como o jogador faz.
func _embarcar(nome: String) -> void:
	var p := _porta()
	conferir(p != null and p.pode_interagir(Jogo.jogador), nome + ": a porta dele abre")
	if p != null:
		p.interagir(Jogo.jogador)
	igual(Jogo.jogador.veiculo, _vtr, nome + ": sentou")


func _parada(nome: String, quando: String) -> void:
	conferir(_andou_sem_ele < 0.3, "%s: a viatura andou %.2f m sem o jogador (%s)" % [nome, _andou_sem_ele, quando])
	_andou_sem_ele = 0.0


func _ciclo(funcao: String, colega_dirige: bool) -> void:
	if not await _turno(funcao):
		return
	igual(Quartel.funcao_no_turno(Quartel.turno_atual.posto), funcao, "função")
	igual(Quartel.patrulha.colega_motorista() != "", colega_dirige, funcao + ": quem dirige")
	# A pé no pátio, com destino já escolhido e ordens vindas de todo lado.
	Quartel.patrulha.ir(CENTRO, "livre")
	await quadros(60)
	Quartel.levar_para(CENTRO, true)
	Quartel.patrulha.replanejar()
	await quadros(60)
	_vtr.dirigir_ate(CENTRO, {"urgente": true}) # ordem direta de outro sistema
	await quadros(60)
	_vtr.circular(40.0)
	await quadros(60)
	_parada(funcao, "a pé no pátio")
	conferir(not _vtr.tem_condutor, funcao + ": volante livre de boneco")
	Quartel.patrulha.ir(CENTRO, "livre")
	await quadros(2)
	_embarcar(funcao)
	_parada(funcao, "no instante do embarque")
	if colega_dirige:
		conferir(await ate(func(): return _vtr.velocidade_kmh() > 6.0, 40.0), funcao + ": sai com ele a bordo")
	else:
		await quadros(120)
		conferir(_vtr.parado(), funcao + ": só anda quando ele acelera")
		Input.action_press("mover_frente")
		await ate(func(): return _vtr.velocidade_kmh() > 6.0, 10.0)
		Input.action_release("mover_frente")
		conferir(_vtr.velocidade_kmh() > 4.0, funcao + ": o jogador dirige")
	_vtr.ligar_sirene(true)
	# Desce no susto, com ela ainda rolando: só vale o que andar depois de frear.
	conferir(await ate(func(): return _vtr.velocidade_kmh() < 11.0, 60.0), funcao + ": devagar para descer")
	_vtr.sair(Jogo.jogador)
	conferir(not _vtr.sirene, funcao + ": sirene cala ao descer")
	conferir(await ate(func(): return _vtr.parado(), 6.0), funcao + ": parou")
	_andou_sem_ele = 0.0
	Quartel.patrulha.replanejar()
	_vtr.ligar_sirene(true)
	await quadros(5)
	conferir(not _vtr.sirene, funcao + ": sirene não toca sem ele")
	await quadros(300)
	_parada(funcao, "a pé na rua")
	_embarcar(funcao + " de volta")
	_parada(funcao, "no reembarque")
	if colega_dirige:
		conferir(await ate(func(): return _vtr.velocidade_kmh() > 6.0, 40.0), funcao + ": segue depois do reembarque")
		conferir(Quartel.corpos_da_equipe().all(func(n): return n.veiculo == _vtr), funcao + ": ninguém ficou para trás")
	else:
		conferir(Jogo.jogador.assento == "motorista", funcao + ": de volta ao volante")
	_vigiando = false


func teste_p3() -> void:
	await _ciclo("P3", true)


func teste_p2() -> void:
	await _ciclo("P2", true)


func teste_encarregado() -> void:
	await _ciclo("encarregado", true)


func teste_motorista() -> void:
	await _ciclo("motorista", false)


func teste_rocam() -> void:
	await _ciclo("rocam", false)


func _colega(funcao: String) -> Node3D:
	for m: Dictionary in Quartel.equipe:
		if m.funcao == funcao:
			return Quartel.patrulha._corpo(m.id)
	return null


## Colega longe, em luta ou caído não deixa o jogador na mão.
func teste_volta_a_equipe() -> void:
	if not await _turno("P3"):
		return
	# Motorista em luta quando o jogador embarca: a viatura espera por ele e não anda com um boneco.
	var mot := _colega("motorista")
	_vtr.sair(mot)
	var alvo: Node3D = Populacao.criar(Populacao.nova_ficha("civil"), mot.global_position + Vector3(1.5, 0, 0), "teste")
	mot.agredir(alvo)
	var onde: Vector3 = _vtr.global_position
	_embarcar("motorista fora")
	await quadros(120)
	conferir(_vtr.global_position.distance_to(onde) < 0.3 and not _vtr.tem_condutor, "espera o motorista")
	mot.soltar()
	alvo.queue_free()
	conferir(await ate(func(): return _vtr.motorista == mot, 12.0), "o motorista volta ao volante")
	conferir(await ate(func(): return _vtr.velocidade_kmh() > 6.0, 30.0), "e sai")
	await ate(func(): return _vtr.velocidade_kmh() < 11.0, 60.0)
	_vtr.sair(Jogo.jogador)
	await ate(func(): return _vtr.parado(), 6.0)
	# Banco trocado (é o que a perseguição faz): ao descer, o lugar do jogador fica livre de novo.
	var enc := _colega("encarregado")
	_vtr.sair(enc)
	_vtr.entrar(Jogo.jogador, "passageiro")
	conferir(await ate(func(): return enc.veiculo == _vtr, 12.0), "o encarregado acha outro banco")
	_vtr.sair(Jogo.jogador)
	igual(enc.assento, "passageiro", "e devolve ao descer")
	conferir(_porta().pode_interagir(Jogo.jogador), "a porta do jogador abre")
	# Motorista caído: outro assume; sem ninguém, o jogador dirige.
	mot._cair("caido")
	Quartel.patrulha._garantir_motorista()
	conferir(_vtr.motorista != null and _vtr.motorista != mot, "outro colega assumiu")
	for n in Quartel.corpos_da_equipe():
		n._cair("caido")
	Quartel.patrulha._garantir_motorista()
	Quartel.patrulha._garantir_motorista()
	conferir(_vtr.assentos_permitidos.has("motorista"), "sem ninguém, o jogador pode dirigir")


## Com o detido a bordo, o colega leva à delegacia em vez de ficar parado no local.
func teste_conduz_a_delegacia() -> void:
	if not await _turno("P3"):
		return
	_vigiando = false
	Ocorrencias.ativa = {"id": 7, "tipo": "perturbacao", "pos": _vtr.global_position, "bairro": "centro", "prioridade": 2,
		"estado": "no_local", "natureza": "", "endereco": "", "criada": 0, "prazo": 99999, "dados": {"fase": "conducao", "detidos": []}}
	_embarcar("condução")
	await quadros(5)
	igual(Quartel.patrulha.rumo.get("tipo"), "ocorrencia", "tem rumo")
	var dp := Dados.vetor(Dados.lugar("delegacia").porta)
	conferir(Dados.vetor(Quartel.patrulha.rumo.get("pos", [0, 0, 0])).distance_to(dp) < 3.0, "rumo à delegacia")
	Ocorrencias.ativa = {}


func _correr(alvo: Node3D) -> void:
	await Operacoes.perseguir(alvo, _vtr, {"motivo": "Teste", "natureza": "Receptação", "roubado": true, "condutor": null})


## Perseguição com a equipe completa: o jogador vai no banco dele, o colega dirige e ninguém sai sem o jogador.
func teste_perseguicao_com_a_equipe() -> void:
	if not await _turno("P3"):
		return
	var r: PackedVector3Array = Veiculos.rota(Vector3(-100, 0, 2), Vector3(-10, 0, 2))
	var rumo: Vector3 = (r[1] - r[0]).slide(Vector3.UP).normalized()
	var t := Transform3D(Basis.looking_at(rumo), r[0] + Vector3.UP * 0.1)
	_vigiando = false
	_vtr.teleportar(t)
	Jogo.jogador.teleportar(Transform3D(Basis.IDENTITY, _vtr.ponto_porta("tras_dir") + Vector3.UP * 0.1))
	await quadros(30)
	_andou_sem_ele = 0.0
	_pos_antes = Vector3.INF
	_vigiando = true
	var alvo: Node3D = Veiculos.criar("hatch", t.translated(rumo * 16.0))
	alvo.tem_condutor = true
	_correr(alvo)
	await quadros(3)
	conferir(Operacoes.em_perseguicao(), "em perseguição")
	igual(Jogo.jogador.assento, "tras_dir", "no banco do P3")
	conferir(_vtr.motorista == _colega("motorista"), "o colega está ao volante")
	conferir(await ate(func(): return _vtr.velocidade_kmh() > 15.0, 20.0), "vai atrás")
	igual(_vtr.ia.modo, "seguir", "atrás do fugitivo, não do cartão")
	_parada("perseguição", "ao começar")
	_vtr.sair(Jogo.jogador)
	conferir(await ate(func(): return _vtr.parado(), 8.0), "para quando ele desce")
	_andou_sem_ele = 0.0
	await quadros(180)
	_parada("perseguição", "a pé")
	Operacoes.perseguicao().abortar()
	await quadros(5)
	_vtr.entrar(Jogo.jogador, "tras_dir")
	conferir(await ate(func(): return _vtr.velocidade_kmh() > 6.0, 40.0), "volta à patrulha")
	_vigiando = false
