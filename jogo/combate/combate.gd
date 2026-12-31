extends Node
## CONTRATO do agente `combate`: armas, tiro, luta, ferimento, refém, avaliação do uso da força.
##
## Para os outros sistemas:
##   sacar/guardar/receber_arma/devolver_armas ; await lutar(npc) ; ferir_jogador ; avaliar_forca(npc)
##   verbalizou(alvo)                 jogador mandou parar ou largar a arma (vale 30 s)
##   assumir_npc(npc, alvo)           NPC armado passa a ser conduzido aqui até largar, fugir ou cair
##   contexto_dano(npc, tipo, autor)  contexto que o NPC põe em npc_ferido/npc_morto (tem "legitimo" e "classe")
##   await cena_refem(...) ; await negociar() ; em_cena_refem(npc)
##   disparos_da_ocorrencia()         registros para o BO ; ultima_luta
##   tem_inicio_do_dia() ; await voltar_ao_inicio_do_dia()

const Armas := preload("res://combate/armas.gd")
const Forca := preload("res://combate/forca.gd")
const Efeitos := preload("res://combate/efeitos.gd")
const Atirador := preload("res://combate/atirador.gd")
const Luta := preload("res://combate/luta.gd")
const Refem := preload("res://combate/refem.gd")
const Retorno := preload("res://combate/retorno.gd")
const Hud := preload("res://combate/hud.gd")
const Interativo := preload("res://comum/componentes/interativo.gd")

const ALCANCE := 120.0
const MASCARA_TIRO := 0b1101 ## mundo, npc, veículo
const MASCARA_VISAO := 0b1001 ## mundo, veículo
const FORA_DE_ACAO := ["caido", "morto"]
const CARENCIA_SAQUE := 5.0 ## segundos de arma na mão na rua até virar problema
const CONTA_FARMACIA := 80.0

var arma_atual := "" ## "", "pistola", "fuzil"
var municao := {"pistola": [0, 0], "fuzil": [0, 0]} ## [no carregador, reserva]
var armas_cauteladas := [] ## armas retiradas na armaria do batalhão
## {"resultado","excesso","golpes","apoio","trocas"} da última luta.
var ultima_luta := {}
## Testes: 0..1 = o jogador luta sozinho com essa taxa de acerto; -1 = teclas.
var luta_automatica := -1.0

var retorno: Retorno
var _tempo := 0.0
var _partida := 0
var _efeitos: Efeitos
var _modelo: Node3D
var _pose := ""
var _gatilho_solto := false
var _t_cadencia := 0.0
var _t_ocupado := 0.0
var _t_pronto := 0.0 ## tempo em posição de tiro depois de atirar sem mirar
var _recarregando := -1.0
var _abertura := 0.0
var _recuo_v := 0.0
var _recuo_l := 0.0
var _tranco := 0.0
var _ameacas := {} ## id do npc -> {"t","contra","arma","alvo"}
var _ordens := {} ## id do npc -> tempo da ordem
var _atiradores := {} ## id do npc -> Atirador
var _registros: Array[Dictionary] = []
var _julgados := {} ## id do npc -> gravidade já cobrada
var _ctx_tiro := {}
var _luta: Luta
var _cena: Refem
var _caindo := false
var _fim_pendente := false
var _t_saque := 0.0
var _saque_ate := 0
var _saques := 0
var _ultimo_disparo := -1000.0
var _perigo := false
var _t_varredura := 0.0
var _t_colegas := 0.0
var _atropelados := 0
var _afastamento := {}
var _armas_no_chao: Array[Node3D] = []
var _hud_municao: Hud.Municao
var _hud_mira: Hud.Mira
var _hud_luta: Hud.Luta
var _dor: Hud.Dor


func _ready() -> void:
	retorno = Retorno.new()
	add_child(retorno)
	_hud_municao = Hud.Municao.new()
	_hud_mira = Hud.Mira.new()
	_hud_luta = Hud.Luta.new()
	_dor = Hud.Dor.new()
	var camada := CanvasLayer.new()
	camada.layer = 4
	add_child(camada)
	camada.add_child(_dor)
	# A luta fica numa faixa inferior própria: a zona "centro" do HUD é da mira.
	camada.add_child(_hud_luta)
	_hud_luta.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, int(Hud.Luta.BASE)) # acima das falas; sobe sozinha quando elas crescem
	Interface.registrar_hud("municao", _hud_municao, "inf_dir")
	Interface.registrar_hud("mira", _hud_mira, "centro")
	Eventos.jogador_pronto.connect(_ao_montar)
	Eventos.interior_entrou.connect(_ao_entrar)
	Eventos.interior_saiu.connect(func(_id): _limpar_marcas())
	Eventos.npc_ferido.connect(_ao_ferir_npc)
	Eventos.npc_morto.connect(_ao_matar_npc)
	Eventos.ocorrencia_aceita.connect(func(_oc): _registros.clear())
	Eventos.servico_encerrado.connect(func(_r): _cumprir_afastamento())
	Eventos.fim_de_jogo.connect(func(_m): _mirar(false))


func _exit_tree() -> void:
	for c: Control in [_hud_municao, _hud_mira]:
		if is_instance_valid(c) and not c.is_inside_tree():
			c.free()


func novo_jogo() -> void:
	importar({})
	ultima_luta = {}


## Partida montada (nova, carregada ou voltando no tempo): nada de antes continua valendo.
func _ao_montar(_j: Node3D) -> void:
	_partida += 1
	arma_atual = ""
	_modelo = null
	_efeitos = null
	_luta = null
	_cena = null
	_pose = ""
	_recarregando = -1.0
	_recuo_v = 0.0
	_recuo_l = 0.0
	_tranco = 0.0
	_abertura = 0.0
	_t_ocupado = 0.0
	_t_saque = 0.0
	_ultimo_disparo = -1000.0
	_ameacas.clear()
	_ordens.clear()
	_atiradores.clear()
	_armas_no_chao.clear()
	_ctx_tiro = {}
	_caindo = false
	_fim_pendente = false
	_hud_luta.hide()


# --- Arma do jogador ------------------------------------------------------

func sacar(arma: String) -> void:
	if arma == arma_atual:
		return
	if arma != "" and not armas_cauteladas.has(arma):
		Interface.notificar("Você não está com essa arma.")
		return
	arma_atual = arma
	_recarregando = -1.0
	_t_saque = 0.0
	if is_instance_valid(_modelo):
		_modelo.queue_free()
	_modelo = null
	var j := Jogo.jogador
	if j:
		if arma != "":
			_modelo = Armas.modelo(arma)
			(j.ponto_mao() as Node3D).add_child(_modelo)
			_t_ocupado = 0.45
			_posar("sacar", _t_ocupado)
			Audio.tocar("arma_sacar", j.global_position)
		else:
			_mirar(false)
			_posar("parado")
			Audio.tocar("arma_guardar", j.global_position, -4.0)
	Eventos.arma_sacada.emit(arma)


