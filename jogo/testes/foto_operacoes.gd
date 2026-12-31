extends Node
## Sequência de fotos da blitz ou da ROCAM em D:/pmsp/capturas/op_*.png.
## Uso: foto capturas/op_fim.png partida=1 codigo=res://testes/foto_operacoes.gd caso=blitz|perseguicao [ponto=av_sul]

const Casos := preload("res://operacoes/casos.gd")
var _cam: Camera3D


func preparar(_raiz: Node) -> void:
	var a := {}
	for s in OS.get_cmdline_user_args():
		if s.contains("="):
			a[s.get_slice("=", 0)] = s.substr(s.find("=") + 1)
	Relogio.reiniciar(int(a.get("hora", "21")), 0)
	Relogio.minutos += 3 * 1440
	Mundo.sair_interior()
	Jogo.jogador.vestir(true)
	_cam = Camera3D.new()
	_cam.fov = 60.0
	add_child(_cam)
	if a.get("caso", "blitz") == "blitz":
		await _blitz(a.get("ponto", "av_sul"))
	else:
		await _perseguicao()


func tirar(nome: String, pos: Vector3, olhar: Vector3) -> void:
	_cam.make_current()
	_cam.global_position = pos
	_cam.look_at(olhar)
	_cam.reset_physics_interpolation()
	for i in 8:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("D:/pmsp/capturas/op_%s.png" % nome)


func _espera(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _blitz(ponto: String) -> void:
	Operacoes.iniciar_blitz(ponto)
	var b: Node = Operacoes.controle()
	Jogo.jogador.teleportar(Transform3D(Basis.looking_at(-b._d), b.local(-9.0, 4.8, 0.2)))
	await _espera(0.5)
	for item in b._faltam.duplicate():
		b._montar(item)
	b._proximo = 1 << 40
	await _espera(3.0)
	if ponto != "av_sul":
		await tirar(ponto + "_1", b.local(-46, -2.5, 3.0), b.local(-10, 1.5, 0.5))
		await tirar(ponto + "_2", b.local(-12, -4.5, 3.6), b.local(6, 3, 0.8))
		return
	await tirar("ponto", b.local(-46, -2.5, 3.0), b.local(-10, 1.5, 0.5))
	await tirar("placa", b.local(-39, 1.5, 1.6), b.local(-33, 3.4, 0.9))
	await tirar("baia", b.local(-9, -3.5, 2.6), b.local(6, 3, 0.8))
	await tirar("equipe", b.local(-18.5, 1.2, 1.7), b.local(-13, 3.4, 1.1))
	await tirar("cavaletes", b.local(9.0, 0.6, 1.7), b.local(15, 3.4, 0.7))
	var c: Dictionary = b.criar_carro(Casos.criar("crime"))
	for i in 400:
		if b.candidato == c:
			break
		await _espera(0.1)
	await tirar("candidato", b.local(-8.0, 3.4, 1.8), b.local(-30, 0.2, 0.6))
	b.mandar_encostar(c)
	for i in 16:
		await _espera(1.0)
		print("t=%.0f estado=%s f=%.1f l=%.1f vel=%.1f" % [i + 1.0, c.estado, b.adiante(c.v.global_position), (c.v.global_position - b._base).dot(b._lat), c.v.velocidade_kmh()])
		if c.estado == "baia":
			break
	Jogo.jogador.teleportar(Transform3D(Basis.looking_at(-b._lat), b.local(2.4, 4.7, 0.2)))
	await tirar("parado", b.local(-6, 5.6, 1.9), b.local(3, 2.9, 0.9))
	await tirar("condutor", b.local(1.0, -0.8, 1.6), b.local(2.6, 2.6, 1.0))
	Operacoes.usar_tecla_abordar()
	await _espera(1.0)

	await tirar("folha", b.local(-3, 5.4, 1.8), b.local(3, 2.7, 1.0))


func _perseguicao() -> void:
	var r: PackedVector3Array = Veiculos.rota(Vector3(-100, 0, 4), Vector3(-10, 0, 4))
	var rumo := (r[1] - r[0]).slide(Vector3.UP).normalized()
	var t := Transform3D(Basis.looking_at(rumo), r[0] + Vector3.UP * 0.1)
	Carreira.ocorrencias_atendidas = 20
	var ficha: Dictionary = Veiculos.nova_ficha("moto")
	ficha.situacao = "roubado"
	Veiculos.registro[ficha.placa] = ficha
	var minha: Node3D = Veiculos.criar("moto_rocam", t)
	var alvo: Node3D = Veiculos.criar("moto", t.translated(rumo * 16.0), ficha)
	Operacoes.perseguir(alvo, minha, {"motivo": "Moto roubada", "natureza": "Receptação", "roubado": true, "condutor": null})
	await _espera(3.0)
	var p: Node = Operacoes.perseguicao()
	p.passar_qth()
	p.pedir_cerco()
	var o: Vector3 = alvo.global_position
	var d: Vector3 = -alvo.global_basis.z
	await tirar("fuga", o - d * 9.0 + Vector3(0, 2.6, 0), o + d * 6.0)
	p._armar_cerco()
	var centro: Vector3 = p.centro(p._no_cerco)
	await _espera(0.7)
	for v: Node3D in p._soltos:
		print("cerco: ", v.name, " ", v.global_position, " centro ", centro)
	var vir: Vector3 = (centro - p.centro(p._nos[0])).normalized()
	await tirar("cerco", centro - vir * 9.0 + Vector3(0, 2.2, 0) + vir.cross(Vector3.UP) * 2.0, centro + vir * 5.0)
	p._concluir("queda")
	await _espera(2.0)
	o = p.condutor.global_position if is_instance_valid(p.condutor) else alvo.global_position
	print("queda: condutor ", o, " moto ", alvo.global_position, " de lado ", alvo.global_basis.y)
	await tirar("queda", (o + alvo.global_position) / 2.0 + Vector3(6, 4.0, 6), (o + alvo.global_position) / 2.0)
