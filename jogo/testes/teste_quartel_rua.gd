extends "res://testes/quartel_base.gd"
## Rua viva do lado da viatura: encostar para quem chama, falas dos colegas e volta ao rumo que havia.

const INICIO := Vector3(-100, 0, 2)

var _vtr: Node3D
var _pessoa: Node3D


func _turno(funcao: String) -> bool:
	await iniciar_partida()
	Relogio.correndo = false
	Mundo.sair_interior()
	Carreira.funcao = funcao
	await _assumir()
	if not Quartel.em_servico:
		return false
	Veiculos.transito.ligado = false
	Ocorrencias._proxima = 1 << 40
	_vtr = Quartel.viatura
	return true


## Viatura já rodando na avenida, com um passeio escolhido, e uma pessoa na calçada adiante.
func _rodando(funcao: String, adiante: float) -> bool:
	if not await _turno(funcao):
		return false
	var r: PackedVector3Array = Veiculos.rota(INICIO, Vector3(60, 0, 2))
	var rumo: Vector3 = (r[1] - r[0]).slide(Vector3.UP).normalized()
	_vtr.teleportar(Transform3D(Basis.looking_at(rumo), r[0] + Vector3.UP * 0.1))
	_vtr.entrar(Jogo.jogador, Quartel.assento_do_jogador())
	Quartel.patrulha.ir(Vector3(100, 0, 2), "livre")
	var onde: Vector3 = Mundo.calcada_perto(r[0] + rumo * adiante + rumo.cross(Vector3.UP) * 6.0)
	_pessoa = Populacao.criar(Populacao.nova_ficha("civil"), onde + Vector3.UP * 0.05, "teste")
	return true


func _distancia() -> float:
	return _vtr.global_position.distance_to(_pessoa.global_position)


func teste_encosta_e_retoma() -> void:
	if not await _rodando("P3", 60.0):
		return
	conferir(await ate(func(): return _vtr.velocidade_kmh() > 15.0, 15.0), "rodando")
	_menu({"Tem gente": "Encostar"})
	conferir(await Quartel.patrulha.encostar_para(_pessoa), "aceitou parar")
	igual(Quartel.patrulha.rumo.tipo, "rua", "rumo da rua")
	conferir(await ate(func(): return Quartel.patrulha.rumo.get("ate", 0) > 0 and _vtr.parado(), 40.0), "parou")
	conferir(_distancia() < 16.0, "perto da pessoa (%.0f m)" % _distancia())
	conferir(not _vtr.sirene and not _vtr.giroflex, "sem sirene nem giroflex")
	igual(Quartel.patrulha.exportar().rumo.get("tipo"), "livre", "o save guarda o rumo de antes")
	var onde: Vector3 = _vtr.global_position
	Quartel.patrulha.minuto(Relogio.minutos)
	_vtr.sair(Jogo.jogador)
	await quadros(300)
	conferir(_vtr.global_position.distance_to(onde) < 0.5, "espera com o jogador a pé")
	_vtr.entrar(Jogo.jogador, Quartel.assento_do_jogador())
	igual(Quartel.patrulha.rumo.get("tipo"), "livre", "retoma o passeio")
	conferir(await ate(func(): return _vtr.velocidade_kmh() > 10.0, 20.0), "e segue")


func teste_recusa_segue() -> void:
	if not await _rodando("P2", 60.0):
		return
	await ate(func(): return _vtr.velocidade_kmh() > 15.0, 15.0)
	_menu({"Tem gente": "Seguir"})
	conferir(not await Quartel.patrulha.encostar_para(_pessoa), "recusou")
	igual(Quartel.patrulha.rumo.get("tipo"), "livre", "mesmo rumo")
	# Chegar junto da pessoa com a pergunta ainda na tela não faz a viatura ir embora.
	Quartel.patrulha._perguntando = true
	Quartel.patrulha._ao_chegar()
	igual(Quartel.patrulha.rumo.ate, 0, "espera a resposta")
	Quartel.patrulha._perguntando = false
	conferir(await ate(func(): return _distancia() > 45.0 and _vtr.velocidade_kmh() > 15.0, 60.0), "passou e foi embora")


## Já em cima da pessoa: para ali, sem dar a volta na quadra.
func teste_encosta_em_cima() -> void:
	if not await _rodando("encarregado", 45.0):
		return
	conferir(await ate(func(): return _distancia() < 16.0, 30.0), "chegando")
	_menu({"Tem gente": "Encostar"})
	conferir(await Quartel.patrulha.encostar_para(_pessoa), "aceitou")
	conferir(await ate(func(): return Quartel.patrulha.rumo.get("ate", 0) > 0 and _vtr.parado(), 20.0), "parou logo")
	conferir(_distancia() < 30.0, "a %.0f m" % _distancia())
	# Ninguém desce: passado o prazo, a patrulha continua sozinha.
	Quartel.patrulha.minuto(Quartel.patrulha.rumo.ate)
	igual(Quartel.patrulha.rumo.get("tipo"), "livre", "desiste de esperar")


## Dirigindo o jogador, ou a pé, o colega comenta e a viatura não faz nada por conta própria.
func teste_jogador_dirige_ou_esta_a_pe() -> void:
	if not await _turno("motorista"):
		return
	_pessoa = Populacao.criar(Populacao.nova_ficha("civil"), Jogo.jogador.global_position + Vector3(4, 0.1, 0), "teste")
	_menu({})
	var onde: Vector3 = _vtr.global_position
	conferir(not await Quartel.patrulha.encostar_para(_pessoa), "a pé")
	_vtr.entrar(Jogo.jogador, "motorista")
	conferir(not await Quartel.patrulha.encostar_para(_pessoa), "dirigindo")
	await quadros(120)
	conferir(_vtr.global_position.distance_to(onde) < 0.5, "a viatura não se mexe")
	conferir(_menus.all(func(m: String) -> bool: return not m.begins_with("Tem gente")), "sem pergunta")