func guardar() -> void:
	sacar("")


## Armaria chama ao cautelar/devolver.
func receber_arma(arma: String, carregador: int, reserva: int) -> void:
	municao[arma] = [carregador, reserva]
	if not armas_cauteladas.has(arma):
		armas_cauteladas.append(arma)


func devolver_armas() -> void:
	armas_cauteladas.clear()
	guardar()


func recarregar() -> bool:
	if arma_atual == "" or _recarregando >= 0.0:
		return false
	var m: Array = municao[arma_atual]
	if int(m[1]) <= 0 or int(m[0]) >= Armas.DADOS[arma_atual].capacidade:
		return false
	_recarregando = 0.0
	_mirar(false)
	_posar("recarregar", Armas.DADOS[arma_atual].recarga)
	Audio.tocar(Armas.DADOS[arma_atual].som_recarga, Jogo.jogador.global_position)
	return true


## A arma só responde com o controle na mão do jogador: a pé, sem menu, sem luta.
func pode_usar_arma() -> bool:
	var j := Jogo.jogador
	return j != null and Jogo.controle_livre() and not Interface.painel_aberto() and j.veiculo == null \
		and _luta == null and not _caindo and not _fim_pendente


func ocupado() -> bool:
	return _luta != null or _caindo or _fim_pendente


func em_luta() -> bool:
	return _luta != null


func jogador_caido() -> bool:
	return _caindo


func _physics_process(delta: float) -> void:
	var j := Jogo.jogador
	if j == null or Jogo.estado != Jogo.Estado.JOGANDO:
		_hud_municao.hide()
		_hud_mira.hide()
		return
	_tempo += delta
	_t_cadencia -= delta
	_t_ocupado -= delta
	_t_pronto -= delta
	_abertura = move_toward(_abertura, 0.0, delta * 0.09)
	_voltar_recuo(j, delta)
	_animar_ferrolho(delta)
	_apoio_dos_colegas(delta)
	if arma_atual != "" and j.veiculo != null:
		guardar()
	var livre := pode_usar_arma()
	if livre:
		_ler_teclas()
	else:
		_gatilho_solto = false
		if arma_atual != "":
			_mirar(false)
	if arma_atual == "":
		_hud_municao.hide()
		_hud_mira.hide()
		return
	if _recarregando >= 0.0:
		_andar_recarga(delta)
	_atualizar_pose()
	_atualizar_hud(j, livre, delta)
	_vigiar_saque(j, delta)


func _ler_teclas() -> void:
	# Botão que fechou um menu não pode virar tiro: exige soltar o gatilho antes.
	if not Input.is_action_pressed("atirar"):
		_gatilho_solto = true
	if not _teclas_emprestadas():
		if Input.is_action_just_pressed("arma_1") and armas_cauteladas.has("pistola"):
			sacar("" if arma_atual == "pistola" else "pistola")
		elif Input.is_action_just_pressed("arma_2") and armas_cauteladas.has("fuzil"):
			sacar("" if arma_atual == "fuzil" else "fuzil")
		elif Input.is_action_just_pressed("guardar_arma") and arma_atual != "":
			guardar()
	if arma_atual == "":
		return
	if Input.is_action_just_pressed("recarregar"):
		recarregar()
	_mirar(Input.is_action_pressed("mirar") and _recarregando < 0.0 and _t_ocupado <= 0.0)
	if _gatilho_solto and Input.is_action_just_pressed("atirar"):
		atirar()


## Rádio e perseguição usam 1, 2 e 3 para outra coisa enquanto estão na tela.
func _teclas_emprestadas() -> bool:
	return (Copom.has_method("radio_aberto") and Copom.call("radio_aberto")) \
		or (Operacoes.has_method("em_perseguicao") and Operacoes.call("em_perseguicao"))


func _mirar(sim: bool) -> void:
	var j := Jogo.jogador
	if j and "mirando" in j and j.mirando != sim:
		j.mirando = sim


func mirando() -> bool:
	var j := Jogo.jogador
	return j != null and arma_atual != "" and "mirando" in j and j.mirando


func _posar(nome: String, duracao := 0.0) -> void:
	if _pose != nome and Jogo.jogador:
		_pose = nome
		Jogo.jogador.animar(nome, duracao)


func _atualizar_pose() -> void:
	if _recarregando >= 0.0 or _t_ocupado > 0.0 or _caindo or _luta:
		return
	var d: Dictionary = Armas.DADOS[arma_atual]
	_posar(d.pose if mirando() or _t_pronto > 0.0 else d.pose_baixa)


func _andar_recarga(delta: float) -> void:
	var d: Dictionary = Armas.DADOS[arma_atual]
	_recarregando += delta
	var pente: Node3D = _modelo.get_node_or_null("Carregador") if is_instance_valid(_modelo) else null
	if pente:
		var f: float = _recarregando / d.recarga
		pente.visible = f < 0.25 or f > 0.6
	if _recarregando < d.recarga:
		return
	_recarregando = -1.0
	var m: Array = municao[arma_atual]
	var poe := mini(int(d.capacidade) - int(m[0]), int(m[1]))
	municao[arma_atual] = [int(m[0]) + poe, int(m[1]) - poe]


## Dispersão do próximo tiro, em radianos: postura, passo, cansaço, estresse, percepção e o tranco do tiro anterior.
func dispersao() -> float:
	if arma_atual == "":
		return 0.0
	var j := Jogo.jogador
	var d: Dictionary = Armas.DADOS[arma_atual]
	var r: float = d.disp_mira if mirando() else d.disp_solta
	r += Vector2(j.velocity.x, j.velocity.z).length() * (0.006 if mirando() else 0.011)
	if j.get("agachado"):
		r *= 0.75
	var firmeza := 1.0
	if Vida.has_method("fator_mira"):
		firmeza = Vida.call("fator_mira")
	else:
		firmeza = clampf(0.6 + Vida.energia * 0.003 + Vida.atributo("percepcao") * 0.002 - Vida.estresse * 0.003, 0.55, 1.1)
	return r / maxf(firmeza, 0.3) + _abertura


