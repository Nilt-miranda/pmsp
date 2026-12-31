extends "res://testes/rua_ponta_base.gd"
## Da patrulha ao BO: a denúncia na calçada e o roubado parado do dia.


func teste_denuncia_ate_o_bo() -> void:
	if not await _patrulha():
		return
	_escolha = "atender"
	conferir(await ate(func(): return Ocorrencias.rua.forcar("denuncia", {"motivo": "roubo"}), 25.0), "alguém acenou")
	var npc: Node3D = Ocorrencias.rua.atual().get("npc")
	conferir(await ate(func(): return not _fins.is_empty() or _vtr.parado() and Quartel.patrulha.rumo.get("ate", 0) > 0, 90.0), "o colega encostou")
	await quadros(90)
	if _fins.is_empty() and is_instance_valid(npc):
		await _descer()
		_ir(npc.global_position + Vector3(1.2, 0, 0))
		Ocorrencias.rua._alca.interagir(Jogo.jogador)
		await ate(func(): return not _fins.is_empty(), 10.0)
	igual(_fins, [["denuncia", "ocorrencia"]], "virou ocorrência")
	if Ocorrencias.ativa.is_empty():
		return
	var pos: Vector3 = Ocorrencias.ativa.pos
	igual(Ocorrencias.ativa.dados.origem, "denuncia", "origem")
	_embarcar()
	conferir(await ate(func(): return Ocorrencias.ativa.get("estado", "") == "no_local" or _vtr.parado() and _vtr.global_position.distance_to(pos) < 30.0, 150.0),
		"o colega leva até o lugar, a %.0f m" % _vtr.global_position.distance_to(pos))
	await _descer()
	_ir(Mundo.calcada_perto(pos))
	conferir(await ate(func(): return Ocorrencias.ativa.get("estado", "") == "no_local", 5.0), "chegou")
	conferir(Ocorrencias.ativa.dados.get("comunicada", false), "o COPOM ficou sabendo")
	if await _jogar_cena("denúncia"):
		if Ocorrencias.conducao != null:
			await _levar_ao_dp("denúncia")
		else:
			await _terminar("denúncia")
	print("       denúncia: nota %s, %s" % [_ultimo.get("r", {}).get("nota"), _ultimo.get("r", {}).get("resumo")])
	await _sem_sobra("denúncia")


## Volta o roubado parado do dia; o jogador só conhece a placa que está lendo no para-choque.
func _achar_parado() -> Node3D:
	conferir(not Veiculos.roubado_parado_do_dia().is_empty(), "há roubado parado hoje")
	var e: Dictionary = Veiculos.parados.lista[0]
	var vaga := Vector3(e.x, 0.0, e.z)
	# Vem de longe, de viatura, como em qualquer ronda.
	var eixo: Vector3 = Veiculos.malha.RUMOS[int(e.rumo)]
	_por_na_rua(vaga - eixo * 100.0, vaga)
	Quartel.patrulha.ir(vaga, "livre")
	conferir(await ate(func(): return Veiculos.por_placa(e.placa) != null, 30.0), "o carro aparece quando a viatura vem chegando")
	var v: Node3D = Veiculos.por_placa(e.placa)
	conferir(await ate(func(): return _vtr.global_position.distance_to(vaga) < 14.0 or _vtr.parado(), 60.0), "a viatura passa por ele")
	if v != null and _vtr.global_position.distance_to(vaga) > 30.0:
		_por_na_rua(vaga - eixo * 12.0, vaga)
	return v


func teste_roubado_parado_ate_o_bo() -> void:
	if not await _patrulha(true):
		return
	var v := await _achar_parado()
	if v == null:
		return
	igual(_comecos, [], "ninguém avisa do carro")
	var placa: String = v.ficha.placa
	var r: Dictionary = await Copom.consultar_placa(placa)
	conferir(r.get("situacao", "") in ["roubado", "furtado"], "o COPOM confirma a queixa: %s" % r)
	conferir(await ate(func(): return Ocorrencias.ativa.get("tipo", "") == "veiculo_localizado", 10.0), "a consulta abre a ocorrência")
	igual(_fins, [["roubado_parado", "ocorrencia"]], "acontecimento")
	if Ocorrencias.ativa.is_empty():
		return
	igual(Ocorrencias.ativa.dados.get("placa"), placa, "é a mesma placa")
	await _descer()
	_ir(v.global_position + v.global_basis.x * 2.5)
	conferir(await ate(func(): return Ocorrencias.ativa.get("estado", "") == "no_local", 5.0), "no local")
	if await _jogar_cena("roubado parado"):
		await _terminar("roubado parado")
	igual(Veiculos.consultar_placa(placa).situacao, "regular", "baixa na queixa")
	conferir(not Veiculos.parados.tem(placa) and not Veiculos.roubados_do_dia().any(func(f: Dictionary) -> bool: return f.placa == placa), "saiu da lista do dia")
	print("       roubado parado: nota %s" % _ultimo.get("r", {}).get("nota"))
	var no := v.get_instance_id()
	_ir(Mundo.calcada_perto(v.global_position + Vector3(150, 0, 150)))
	conferir(await ate(func(): return not is_instance_id_valid(no), 20.0), "o guincho leva o carro quando ninguém olha")
	await _sem_sobra("roubado parado")


func teste_salvar_com_roubado_parado() -> void:
	if not await _patrulha():
		return
	var v := await _achar_parado()
	if v == null:
		return
	var placa: String = v.ficha.placa
	var onde: Vector3 = v.global_position
	var lista: Array = Veiculos.parados.exportar()
	conferir(Salvamento.salvar(92), "salvou com o carro à vista")
	Veiculos.sortear_roubados()
	Relogio.avancar(30)
	conferir(await Jogo.carregar_jogo(92), "carregou")
	DirAccess.remove_absolute(Salvamento.caminho(92))
	Relogio.correndo = false
	Copom.automatico = false
	Interface.responder_teste = _responder
	igual(Veiculos.parados.exportar(), lista, "mesmos parados do dia")
	await quadros(90)
	_vtr = Quartel.viatura
	conferir(Quartel.em_servico and _vtr != null, "volta em serviço, com viatura")
	igual(Veiculos.lista().filter(func(x: Variant) -> bool: return is_instance_valid(x) and x.ficha.get("placa", "") == placa).size(), 1, "um carro só")
	v = Veiculos.por_placa(placa)
	if v == null:
		return
	conferir(v.global_position.distance_to(onde) < 0.5, "na mesma vaga")
	_zerar()
	await _descer()
	_ir(v.global_position + v.global_basis.x * 2.5)
	await quadros(5)
	await Copom.consultar_placa(placa)
	conferir(await ate(func(): return Ocorrencias.ativa.get("tipo", "") == "veiculo_localizado", 10.0), "depois de carregar, a placa ainda abre a ocorrência")
	conferir(await ate(func(): return Ocorrencias.ativa.get("estado", "") == "no_local", 5.0), "depois de carregar: no local, está %s, jogador a %.0f m" % [
		Ocorrencias.ativa.get("estado", ""), Jogo.jogador.global_position.distance_to(Ocorrencias.ativa.get("pos", Vector3.INF))])
	if not Ocorrencias.ativa.is_empty() and await _jogar_cena("depois de carregar"):
		await _terminar("depois de carregar")
	igual(Veiculos.consultar_placa(placa).situacao, "regular", "recuperado")
