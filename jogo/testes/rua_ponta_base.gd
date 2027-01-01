extends "res://testes/ocorrencias_viva_comum.gd"
## Rua viva de ponta a ponta: viatura do turno com a equipe, colega ao volante, rádio de verdade (sem Copom.automatico),
## abordagem, condução e delegacia. O teste só responde menus, desce, anda até a pessoa e aperta E.

var _vtr: Node3D
var _plano: Array = [] ## ids da abordagem, em ordem
var _depois: Array = []
var _menus: Array = []


func _responder(titulo: String, texto: String, ops: Array) -> int:
	var i := _resposta(titulo, texto, ops)
	_menus.append("%s → %s" % [titulo.left(40), ops[i].texto if i >= 0 else "-"])
	return i


func _resposta(titulo: String, texto: String, ops: Array) -> int:
	if titulo == "Tem gente chamando a viatura" or titulo.begins_with("Comunicar"):
		return 0
	if Abordagem.em_andamento:
		var ids := ops.map(func(o: Dictionary) -> String: return str(o.get("id", "")) if o.get("bloqueada", "") == "" else "-")
		for id: String in _plano:
			if ids.has(id):
				_plano.erase(id)
				return ids.find(id)
		for id: String in _depois:
			if ids.has(id):
				return ids.find(id)
	return super._responder(titulo, texto, ops)


## Sai do pátio com a viatura e a equipe, como na preleção, e roda pela avenida com o trânsito ligado ou não.
func _patrulha(transito := false) -> bool:
	await iniciar_partida()
	Relogio.correndo = false
	Mundo.sair_interior()
	Relogio.avancar(90) # 7h, hora do turno
	Jogo.jogador.vestir(true)
	Combate.receber_arma("pistola", 15, 30)
	Combate.set("luta_automatica", 1.0) # a briga tem teste próprio; aqui o jogador vence
	Quartel.marcar_chegada()
	Quartel.patrulha.sair_do_patio()
	Copom.automatico = false
	Ocorrencias._proxima = 1 << 40
	Ocorrencias.rua._proximo = 1 << 40 # só o que o teste mandar
	Veiculos.transito.ligado = transito
	_vtr = Quartel.viatura
	if _vtr == null:
		erros.append("sem viatura")
		return false
	await _rodar_na_avenida()
	_zerar()
	return true


func _rodar_na_avenida() -> void:
	_por_na_rua(Vector3(-100, 0, 2), Vector3(60, 0, 2))
	_embarcar()
	Quartel.patrulha.ir(Vector3(100, 0, 2), "livre")
	conferir(await ate(func(): return _vtr.velocidade_kmh() > 12.0, 25.0), "o colega sai rodando")


func _por_na_rua(de: Vector3, para: Vector3) -> void:
	var r: PackedVector3Array = Veiculos.rota(de, para)
	_vtr.teleportar(Transform3D(Basis.looking_at((r[1] - r[0]).slide(Vector3.UP)), r[0] + Vector3.UP * 0.1))


func _embarcar() -> void:
	if Jogo.jogador.veiculo == null:
		_ir(_vtr.ponto_porta(Quartel.assento_do_jogador()))
		_vtr.entrar(Jogo.jogador, Quartel.assento_do_jogador())


func _descer() -> void:
	if Jogo.jogador.veiculo != null:
		Jogo.jogador.veiculo.sair(Jogo.jogador)
	await quadros(5)