## Um disparo do jogador. Devolve o registro ({} se não saiu tiro).
func atirar() -> Dictionary:
	if not pode_usar_arma() or arma_atual == "" or _t_cadencia > 0.0 or _t_ocupado > 0.0 or _recarregando >= 0.0:
		return {}
	var j := Jogo.jogador
	var d: Dictionary = Armas.DADOS[arma_atual]
	_t_cadencia = d.cadencia
	var m: Array = municao[arma_atual]
	if int(m[0]) <= 0:
		Audio.tocar("arma_vazia", j.global_position)
		if int(m[1]) <= 0:
			Interface.notificar("Acabou a munição.", "ruim")
		return {}
	municao[arma_atual] = [int(m[0]) - 1, int(m[1])]
	_t_pronto = 1.2
	_posar(d.pose)
	var olho := olho_do_jogador()
	var alvo := ponto_mirado()
	var reta: Vector3 = (alvo.ponto - olho).normalized()
	var visado := _visado(olho, reta, alvo.npc)
	var reg := _registrar(visado, olho, reta)
	var disp := dispersao()
	_sofrer_recuo(j, d)
	_clarao_do_jogador(j, d, olho)
	Eventos.tiro_disparado.emit(j, olho)
	Vida.mudar_estresse(10.0 if _tempo - _ultimo_disparo > 30.0 else 1.0)
	_ultimo_disparo = _tempo
	_resolver(reg, visado, _raio(olho, _desviar(reta, disp), [j]), d.dano, j)
	return reg


func olho_do_jogador() -> Vector3:
	var j := Jogo.jogador
	return j.global_position + Vector3.UP * (1.05 if j.get("agachado") else 1.5)


## Onde a mira da câmera cai: {"ponto": Vector3, "npc": Node3D|null}. Ignora o que está entre a câmera e o policial.
func ponto_mirado() -> Dictionary:
	var j := Jogo.jogador
	var m: Dictionary = j.mira()
	var de: Vector3 = m.origem + m.direcao * maxf(0.0, (olho_do_jogador() - m.origem).dot(m.direcao))
	var r := _raio(de, m.direcao, [j])
	return {"ponto": r.get("position", de + m.direcao * ALCANCE), "npc": _npc_de(r)}


func mirando_em(npc: Node3D) -> bool:
	return mirando() and ponto_mirado().npc == npc


func _raio(de: Vector3, dir: Vector3, fora: Array, mascara := MASCARA_TIRO) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(de, de + dir * ALCANCE, mascara)
	var ids: Array[RID] = []
	for n in fora:
		if n is CollisionObject3D:
			ids.append(n.get_rid())
	q.exclude = ids
	return Jogo.jogador.get_world_3d().direct_space_state.intersect_ray(q)


func _npc_de(r: Dictionary) -> Node3D:
	var c: Object = r.get("collider")
	return c if c is Node3D and c.is_in_group("npc") else null


func _desviar(dir: Vector3, disp: float) -> Vector3:
	var lado := dir.cross(Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT).normalized()
	var a := randf() * TAU
	return (dir + (lado * cos(a) + lado.cross(dir) * sin(a)) * tan(disp * sqrt(randf()))).normalized()


func _sofrer_recuo(j: Node3D, d: Dictionary) -> void:
	_abertura = minf(_abertura + d.recuo * 0.7, 0.06)
	_tranco = 1.0
	var v: float = d.recuo * randf_range(0.85, 1.15)
	if Vida.has_method("fator_forca"):
		v *= clampf(1.25 - 0.25 * float(Vida.call("fator_forca")), 0.85, 1.15)
	var l: float = d.recuo * randf_range(-0.35, 0.35)
	_recuo_v += v
	_recuo_l += l
	if j.has_method("recuo"):
		j.recuo(v, l)


## Devolve a câmera devagar; sobra um pouco para o jogador corrigir.
func _voltar_recuo(j: Node3D, delta: float) -> void:
	if absf(_recuo_v) < 0.0002 and absf(_recuo_l) < 0.0002:
		return
	var f := minf(1.0, delta * 7.0)
	if j.has_method("recuo"):
		j.recuo(-_recuo_v * f * 0.8, -_recuo_l * f * 0.8)
	_recuo_v *= 1.0 - f
	_recuo_l *= 1.0 - f


func _animar_ferrolho(delta: float) -> void:
	if not is_instance_valid(_modelo) or arma_atual == "":
		return
	_tranco = maxf(0.0, _tranco - delta * 11.0)
	_modelo.position.z = 0.012 * _tranco
	var ferrolho: Node3D = _modelo.get_node_or_null("Ferrolho")
	if ferrolho:
		var aberto := int(municao[arma_atual][0]) == 0 and _recarregando < 0.0
		ferrolho.position.z = 0.032 * (1.0 if aberto else sin(_tranco * PI))


func efeitos() -> Efeitos:
	if not is_instance_valid(_efeitos) and Jogo.principal:
		_efeitos = Efeitos.new()
		Jogo.principal.add_child(_efeitos)
	return _efeitos


func _clarao_do_jogador(j: Node3D, d: Dictionary, olho: Vector3) -> void:
	if is_instance_valid(_modelo):
		efeitos().clarao(_modelo)
		efeitos().capsula(_modelo.get_node("Ejecao"), j.velocity)
	Audio.tocar(d.som, olho)


func _limpar_marcas() -> void:
	if is_instance_valid(_efeitos):
		_efeitos.limpar()


func _atualizar_hud(j: Node3D, livre: bool, delta: float) -> void:
	var d: Dictionary = Armas.DADOS[arma_atual]
	var m: Array = municao[arma_atual]
	_hud_municao.mostrar(d.nome, int(m[0]), int(m[1]), _recarregando / d.recarga if _recarregando >= 0.0 else -1.0)
	if not livre or _recarregando >= 0.0:
		_hud_mira.hide()
		return
	_t_varredura -= delta
	if _t_varredura <= 0.0:
		_t_varredura = 0.12
		var a := ponto_mirado()
		var olho := olho_do_jogador()
		_perigo = mirando() and a.npc != null and (eh_refem(a.npc)
			or (_contexto(a.npc).arma != "" and not _gente_na_linha(olho, (a.ponto - olho).normalized(), a.npc).is_empty()))
	var cam := j.get_viewport().get_camera_3d()
	var meia := j.get_viewport().get_visible_rect().size.y / 2.0
	_hud_mira.mostrar(tan(dispersao()) / tan(deg_to_rad(cam.fov) / 2.0) * meia if cam else 20.0, _perigo)


# --- Resultado e avaliação do disparo ---------------------------------------

## Quem o policial quis acertar: o NPC sob a mira ou o mais perto da linha (até 3,5 graus) à vista.
func _visado(olho: Vector3, reta: Vector3, na_mira: Node3D) -> Node3D:
	if na_mira:
		return na_mira
	var melhor: Node3D = null
	var menor := deg_to_rad(3.5)
	for n: Node3D in get_tree().get_nodes_in_group("npc"):
		var peito := n.global_position + Vector3.UP * 1.1
		if olho.distance_to(peito) > 60.0 or not n.is_visible_in_tree():
			continue
		var a := reta.angle_to(peito - olho)
		if a < menor and not tapado(olho, peito):
			menor = a
			melhor = n
	return melhor


