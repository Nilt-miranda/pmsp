extends "res://testes/rua_ponta_base.gd"
## Da patrulha à delegacia: o roubado visto pela câmera e o flagrante, os dois com prisão.


## Quem dirige roubado pode correr ao ouvir a placa, mesmo calmo: isso é do jogo, e aí a prisão é tentada de novo.
func teste_camera_ate_o_dp() -> void:
	for vez in 3:
		if await _camera_ate_o_dp():
			return
		print("       câmera: o condutor fugiu na tentativa %d" % (vez + 1))
	erros.append("câmera: o condutor fugiu três vezes seguidas")


## Devolve false só quando o condutor fugiu.
func _camera_ate_o_dp() -> bool:
	if not await _patrulha(true):
		return true
	var f: Dictionary = Veiculos.roubado_fora_de_cena()
	conferir(not f.is_empty(), "há roubado rodando")
	# Só a reação de quem dirige é fixada: aqui interessa a prisão, não a fuga.
	f.resposta = "obedeceu"
	conferir(await ate(func(): return Ocorrencias.rua.forcar("camera", {"ficha": f}), 25.0), "a câmera avisou")
	var v: Node3D = Ocorrencias.rua.atual().veiculo
	conferir(await ate(func(): return Ocorrencias.rua.atual().get("fase", "") == "busca", 40.0), "aceitou procurar")
	igual(_comecos, ["camera"], "acontecimento")
	conferir(await ate(func(): return is_instance_valid(v) and v.velocidade_kmh() > 10.0, 30.0), "o carro está rodando")
	if not is_instance_valid(v):
		return true
	var c: Dictionary = v.ficha_condutor()
	c.merge({"reacao_forcada": "obedeceu", "cooperacao": 100.0, "temperamento": "calmo", "armado": ""}, true)
	# A viatura alcança o carro na mesma mão.
	_vtr.teleportar(Transform3D(v.global_basis, v.global_position + v.global_basis.z * 16.0 + Vector3.UP * 0.1))
	conferir(Copom.has_method("encerrar_camera") and not Copom._camera.is_empty(), "a placa está no visor")
	_plano = ["calmo", "papeis", "placa", "motivo"]
	_depois = ["roubado", "decidir", "detido"]
	var sessao := {"r": {}}
	var abordar := func() -> void: sessao.r = await Abordagem.abordar(v)
	abordar.call()
	conferir(await ate(func(): return not Abordagem.em_andamento or v.parado() and v.ia.modo == "", 70.0), "mandou encostar e parou")
	igual(_fins, [["camera", "achado"]], "achou o carro da câmera")
	await _descer()
	_ir(v.ponto_porta("motorista") + (v.ponto_porta("motorista") - v.global_position).slide(Vector3.UP).normalized() * 0.6)
	conferir(await ate(func(): return not Abordagem.em_andamento, 120.0), "a abordagem acaba")
	if sessao.r.get("decisao", "") == "fugiu":
		return false
	igual(sessao.r.get("decisao", ""), "detido", "deteve o condutor: %s" % [_menus.slice(-12)])
	if not await ate(func(): return Ocorrencias.ativa.get("tipo", "") == "conducao", 5.0):
		erros.append("câmera: sem condução ao DP")
		return true
	igual(Ocorrencias.ativa.dados.origem, "camera", "o BO sabe que veio da câmera")
	conferir(Copom._camera.is_empty(), "a placa sai do visor")
	var placa: String = f.placa
	var no := v.get_instance_id() # o guincho leva o carro enquanto a equipe vai ao DP
	await _levar_ao_dp("câmera")
	print("       câmera: nota %s" % _ultimo.get("r", {}).get("nota"))
	igual(Veiculos.consultar_placa(placa).situacao, "regular", "recuperado: baixa na queixa")
	conferir(not Veiculos.roubados_do_dia().any(func(x: Dictionary) -> bool: return x.placa == placa), "saiu da lista do dia")
	conferir(await ate(func(): return not is_instance_id_valid(no), 20.0), "o carro apreendido não fica na rua para sempre")
	await _sem_sobra("câmera")
	return true


## O autor pode escapar da equipe: também é do jogo, e o flagrante é tentado de novo.
func teste_flagrante_ate_o_dp() -> void:
	for vez in 3:
		if await _flagrante_ate_o_dp():
			return
		print("       flagrante: o autor escapou na tentativa %d" % (vez + 1))
	erros.append("flagrante: o autor escapou três vezes seguidas")


## Devolve false só quando o autor escapou; a ocorrência sem preso também é levada até o BO.
func _flagrante_ate_o_dp() -> bool:
	if not await _patrulha():
		return true
	conferir(await _ver_o_crime(), "o jogador vê acontecer")
	conferir(await ate(func(): return not Ocorrencias.ativa.is_empty(), 20.0), "comunicou e assumiu")
	if Ocorrencias.ativa.is_empty():
		return true
	igual(Ocorrencias.ativa.dados.origem, "flagrante", "origem")
	conferir(await ate(func(): return _vtr.parado() or _vtr.global_position.distance_to(Ocorrencias.ativa.pos) < 20.0, 60.0), "o colega chega junto")
	await _descer()
	var autor: Dictionary = Ocorrencias.roteiro.atores.get("autor", {})
	if is_instance_valid(autor.get("no")):
		_ir(autor.no.global_position + Vector3(3, 0, 0))
	conferir(await ate(func(): return Ocorrencias.ativa.get("estado", "") == "no_local", 5.0), "no local")
	if not await _jogar_cena("flagrante"):
		return true
	var preso: bool = Ocorrencias.conducao != null
	if preso:
		await _levar_ao_dp("flagrante")
	else:
		await _terminar("flagrante")
	print("       flagrante: nota %s" % _ultimo.get("r", {}).get("nota"))
	await _sem_sobra("flagrante")
	return preso


## Roubo montado adiante da viatura, até o jogador ver. A cena que a viatura deixou para trás sem ver (mais de 176 m) é
## montada de novo, como a rua faz; se ela sumir por qualquer outro motivo, é defeito.
func _ver_o_crime() -> bool:
	for vez in 4:
		if not await ate(func(): return Ocorrencias.rua.forcar("flagrante", {"ocorrencia": "roubo_pedestre"}), 25.0):
			erros.append("flagrante: não montou")
			return false
		var pos: Vector3 = Ocorrencias.rua.atual().pos
		var perto := INF
		for i in 60 * 60:
			await get_tree().physics_frame
			if not _comecos.is_empty() or not Ocorrencias.ativa.is_empty():
				print("       flagrante visto na tentativa %d, a %.0f m" % [vez + 1, Jogo.jogador.global_position.distance_to(pos)])
				return true
			var d: float = Jogo.jogador.global_position.distance_to(pos)
			perto = minf(perto, d)
			if Ocorrencias.rua.atual().is_empty():
				print("       flagrante sem ser visto: a viatura chegou a %.0f m e estava a %.0f m (rumo %s)" % [perto, d, Quartel.patrulha.rumo.get("tipo", "")])
				conferir(d > 170.0, "a cena sumiu a %.0f m, sem a viatura ter ido embora" % d)
				break
		if not Ocorrencias.rua.atual().is_empty():
			erros.append("flagrante: em 60 s nem foi visto nem acabou, viatura a %.0f m, %.0f km/h, rumo %s" % [Jogo.jogador.global_position.distance_to(pos), _vtr.velocidade_kmh(), Quartel.patrulha.rumo])
			return false
	return false
