extends "res://testes/caso.gd"
## Custo de CPU dos pedestres no pior caso: 24 pessoas, todas com a pose atualizada em todo quadro.
## Cronometra as chamadas direto; os monitores da engine guardam o pico e misturam os outros sistemas.


func teste_custo_de_24_pedestres() -> void:
	limite_segundos = 170.0
	await iniciar_partida()
	Relogio.reiniciar(12, 0)
	Mundo.sair_interior()
	Jogo.jogador.teleportar(Transform3D(Basis(), Vector3(-60, 0.2, 9.5)))
	Populacao.maximo = 38 # neste bairro, de dia, dá 24
	Populacao._encher = true
	await quadros(60)
	var g := Populacao.perto(Jogo.jogador.global_position, 100.0).filter(func(n): return n.passeando())
	Populacao.maximo = 34
	conferir(g.size() >= 20, "povoou: %d" % g.size())
	var partes := {"andar": 0.0, "pensar": 0.0, "pose": 0.0}
	for volta in 60:
		var a := Time.get_ticks_usec()
		for n in g:
			n._physics_process(1.0 / 60.0)
		var b := Time.get_ticks_usec()
		for n in g:
			n.corpo._acumulado = 1.0
			n.corpo._process(1.0 / 60.0)
		var c := Time.get_ticks_usec()
		partes.andar += (b - a) / 60000.0
		partes.pose += (c - b) / 60000.0
	var a := Time.get_ticks_usec()
	Populacao._cuidar_dos_pedestres()
	Populacao._ronda()
	partes.pensar = (Time.get_ticks_usec() - a) / 1000.0 * 4.0 / 60.0
	var total: float = partes.andar + partes.pensar + partes.pose
	print("CUSTO %d pessoas: %.2f ms por quadro %s" % [g.size(), total, partes])
	conferir(total < 2.0, "acima de 2 ms: %.2f" % total)