## Pessoas a menos de meio metro da linha de tiro, na frente ou atrás do alvo.
func _gente_na_linha(olho: Vector3, reta: Vector3, alvo: Node3D) -> Array:
	return get_tree().get_nodes_in_group("npc").filter(func(n: Node3D) -> bool:
		if n == alvo or n.estado in FORA_DE_ACAO or not n.is_visible_in_tree():
			return false
		var d := n.global_position + Vector3.UP - olho
		var ao_longo := d.dot(reta)
		if ao_longo < 0.6 or ao_longo > 40.0:
			return false
		var fora := d - reta * ao_longo
		return Vector2(fora.x, fora.z).length() < 0.5 and absf(fora.y) < 1.0 and not tapado(olho, n.global_position + Vector3.UP))


func arma_na_mao(npc: Node3D) -> String:
	return npc.ficha.get("armado", "") if npc.ficha.get("arma_na_mao", false) or npc_controlado(npc) else ""


func _papel_de(quem: Node) -> String:
	if quem == null:
		return ""
	if quem == Jogo.jogador:
		return "jogador"
	if eh_refem(quem):
		return "refem"
	return "policial" if "ficha" in quem and quem.ficha.papel == "policial" else "terceiro"


## Situação de um NPC neste instante, no formato que forca.gd julga.
func _contexto(npc: Node3D) -> Dictionary:
	var id := npc.get_instance_id()
	var ultima: Dictionary = _ameacas.get(id, {})
	var c := {"arma": arma_na_mao(npc), "genero": npc.ficha.get("genero", "m"), "ameaca": "", "ameaca_ha": INF, "dist": 5.0,
		"rendido": npc.estado == "rendido" or npc.estado == "abordado", "algemado": npc.algemado,
		"caido": npc.estado in FORA_DE_ACAO, "fugindo": npc.estado == "fugindo",
		"verbalizou": _tempo - float(_ordens.get(id, -1000.0)) < 30.0, "ferido": Vida.saude <= 30.0, "terceiro_atras": false}
	var contra: Node3D = null
	if npc.estado == "agredindo" and is_instance_valid(npc.alvo):
		contra = npc.alvo
		c.ameaca = _papel_de(contra)
		c.ameaca_ha = 0.0
	elif not ultima.is_empty():
		c.ameaca = ultima.contra
		c.ameaca_ha = _tempo - ultima.t
		contra = ultima.alvo.get_ref()
		if c.ameaca_ha <= Forca.REACAO and c.arma == "":
			c.arma = ultima.arma
	if is_instance_valid(contra):
		c.dist = npc.global_position.distance_to(contra.global_position)
	elif Jogo.jogador:
		c.dist = npc.global_position.distance_to(Jogo.jogador.global_position)
	return c


## O uso de força letal contra este alvo é legítimo agora? {"legitimo": bool, "motivo": String, "classe", "risco"}
func avaliar_forca(npc: Node3D) -> Dictionary:
	if not is_instance_valid(npc):
		return {"legitimo": false, "motivo": "", "classe": Forca.INDEVIDO, "risco": false}
	var c := _contexto(npc)
	if Jogo.jogador:
		var olho := olho_do_jogador()
		c.terceiro_atras = not _gente_na_linha(olho, olho.direction_to(npc.global_position + Vector3.UP * 1.1), npc).is_empty()
	return Forca.avaliar(c)


## Alguém apontou arma ou partiu para cima de outra pessoa agora.
func ameacou(npc: Node3D, contra: Node3D) -> void:
	_ameacas[npc.get_instance_id()] = {"t": _tempo, "contra": _papel_de(contra), "arma": npc.ficha.armado, "alvo": weakref(contra)}


func verbalizou(alvo: Node3D = null) -> void:
	var j := Jogo.jogador
	if j == null:
		return
	for n: Node3D in [alvo] if is_instance_valid(alvo) else Populacao.perto(j.global_position, 25.0):
		_ordens[n.get_instance_id()] = _tempo
		var a: Variant = _atiradores.get(n.get_instance_id())
		if is_instance_valid(a):
			a.ouvir_ordem()


func disparos_da_ocorrencia() -> Array:
	return _registros.duplicate(true)


func _registrar(visado: Node3D, olho: Vector3, reta: Vector3) -> Dictionary:
	var c := {}
	var j := {"classe": Forca.INDEVIDO, "legitimo": false, "risco": false, "motivo": "O tiro não tinha alvo."}
	if visado:
		c = _contexto(visado)
		c.terceiro_atras = not _gente_na_linha(olho, reta, visado).is_empty()
		j = Forca.avaliar(c)
	var reg := {"minuto": Relogio.minutos, "hora": Relogio.texto_hora(), "arma": arma_atual, "autor": "jogador",
		"alvo": visado.ficha.nome if visado else "", "alvo_armado": c.get("arma", ""), "apontava_para": c.get("ameaca", ""),
		"agressao_atual": c.get("ameaca_ha", INF) <= Forca.REACAO, "verbalizou": c.get("verbalizou", false),
		"refem": _cena != null, "terceiro_atras": c.get("terceiro_atras", false), "fardado": Jogo.jogador.fardado,
		"em_servico": Quartel.em_servico, "ocorrencia": Ocorrencias.ativa.get("id", -1), "acertou": "", "parte": ""}
	reg.merge(j, true)
	_registros.append(reg)
	if _registros.size() > 60:
		_registros.pop_front()
	return reg


func _resolver(reg: Dictionary, visado: Node3D, r: Dictionary, dano: float, autor: Node3D) -> void:
	var npc := _npc_de(r)
	if npc == null or npc.estado == "morto":
		reg.acertou = "nada"
		if not r.is_empty():
			efeitos().impacto(r.position, r.normal, r.collider is StaticBody3D)
			Audio.tocar("impacto_bala", r.position, -6.0)
		if is_instance_valid(_cena):
			_cena.assustar(35.0)
		_cobrar_disparo(reg, visado)
		return
	reg.parte = Armas.parte_do_corpo(npc, r.position)
	if eh_refem(npc):
		reg.acertou = "refem"
		_refem_atingido()
		return
	reg.acertou = "alvo" if npc == visado else "terceiro"
	if npc != visado:
		var proprio := Forca.avaliar(_contexto(npc))
		var do_alvo: Dictionary = {"classe": reg.classe} if visado else {}
		reg.merge(proprio if proprio.legitimo else Forca.avaliar_desvio(do_alvo), true)
	efeitos().impacto(r.position, r.normal, false)
	_ctx_tiro = reg
	npc.levar_dano(dano * Armas.PARTES[reg.parte], "tiro", autor, reg.parte)
	_ctx_tiro = {}


