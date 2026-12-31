extends "res://testes/quartel_base.gd"
## O acontecimento de verdade (Ocorrencias.rua) com a viatura do turno: do aceno ao rumo retomado.

var _vtr: Node3D
var _fim := []


func _na_avenida() -> bool:
	await iniciar_partida()
	Relogio.correndo = false
	Mundo.sair_interior()
	await _assumir()
	if not Quartel.em_servico:
		return false
	Veiculos.transito.ligado = false
	Ocorrencias._proxima = 1 << 40
	Ocorrencias.rua.ligada = false # só o que o teste mandar
	Ocorrencias.rua.terminou.connect(_ao_terminar)
	_vtr = Quartel.viatura
	var r: PackedVector3Array = Veiculos.rota(Vector3(-100, 0, 2), Vector3(60, 0, 2))
	_vtr.teleportar(Transform3D(Basis.looking_at((r[1] - r[0]).slide(Vector3.UP)), r[0] + Vector3.UP * 0.1))
	_vtr.entrar(Jogo.jogador, Quartel.assento_do_jogador())
	Quartel.patrulha.ir(Vector3(100, 0, 2), "livre")
	return await ate(func(): return _vtr.velocidade_kmh() > 12.0, 20.0)


func _exit_tree() -> void:
	super()
	Ocorrencias.rua.encerrar("cancelado")
	if Ocorrencias.rua.terminou.is_connected(_ao_terminar):
		Ocorrencias.rua.terminou.disconnect(_ao_terminar)
	Ocorrencias.rua.ligada = true


func _ao_terminar(_ev: Dictionary, como: String) -> void:
	_fim.append(como)


func _forcar(tipo: String, dados := {}) -> bool:
	return await ate(func(): return Ocorrencias.rua.forcar(tipo, dados), 25.0)


## Quem chama pode estar na calçada do lado de lá: aí a conversa é a pé, e a viatura espera.
func teste_denuncia_atendida() -> void:
	conferir(await _na_avenida(), "rodando")
	_menu({"Tem gente": "Encostar", "Pessoa que chamou": "Passar ao COPOM"})
	conferir(await _forcar("denuncia", {"motivo": "garagem"}), "alguém acenou")
	conferir(await ate(func(): return not _fim.is_empty() or (Quartel.patrulha.rumo.get("ate", 0) > 0 and _vtr.parado()), 90.0),
		"encostou" + _situacao())
	await quadros(120) # tempo de a conversa abrir pela janela
	if _fim.is_empty():
		conferir(_vtr.global_position.distance_to(Ocorrencias.rua.atual().get("pos", Vector3.INF)) < 25.0, "perto" + _situacao())
		_vtr.sair(Jogo.jogador)
		var n: Node3D = Ocorrencias.rua.atual().npc
		Jogo.jogador.teleportar(Transform3D(Basis.IDENTITY, n.global_position + Vector3(1.0, 0.1, 0)))
		var onde: Vector3 = _vtr.global_position
		Ocorrencias.rua.conversar()
		conferir(await ate(func(): return not _fim.is_empty(), 10.0), "conversou a pé")
		conferir(_vtr.global_position.distance_to(onde) < 0.5, "a viatura esperou")
		_vtr.entrar(Jogo.jogador, Quartel.assento_do_jogador())
	igual(_fim, ["copom"], "passou ao COPOM")
	igual(Quartel.patrulha.rumo.get("tipo"), "livre", "rumo de antes")
	conferir(await ate(func(): return _vtr.velocidade_kmh() > 10.0, 30.0), "a patrulha segue")


func teste_denuncia_recusada() -> void:
	conferir(await _na_avenida(), "rodando")
	_menu({"Tem gente": "Seguir"})
	conferir(await _forcar("denuncia", {"motivo": "garagem"}), "alguém acenou")
	conferir(await ate(func(): return not _fim.is_empty(), 90.0), "acabou sozinha")
	igual(_fim, ["ignorado"], "sem punição")
	igual(_comunicacoes(), [], "sem comunicação")
	igual(Quartel.patrulha.rumo.get("tipo"), "livre", "mesmo rumo")


func teste_flagrante_com_a_equipe() -> void:
	conferir(await _na_avenida(), "rodando")
	_menu({})
	conferir(await _forcar("flagrante", {"ocorrencia": "briga_bar", "ja": true}), "crime à vista")
	var onde: Vector3 = Ocorrencias.rua.atual().pos
	conferir(await ate(func(): return _vtr.parado() and _vtr.global_position.distance_to(Vector3(onde.x, 0, onde.z)) < 25.0, 60.0), "o colega encostou" + _situacao())
	_vtr.sair(Jogo.jogador)
	if Ocorrencias.ativa.is_empty():
		Jogo.jogador.teleportar(Transform3D(Basis.IDENTITY, Mundo.calcada_perto(onde) + Vector3.UP * 0.1))
	conferir(await ate(func(): return not Ocorrencias.ativa.is_empty(), 10.0), "virou ocorrência")
	igual(_fim, ["ocorrencia"], "fim do acontecimento")
	await quadros(10)
	conferir(Quartel.corpos_da_equipe().filter(func(n): return n.veiculo == null).size() >= 2,
		"a equipe desceu (viatura a %.0f m)" % _vtr.global_position.distance_to(Ocorrencias.ativa.get("pos", Vector3.ZERO)))
	conferir(not _vtr.sirene, "sem sirene")


## Para a mensagem de falha: onde ficaram a viatura e quem chamou.
func _situacao() -> String:
	var ev: Dictionary = Ocorrencias.rua.atual()
	var pos: Vector3 = ev.get("pos", Vector3.ZERO)
	return " (rumo %s, viatura %s a %.0f km/h, ia '%s', acontecimento %s em %s, local %s, a %.1f m)" % [Quartel.patrulha.rumo,
		_vtr.global_position.round(), _vtr.velocidade_kmh(), _vtr.ia.modo if _vtr.ia else "", ev.get("fase", "nada"), pos.round(),
		_vtr.to_local(pos).round(), _vtr.global_position.distance_to(pos)]