## Leva quem está preso ao DP na viatura e registra o BO no balcão. Só o trajeto pode ser abreviado.
func _levar_ao_dp(quem: String) -> void:
	igual(Ocorrencias.ativa.get("dados", {}).get("fase", ""), "conducao", quem + ": vai para a condução")
	if Ocorrencias.conducao == null:
		return
	var preso: Dictionary = Ocorrencias.ativa.dados.detidos[0]
	# A viatura pode ter ficado longe da cena: o jogador chama e ela vem. Aqui ela já aparece do lado.
	if _vtr.global_position.distance_to(Jogo.jogador.global_position) > 12.0:
		_por_na_rua(Jogo.jogador.global_position, Dados.vetor(Dados.lugar("delegacia").porta))
	await quadros(40)
	conferir(is_instance_valid(Ocorrencias.conducao._alca_viatura) and Ocorrencias.conducao._alca_viatura.ativo, quem + ": a viatura oferece embarcar o detido")
	if is_instance_valid(Ocorrencias.conducao._alca_viatura):
		Ocorrencias.conducao._alca_viatura.interagir(Jogo.jogador)
	igual(preso.estado, "viatura", quem + ": detido no compartimento")
	_embarcar()
	var dp := Dados.vetor(Dados.lugar("delegacia").porta)
	Relogio.correndo = true # a cada minuto o colega confere se ficou parado à toa
	if not await ate(func(): return _vtr.velocidade_kmh() > 8.0, 12.0):
		print("       %s: demorou a sair%s" % [quem, _por_que_nao_sai()])
	conferir(await ate(func(): return _vtr.velocidade_kmh() > 8.0, 40.0), quem + ": o colega sai para o DP" + _por_que_nao_sai())
	conferir(Dados.vetor(Quartel.patrulha.rumo.get("pos", [0, 0, 0])).distance_to(dp) < 3.0, quem + ": rumo é a delegacia")
	conferir(await ate(func(): return _vtr.global_position.distance_to(dp) < 50.0 and _vtr.parado(), 150.0),
		quem + ": a viatura chega ao DP, está a %.0f m%s" % [_vtr.global_position.distance_to(dp), _por_que_nao_sai()])
	Relogio.correndo = false
	await _descer()
	Mundo.entrar_interior("delegacia")
	await quadros(5)
	igual(Ocorrencias._alcas_dp.size(), 2, quem + ": pontos da delegacia")
	if Ocorrencias._alcas_dp.size() < 2:
		return
	Ocorrencias._alcas_dp[0].interagir(Jogo.jogador)
	igual(preso.estado, "entregue", quem + ": preso apresentado")
	conferir(Ocorrencias._alcas_dp[1].ativo, quem + ": balcão do BO ativo")
	Ocorrencias._alcas_dp[1].interagir(Jogo.jogador)
	conferir(is_instance_valid(Ocorrencias._tela), quem + ": folha do BO aberta")
	Ocorrencias.assinar_bo(_pela_caderneta(quem))
	await quadros(3)
	conferir(Ocorrencias.ativa.is_empty(), quem + ": encerrada")
	igual(_ultimo.get("r", {}).get("bo", ""), "ok", quem + ": BO aceito")
	igual(int(_ultimo.get("r", {}).get("detidos", 0)), 1, quem + ": um detido")
	Mundo.sair_interior()
	await quadros(5)


func _sem_sobra(quem: String) -> void:
	await ate(func(): return Jogo.controle_livre(), 5.0) # quem perde a briga fica 3 s no chão
	igual(_da_ocorrencia(), 0, quem + ": ninguém da cena sobrou")
	conferir(Jogo.controle_livre(), quem + ": controle livre, travas %s" % [Jogo._travas.keys()])
	conferir(not _vtr.sirene, quem + ": sem sirene")
	igual(Ocorrencias.rua.atual(), {}, quem + ": nada em curso")


## Para a mensagem de falha: tudo o que o colega confere antes de sair.
func _por_que_nao_sai() -> String:
	var p: Node = Quartel.patrulha
	var o: Dictionary = _vtr.ia._obstaculo(_vtr.ia._lateral, 25.0) if _vtr.ia and _vtr.ia.modo != "" else {}
	return " (viatura %s a %.0f km/h, dano %.0f, na frente %s, rumo %s, fase %s, detidos %s, volante %s, embarcando %s, ia '%s', operação '%s', equipe %s)" % [_vtr.global_position.round(), _vtr.velocidade_kmh(), _vtr.dano,
		"nada" if o.is_empty() else "%s em %s a %.1f m" % [o.no.name, o.no.global_position.round(), o.folga], p.rumo, p._fase(),
		Ocorrencias.ativa.get("dados", {}).get("detidos", []).map(func(d: Dictionary) -> String: return "%s %s" % [d.id, d.estado]),
		_vtr.motorista.ficha.get("nome", "?") if _vtr.motorista else "vazio", p._embarcando, _vtr.ia.modo if _vtr.ia else "", Operacoes.atual,
		Quartel.equipe.map(func(m: Dictionary) -> String:
			var n: Variant = p.corpos.get(m.id)
			return "%s:%s%s" % [m.funcao, n.estado if is_instance_valid(n) else "sem corpo", " dentro" if is_instance_valid(n) and n.veiculo == _vtr else ""])]