## O NPC chama antes de mudar de estado; vai junto em npc_ferido/npc_morto.
func contexto_dano(npc: Node3D, tipo: String, autor: Node) -> Dictionary:
	if tipo == "tiro" and autor == Jogo.jogador and not _ctx_tiro.is_empty():
		return _ctx_tiro.duplicate()
	if tipo == "atropelamento":
		return {"classe": Forca.DUBIO, "legitimo": false, "motivo": "Você atropelou uma pessoa.", "risco": true}
	var de_policia: bool = autor != null and (autor == Jogo.jogador or ("ficha" in autor and autor.ficha.get("papel", "") == "policial"))
	if not de_policia:
		return {"classe": "", "legitimo": false, "motivo": "", "risco": false}
	var c := _contexto(npc)
	if tipo == "soco":
		var excesso: bool = c.rendido or c.algemado or c.caido
		return {"classe": Forca.INDEVIDO if excesso else Forca.LEGITIMO, "legitimo": not excesso,
			"motivo": "A pessoa já não resistia." if excesso else "Força física para conter resistência.", "risco": false}
	return Forca.avaliar(c)


# --- Consequências ----------------------------------------------------------

func _foi_o_jogador(autor: Node) -> bool:
	var j := Jogo.jogador
	return j != null and autor != null and (autor == j or (autor == j.veiculo and j.assento == "motorista"))


func _ao_ferir_npc(npc: Node3D, autor: Node, ctx: Dictionary) -> void:
	if _foi_o_jogador(autor) and npc.saude > 0.0 and ctx.get("tipo", "tiro") in ["tiro", "atropelamento"]:
		_cobrar(npc, ctx, false)


func _ao_matar_npc(npc: Node3D, autor: Node, ctx: Dictionary) -> void:
	largar_arma(npc)
	if _foi_o_jogador(autor):
		_cobrar(npc, ctx, true)
	elif Jogo.jogador and npc.global_position.distance_to(Jogo.jogador.global_position) < 40.0:
		Vida.mudar_estresse(12.0)


func _em_ocorrencia() -> bool:
	return not Ocorrencias.ativa.is_empty()


## Uma cobrança por pessoa, que só sobe se o fato piorar.
func _cobrar(npc: Node3D, ctx: Dictionary, morreu: bool) -> void:
	var classe: String = ctx.get("classe", Forca.INDEVIDO)
	var id := npc.get_instance_id()
	var antes := int(_julgados.get(id, -1))
	var peso: int = {Forca.LEGITIMO: 0, Forca.DUBIO: 2, Forca.INDEVIDO: 4}.get(classe, 4) + int(morreu)
	if peso <= antes:
		return
	_julgados[id] = peso
	Vida.mudar_estresse(40.0 if morreu else 10.0)
	var bairro: String = Mundo.bairro_em(npc.global_position)
	var motivo: String = ctx.get("motivo", "")
	if ctx.get("tipo", "tiro") == "atropelamento":
		_cobrar_atropelamento(morreu, bairro, antes < 0)
		return
	match classe:
		Forca.LEGITIMO:
			Interface.notificar("Tiro legítimo. " + motivo, "info")
			if morreu:
				Interface.notificar("Toda morte é apurada. Você fica 2 dias afastado depois do turno.", "info")
				_afastar(2, "Apuração de morte em ocorrência")
		Forca.DUBIO:
			Interface.notificar("Disparo em apuração. " + motivo, "ruim")
			if bairro != "":
				Carreira.mudar_reputacao(bairro, -6.0)
			if morreu:
				Carreira.punir("grave", "Disparo em apuração: " + motivo)
				_afastar(3, "Apuração de morte por disparo")
			elif ctx.get("acertou", "alvo") == "terceiro":
				Carreira.punir("media", "Disparo em apuração: " + motivo)
			else:
				Carreira.pontuar(-20, "Disparo dúbio")
		_:
			if bairro != "":
				Carreira.mudar_reputacao(bairro, -25.0 if morreu else -15.0)
			var envolvido: bool = _em_ocorrencia() and npc.ficha.papel == "suspeito"
			var indefeso: bool = ctx.get("indefeso", false)
			if morreu and (not envolvido or indefeso):
				_encerrar_por_morte(motivo)
				return
			Interface.notificar("Disparo indevido. " + motivo, "ruim")
			Carreira.punir("gravissima", "Disparo indevido: " + motivo)


## Aqui se diz o que aconteceu; o que vem depois (comunicação, quem ouve e onde) é o aviso de Carreira.punir.
func _cobrar_atropelamento(morreu: bool, bairro: String, outra_pessoa: bool) -> void:
	if outra_pessoa: # quem foi ferido e depois morreu conta uma vez só
		_atropelados += 1
	if bairro != "":
		Carreira.mudar_reputacao(bairro, -15.0 if morreu else -6.0)
	if morreu and _atropelados > 2:
		_encerrar_por_morte("Você já tinha atropelado outras pessoas e continuou.")
		return
	Interface.notificar("Você atropelou uma pessoa. %s" % ("Ela morreu." if morreu else "Ela está ferida."), "ruim")
	Carreira.punir("gravissima" if morreu else "media", "Atropelou uma pessoa, que %s" % ("morreu" if morreu else "ficou ferida"))


## Tiro que não acertou ninguém.
func _cobrar_disparo(reg: Dictionary, visado: Node3D) -> void:
	if reg.classe == Forca.LEGITIMO or Relogio.minutos < _saque_ate:
		return
	_saque_ate = Relogio.minutos + 10
	if reg.classe == Forca.DUBIO:
		Interface.notificar("Disparo em apuração. " + reg.motivo, "ruim")
		Carreira.pontuar(-10, "Disparo dúbio")
	else:
		Interface.notificar("Disparo sem motivo. " + reg.motivo, "ruim")
		Carreira.punir("grave" if visado else "media", "Disparo sem motivo: " + reg.motivo)


func _encerrar_por_morte(motivo: String) -> void:
	if _fim_pendente:
		return
	_fim_pendente = true
	var partida := _partida
	Jogo.travar("combate_fim")
	guardar()
	await get_tree().create_timer(1.8, false).timeout
	if partida == _partida and Jogo.estado == Jogo.Estado.JOGANDO:
		Jogo.terminar(motivo + " Uma pessoa morreu sem que nada justificasse. Você foi preso em flagrante e a carreira acabou aqui.")


