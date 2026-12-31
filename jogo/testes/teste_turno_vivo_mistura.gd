extends "res://testes/turno_vivo_base.gd"
## A mistura em vários turnos: a viatura anda 20 m por minuto de jogo, aos saltos, pelo caminho que o colega escolheu.
## O sorteio, os lugares e os prazos são os do jogo; só a física entre um minuto e outro é pulada.

const TURNOS := 4
var _preparos := {} ## tipo -> quantas vezes a rua montou a cena
var _ultimo_ev := -1


func teste_mistura() -> void:
	if not await _sair_para_a_rua():
		return
	Interface.responder_teste = func(titulo: String, _t: String, ops: Array) -> int:
		if titulo == "Pessoa que chamou":
			return ops.map(func(o: Dictionary) -> String: return o.get("id", "")).find("copom")
		return 0
	var tipos := {}
	var por_turno: Array = []
	for n in TURNOS:
		diario.clear()
		chamados.clear()
		_lidas.clear()
		await _turno_aos_saltos()
		var c := _contar()
		por_turno.append(c)
		for t: String in c:
			tipos[t] = tipos.get(t, 0) + c[t]
		_relatar("turno %d" % (n + 1))
		if n < TURNOS - 1:
			await _outro_turno(n)
	print("       em %d turnos: %s | montados: %s" % [TURNOS, tipos, _preparos])
	for t: String in tipos:
		conferir(tipos[t] > 0, "nenhum acontecimento do tipo %s em %d turnos" % [t, TURNOS])
	var total: int = tipos.values().reduce(func(a: int, b: int) -> int: return a + b)
	conferir(total >= TURNOS * 2 and total <= TURNOS * 10, "%d acontecimentos em %d turnos" % [total, TURNOS])
	conferir(tipos.denuncia <= total * 0.75, "quase tudo é denúncia: %s" % tipos)


## Mesmo carro e equipe, mais 12 h pela frente: noite e dia alternam.
func _outro_turno(n: int) -> void:
	Ocorrencias.rua.encerrar("cancelado")
	if not Ocorrencias.ativa.is_empty():
		Ocorrencias.encerrar({"exito": true, "nota": 80})
	Veiculos.sortear_roubados()
	var t: Dictionary = Quartel.turno_atual
	t.fim = Relogio.minutos + 720
	t.inicio = Relogio.minutos
	t.metas = Quartel.patrulha.criar_metas(t)
	t.meta = 0
	Quartel.patrulha.replanejar()
	Ocorrencias.rua.ao_iniciar_servico()
	Ocorrencias._proxima = Relogio.minutos + randi_range(35, 90)
	await quadros(3)


func _turno_aos_saltos() -> void:
	var fim: int = Quartel.turno_atual.fim
	while Relogio.minutos < fim - 1:
		Relogio.avancar(1)
		Vida.fome = 80.0
		Vida.energia = 90.0
		var v: Node3D = Quartel.viatura
		var rumo: Dictionary = Quartel.patrulha.rumo
		if v.ia != null and v.ia.modo != "" and not rumo.is_empty() and _aberto.get("tipo", "") != "denuncia":
			_saltar(v, Dados.vetor(rumo.pos))
		await quadros(4)
		_ler_placas(v)
		_observar()
		var ev: Dictionary = Ocorrencias.rua.atual()
		if ev.get("tipo", "") == "denuncia" and ev.fase == "espera" and not Interface.escolhendo():
			Ocorrencias.rua.conversar()
		var oc: Dictionary = Ocorrencias.ativa
		if not oc.is_empty() and Relogio.minutos - int(oc.dados.get("aceita_em", 0)) >= ATENDE:
			Ocorrencias.encerrar({"exito": true, "nota": 80, "detidos": 0, "resumo": "teste"})


func _saltar(v: Node3D, para: Vector3) -> void:
	var r: PackedVector3Array = Veiculos.rota(v.global_position, para, -v.global_basis.z)
	var falta := 20.0
	for i in range(1, r.size()):
		var d := r[i - 1].distance_to(r[i])
		if d >= falta or i == r.size() - 1:
			if d > 0.1:
				var p := r[i - 1].lerp(r[i], minf(falta / d, 1.0))
				v.teleportar(Transform3D(Basis.looking_at((r[i] - r[i - 1]).slide(Vector3.UP)), Vector3(p.x, v.global_position.y, p.z)))
			return
		falta -= d


## Conta o que foi montado, mesmo que o jogador nunca perceba.
func _observar() -> void:
	var ev: Dictionary = Ocorrencias.rua.atual()
	if ev.is_empty() or int(ev.id) == _ultimo_ev:
		return
	_ultimo_ev = ev.id
	_preparos[ev.tipo] = _preparos.get(ev.tipo, 0) + 1