func _refem_atingido() -> void:
	if _fim_pendente:
		return
	_fim_pendente = true
	var partida := _partida
	Jogo.travar("combate_fim")
	_cena.cancelar()
	guardar()
	await get_tree().create_timer(0.7, false).timeout
	if partida != _partida or Jogo.estado != Jogo.Estado.JOGANDO:
		return
	await Interface.escolher("Não atire no refém",
		"O tiro acertou quem você devia proteger. Com refém, tempo e conversa resolvem quase sempre. Só atire com a linha limpa.",
		[{"texto": "Voltar 10 minutos"}])
	if partida != _partida or Jogo.estado == Jogo.Estado.MENU:
		return
	var foto := retorno.escolher_recente()
	if foto.is_empty():
		Jogo.terminar("Você atingiu o refém.")
		return
	await Interface.transicao(func(): await retorno.voltar(foto), "10 minutos antes")


func tem_inicio_do_dia() -> bool:
	return not retorno.dia.is_empty()


## Tela de fim de jogo chama. Devolve false se não há fotografia do dia.
func voltar_ao_inicio_do_dia() -> bool:
	return await retorno.voltar(retorno.dia)


## Afastamento só começa quando o serviço acaba, para não cortar a ocorrência no meio.
func _afastar(dias: int, motivo: String) -> void:
	if int(_afastamento.get("dias", 0)) < dias:
		_afastamento = {"dias": dias, "motivo": motivo}
	if not Quartel.em_servico:
		_cumprir_afastamento()


func _cumprir_afastamento() -> void:
	if _afastamento.is_empty():
		return
	var a := _afastamento
	_afastamento = {}
	if Quartel.has_method("afastar"):
		Quartel.call("afastar", int(a.dias), String(a.motivo))


# --- Arma na mão em público -------------------------------------------------

func _ha_motivo_para_arma(j: Node3D) -> bool:
	if not _atiradores.is_empty() or _cena or Abordagem.em_andamento or _tempo - _ultimo_disparo < 20.0:
		return true
	if _em_ocorrencia() and Ocorrencias.ativa.get("estado", "") == "no_local":
		return true
	for id in _ameacas:
		if _tempo - _ameacas[id].t < 30.0:
			return true
	return Populacao.perto(j.global_position, 40.0).any(func(n): return n.estado in ["agredindo", "fugindo"] and n.ficha.papel == "suspeito")


func _vigiar_saque(j: Node3D, delta: float) -> void:
	if Mundo.interior_atual in ["casa", "batalhao", "delegacia"] or _ha_motivo_para_arma(j):
		_t_saque = 0.0
		return
	_t_saque += delta * (1.5 if mirando() else 1.0)
	if _t_saque < CARENCIA_SAQUE:
		return
	_t_saque = 0.0
	if Relogio.minutos < _saque_ate:
		return
	var gente := Populacao.perto(j.global_position, 20.0).filter(func(n): return n.ficha.papel != "policial" and n.estado not in FORA_DE_ACAO)
	if gente.is_empty():
		return
	_saque_ate = Relogio.minutos + 15
	_saques += 1
	var bairro: String = Mundo.bairro_em(j.global_position)
	if bairro != "":
		Carreira.mudar_reputacao(bairro, -2.0 if j.fardado else -4.0)
	Vida.mudar_estresse(2.0)
	if _saques >= 2:
		Carreira.punir("leve", "Arma na mão em público sem motivo")
	else:
		Carreira.pontuar(-5, "Arma na mão em público sem motivo")
	Interface.notificar("Arma na mão sem motivo assusta as pessoas. Guarde com 3." if j.fardado
		else "À paisana e armado, você assustou a rua. Guarde com 3.", "ruim")


# --- NPC armado ---------------------------------------------------------------

## O NPC armado entra em confronto: a partir daqui quem decide é atirador.gd.
func assumir_npc(npc: Node3D, alvo: Node3D) -> void:
	if not is_instance_valid(npc) or alvo == null or npc_controlado(npc) or not Armas.DADOS.has(npc.ficha.armado):
		return
	var a := Atirador.new()
	var id := npc.get_instance_id()
	_atiradores[id] = a
	a.tree_exited.connect(func():
		if _atiradores.get(id) == a:
			_atiradores.erase(id))
	npc.add_child(a)
	a.comecar(npc, alvo)


func npc_controlado(npc: Node3D) -> bool:
	return is_instance_valid(_atiradores.get(npc.get_instance_id()))


func pendurar_arma(npc: Node3D, tipo: String) -> void:
	var mao: Node3D = npc.ponto_mao() if npc.has_method("ponto_mao") else null
	if mao and not mao.has_node("Arma"):
		mao.add_child(Armas.modelo(tipo))


## Solta a arma no chão. A ficha guarda o que era em "arma_largada", para a busca e o BO.
func largar_arma(npc: Node3D) -> void:
	if not npc.ficha.get("arma_na_mao", false):
		return
	npc.ficha["arma_na_mao"] = false
	npc.ficha["arma_largada"] = npc.ficha.armado
	npc.ficha.armado = ""
	var mao: Node3D = npc.ponto_mao() if npc.has_method("ponto_mao") else null
	var m: Node3D = mao.get_node_or_null("Arma") if mao else null
	if m == null:
		return
	mao.remove_child(m)
	npc.get_parent().add_child(m)
	var frente := -npc.global_basis.z
	m.global_transform = Transform3D(Basis.looking_at(frente.rotated(Vector3.UP, 0.7)).rotated(frente.rotated(Vector3.UP, 0.7), PI / 2.0),
		npc.global_position + frente * 0.55 + Vector3.UP * 0.02)
	m.reset_physics_interpolation()
	_armas_no_chao = _armas_no_chao.filter(func(x): return is_instance_valid(x))
	_armas_no_chao.append(m)
	if _armas_no_chao.size() > 6:
		_armas_no_chao.pop_front().queue_free()


func _peito(quem: Node3D) -> Vector3:
	return quem.global_position + Vector3.UP * (0.75 if quem.get("agachado") else 1.15)


## Parede ou veículo entre os dois pontos.
func tapado(de: Vector3, ate: Vector3) -> bool:
	if Jogo.jogador == null:
		return true
	var q := PhysicsRayQueryParameters3D.create(de, ate, MASCARA_VISAO)
	return not Jogo.jogador.get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func linha_livre(de: Node3D, para: Node3D) -> bool:
	return not tapado(de.global_position + Vector3.UP * 1.4, _peito(para))


func policiais_perto(pos: Vector3, raio: float) -> int:
	return Populacao.perto(pos, raio, "policial").filter(func(n): return n.estado not in FORA_DE_ACAO).size()


func tiro_de_npc(npc: Node3D, alvo: Node3D, arma: String, disp: float) -> void:
	var j := Jogo.jogador
	if j == null:
		return
	var de := npc.global_position + Vector3.UP * 1.4
	var reta := _desviar(de.direction_to(_peito(alvo)), disp)
	var mao: Node3D = npc.ponto_mao() if npc.has_method("ponto_mao") else null
	if mao and mao.has_node("Arma"):
		efeitos().clarao(mao.get_node("Arma"))
	Audio.tocar(Armas.DADOS[arma].som, de)
	Eventos.tiro_disparado.emit(npc, de)
	var r := _raio(de, reta, [npc], MASCARA_TIRO | 0b10)
	if r.is_empty():
		return
	var dano: float = Armas.DADOS[arma].dano
	if r.collider == j:
		var s := randf()
		var parte := "tronco" if s < 0.6 else ("braco" if s < 0.8 else ("perna" if s < 0.97 else "cabeca"))
		var colete := 0.45 if parte == "tronco" and j.fardado else 1.0
		ferir_jogador(dano * Armas.PARTES[parte] * colete * 0.7, "tiro", npc)
	elif _npc_de(r):
		var p := Armas.parte_do_corpo(r.collider, r.position)
		r.collider.levar_dano(dano * Armas.PARTES[p], "tiro", npc, p)
	else:
		efeitos().impacto(r.position, r.normal, r.collider is StaticBody3D)
		Audio.tocar("impacto_bala", r.position, -4.0)


## Colega à vista de quem atira responde, com calma e só com a linha limpa.
func _apoio_dos_colegas(delta: float) -> void:
	_t_colegas -= delta
	if _t_colegas > 0.0 or _atiradores.is_empty():
		return
	_t_colegas = 1.6
	for a: Variant in _atiradores.values():
		if not is_instance_valid(a) or a.arma == "faca" or a.fase == Atirador.SACANDO:
			continue
		for c: Node3D in Populacao.perto(a.npc.global_position, 25.0, "policial"):
			if c == a.npc or c.estado in FORA_DE_ACAO or c.veiculo or randf() < 0.4 or not linha_livre(c, a.npc):
				continue
			c.olhar_para(a.npc.global_position)
			pendurar_arma(c, "pistola")
			c.animar("mirar")
			var de := c.global_position + Vector3.UP * 1.4
			if _gente_na_linha(de, de.direction_to(_peito(a.npc)), a.npc).all(func(n): return n == c):
				tiro_de_npc(c, a.npc, "pistola", 0.045)


# --- Luta -------------------------------------------------------------------

## Luta corpo a corpo com NPC. Devolve "venceu","perdeu","fugiu". Chamadas simultâneas pelo mesmo NPC recebem o mesmo resultado.
func lutar(npc: Node3D) -> String:
	if not is_instance_valid(npc) or Jogo.jogador == null or _caindo or _fim_pendente:
		return "perdeu"
	if _luta:
		var mesma := _luta.npc == npc
		var r: String = await _luta.terminou
		if mesma:
			return r
		if not is_instance_valid(npc) or npc.estado != "agredindo":
			return "fugiu"
		return await lutar(npc)
	var j := Jogo.jogador
	var colegas := Populacao.perto(j.global_position, 12.0, "policial").filter(func(n): return n.estado not in FORA_DE_ACAO and n.veiculo == null)
	var regras := Luta.Regras.new()
	regras.preparar_jogador(_fator("fator_forca", "forca"), _fator("fator_defesa", "defesa_pessoal"), _fator("fator_folego", "resistencia"),
		Vida.bonus_luta(), colegas.size(), Vida.saude)
	regras.preparar_adversario(npc.ficha)
	if "folego" in j: # chegou correndo atrás dele: já entra cansado
		regras.folego *= 0.7 + 0.3 * float(j.folego)
	var luta := Luta.new()
	_luta = luta
	luta.npc = npc
	luta.jogador = j
	luta.tela = _hud_luta
	luta.regras = regras
	var id := j.get_instance_id() # a partida pode recomeçar no meio da luta: a função não segura o nó
	luta.ao_acabar = func(r: String):
		if _luta == luta:
			_luta = null
		if Jogo.jogador and Jogo.jogador.get_instance_id() == id and Jogo.estado != Jogo.Estado.MENU and regras.trocas > 0:
			_depois_da_luta(regras, r, Jogo.jogador)
	add_child(luta)
	for c: Node3D in colegas.slice(0, 2):
		c.ir_para(npc.global_position + npc.global_position.direction_to(c.global_position) * 1.1, true)
	luta.conduzir.call_deferred()
	return await luta.terminou


func _fator(funcao: String, atributo: String) -> float:
	if Vida.has_method(funcao):
		return Vida.call(funcao)
	return clampf(0.5 + Vida.atributo(atributo) * 0.0085, 0.5, 1.35) * (0.7 + Vida.energia * 0.003)


func _depois_da_luta(r: Luta.Regras, resultado: String, j: Node3D) -> void:
	ultima_luta = {"resultado": resultado, "excesso": r.excesso, "golpes": r.golpes, "apoio": r.apoio, "trocas": r.trocas}
	Vida.mudar_energia(-1.1 * r.trocas)
	Vida.mudar_estresse(8.0)
	if Vida.has_method("praticar"):
		Vida.call("praticar", "defesa_pessoal", clampf(float(r.acertos) / maxf(1.0, r.trocas), 0.0, 1.0))
	if r.excesso > 0:
		Interface.notificar("Excesso: você bateu em quem já tinha desistido.", "ruim")
		Carreira.punir("grave", "Agressão a pessoa rendida")
	if _caindo:
		return
	if resultado == "perdeu":
		_atordoar(j)
	else:
		_pose = "parado"
		j.animar("parado")


## Perdeu a briga: fica no chão alguns segundos.
func _atordoar(j: Node3D) -> void:
	Jogo.travar("combate_chao")
	j.animar("caido")
	_pose = "caido"
	Audio.tocar("queda_corpo", j.global_position)
	Interface.notificar("Você perdeu a briga. Treino e fôlego fazem falta.", "ruim")
	await get_tree().create_timer(3.0, false).timeout
	if is_instance_valid(j) and j == Jogo.jogador and not _caindo:
		_posar("parado")
		Jogo.destravar("combate_chao")


# --- Ferimento e pronto-socorro ----------------------------------------------

## Dano no jogador: atualiza Vida.saude, emite jogador_ferido; em 0 → pronto-socorro.
func ferir_jogador(qtd: float, tipo: String, autor: Node) -> void:
	if qtd <= 0.0 or _caindo or _fim_pendente or Jogo.jogador == null or Jogo.estado != Jogo.Estado.JOGANDO:
		return
	Vida.mudar_saude(-qtd)
	Vida.mudar_estresse(minf(12.0, 2.0 + qtd * 0.4))
	_dor.bater(qtd)
	Eventos.jogador_ferido.emit(qtd, autor)
	if Vida.saude <= 0.0:
		_apagar(tipo)


func _apagar(tipo: String) -> void:
	_caindo = true
	var partida := _partida
	var j := Jogo.jogador
	var motivo: String = {"tiro": "Você foi baleado", "faca": "Você levou uma facada", "atropelamento": "Você foi atropelado",
		"batida": "Você bateu feio", "colisao": "Você bateu feio", "queda": "Você caiu feio"}.get(tipo, "Você apanhou até apagar")
	Jogo.travar("combate_chao")
	guardar()
	if is_instance_valid(_cena):
		_cena.cancelar()
	Eventos.jogador_caiu.emit(motivo)
	if j.veiculo and j.veiculo.has_method("sair"):
		j.veiculo.sair(j)
	j.animar("caido")
	_pose = "caido"
	Audio.tocar("queda_corpo", j.global_position)
	await get_tree().create_timer(2.6, false).timeout
	if partida != _partida or Jogo.estado not in [Jogo.Estado.JOGANDO, Jogo.Estado.PAUSADO]:
		return
	var grave := tipo in ["tiro", "faca", "atropelamento"]
	var horas := 14 if grave else 6
	await Interface.transicao(_internar.bind(horas), "%s. Pronto-Socorro Municipal, %d horas depois." % [motivo, horas])
	if partida != _partida or Jogo.jogador == null:
		return
	_caindo = false
	_posar("parado")
	Jogo.destravar("combate_chao")
	var dias := 3 if grave else 1
	var pago := minf(CONTA_FARMACIA, floorf(maxf(0.0, Vida.dinheiro)))
	if pago > 0.0:
		Vida.pagar(pago, "Remédios da farmácia")
	_afastar(dias, "Licença médica")
	Interface.notificar("Alta com %s de licença. Remédios: R$ %d." % ["%d dias" % dias if dias > 1 else "1 dia", int(pago)], "info")


func _internar(horas: int) -> void:
	Mundo.entrar_interior("hospital")
	Relogio.avancar(horas * 60)
	Vida.mudar_saude(55.0 - Vida.saude)
	Vida.mudar_energia(30.0)
	Vida.mudar_estresse(-15.0)
	var leito := _ponto("leito")
	if leito and Jogo.jogador:
		Jogo.jogador.teleportar(Transform3D(Basis(Vector3.UP, leito.global_rotation.y), leito.global_position))


func _ponto(nome: String) -> Node3D:
	var p := Jogo.principal
	if p == null or p.interior == null or p.interior.get_child_count() == 0:
		return null
	return p.interior.get_child(p.interior.get_child_count() - 1).get_node_or_null("Pontos/" + nome)


func _ao_entrar(id: String) -> void:
	_limpar_marcas()
	var balcao := _ponto("recepcao") if id == "hospital" else null
	if balcao == null:
		return
	var i := Interativo.new()
	i.raio = 0.9
	i.texto = "Pedir atendimento"
	i.acionado.connect(_atendimento)
	i.position = Vector3(0, 1.0, -0.5)
	balcao.add_child(i)


func _atendimento(_j: Node3D) -> void:
	if Vida.saude >= 90.0:
		Interface.notificar("A triagem dispensou você: está tudo bem.")
		return
	var espera := 60 + int((100.0 - Vida.saude) * 2.0)
	var partida := _partida
	var r: int = await Interface.escolher("Pronto-Socorro Municipal", "Fila de %d minutos até o médico." % espera,
		[{"texto": "Esperar e ser atendido"}, {"texto": "Deixar para depois"}], 0.0, true)
	if r != 0 or partida != _partida or Jogo.estado != Jogo.Estado.JOGANDO:
		return
	await Interface.transicao(func():
		Relogio.avancar(espera)
		Vida.mudar_saude(35.0), "Curativo feito, %d minutos depois" % espera)


# --- Refém --------------------------------------------------------------------

## Cena de refém. Devolve {"resultado": "rendido"|"alvejado"|"alvejado_morto"|"refem_ferido"|"fugiu"|"cancelado",
## "tiro_legitimo": bool, "negociou": bool, "resumo": String}. opcoes: {"oc", "variacao", "calma": 0..100, "apoio": bool}
func cena_refem(sequestrador: Node3D, refem: Node3D, opcoes := {}) -> Dictionary:
	if not is_instance_valid(sequestrador) or not is_instance_valid(refem) or Jogo.jogador == null or _cena:
		return {"resultado": "cancelado", "tiro_legitimo": false, "negociou": false, "resumo": ""}
	var c := Refem.new()
	_cena = c
	add_child(c)
	var r: Dictionary = await c.conduzir(sequestrador, refem, opcoes)
	if _cena == c:
		_cena = null
	c.queue_free()
	return r


func em_cena_refem(npc: Node3D) -> bool:
	return is_instance_valid(_cena) and (npc == _cena.sequestrador or npc == _cena.refem)


func eh_refem(npc: Node) -> bool:
	return is_instance_valid(_cena) and npc == _cena.refem and _cena.preso


## Abre a conversa com o sequestrador (tecla E na cena, ou `abordagem` quando o alvo está nela).
func negociar() -> void:
	if is_instance_valid(_cena):
		await _cena.negociar()


# --- Salvar -------------------------------------------------------------------

func exportar() -> Dictionary:
	var d := {"municao": municao, "armas_cauteladas": armas_cauteladas, "saques": _saques, "saque_ate": _saque_ate,
		"atropelados": _atropelados, "afastamento": _afastamento, "disparos": _registros}
	if not retorno.fotografando and not retorno.dia.is_empty():
		d.inicio_dia = retorno.dia
	return d


func importar(d: Dictionary) -> void:
	var m: Dictionary = d.get("municao", {})
	for a in ["pistola", "fuzil"]:
		var v: Array = m.get(a, [0, 0])
		municao[a] = [int(v[0]), int(v[1])]
	armas_cauteladas = d.get("armas_cauteladas", [])
	_saques = int(d.get("saques", 0))
	_saque_ate = int(d.get("saque_ate", 0))
	_atropelados = int(d.get("atropelados", 0))
	_afastamento = d.get("afastamento", {})
	_registros.assign(d.get("disparos", []))
	_julgados.clear()
	arma_atual = ""
	retorno.dia = d.get("inicio_dia", {})
