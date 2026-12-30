extends Node
## Cabeça de um NPC armado: saca, mira, atira, erra, procura cobertura, foge ou se rende.
## Vive como filho do NPC enquanto o combate o controla; usa só as funções públicas do contrato.

const Armas := preload("res://combate/armas.gd")
const FORA := ["rendido", "caido", "morto", "algemado", "fugindo"]

enum { SACANDO, ATIRANDO, INDO, ABRIGADO, CORPO }

var npc: Node3D
var alvo: Node3D
var arma := ""
var fase := SACANDO
var municao := 6
var coragem := 60.0 ## a zero, rende-se ou corre
var disparos := 0
var _t := 0.0
var _t_tiro := 0.0
var _t_animo := 0.7
var _abrigo := Vector3.ZERO
var _exposto := Vector3.INF
var _saude := 100.0


func comecar(quem: Node3D, contra: Node3D) -> void:
	npc = quem
	alvo = contra
	arma = npc.ficha.armado
	municao = Armas.DADOS[arma].capacidade
	coragem = {"agressivo": 82.0, "folgado": 58.0, "nervoso": 48.0, "assustado": 32.0}.get(npc.ficha.temperamento, 55.0) + randf_range(-10, 10)
	_saude = npc.saude
	# Tempo de sacar: é a chance de o policial mandar largar, abrigar-se ou reagir.
	_t = randf_range(0.8, 1.4)
	npc.ficha["arma_na_mao"] = true
	Combate.pendurar_arma(npc, arma)
	npc.animar("mirar")
	npc.olhar_para(alvo.global_position)
	if arma == "faca":
		fase = CORPO


func _physics_process(delta: float) -> void:
	if npc.estado in FORA:
		terminar()
		return
	if not is_instance_valid(alvo) or ("estado" in alvo and alvo.estado in ["caido", "morto"]) or (alvo == Jogo.jogador and Combate.jogador_caido()):
		npc.fugir_de(alvo.global_position if is_instance_valid(alvo) else npc.global_position + Vector3.FORWARD)
		terminar()
		return
	_t -= delta
	_t_tiro -= delta
	_t_animo -= delta
	if _t_animo <= 0.0:
		_t_animo = 0.7
		if _animo():
			return
	var dist := npc.global_position.distance_to(alvo.global_position)
	if fase == CORPO:
		_faca(dist)
		return
	npc.olhar_para(alvo.global_position)
	match fase:
		SACANDO:
			Combate.ameacou(npc, alvo)
			if _t <= 0.0:
				_expor()
		ATIRANDO:
			Combate.ameacou(npc, alvo)
			if _t_tiro <= 0.0:
				_tentar_tiro(dist)
			if _t <= 0.0:
				_procurar_abrigo()
		INDO:
			if npc.global_position.distance_to(_abrigo) < 0.8 or _t <= 0.0:
				npc.parar()
				npc.animar("ajoelhado")
				fase = ABRIGADO
				_t = randf_range(1.6, 3.2)
				_recarregar()
		ABRIGADO:
			if _t <= 0.0:
				_expor()


func _recarregar() -> void:
	if municao <= 0:
		municao = Armas.DADOS[arma].capacidade
		_t += 1.6


func _expor() -> void:
	fase = ATIRANDO
	_t = randf_range(2.2, 3.8)
	_t_tiro = randf_range(0.25, 0.6)
	npc.parar()
	npc.animar("mirar")
	if not Combate.linha_livre(npc, alvo):
		# Volta ao último ponto de onde via o alvo, ou avança alguns passos.
		var d := npc.global_position.direction_to(alvo.global_position)
		npc.ir_para(_exposto if _exposto != Vector3.INF else npc.global_position + d * 4.0, false)
		npc.animar("mirar")


func _tentar_tiro(dist: float) -> void:
	if municao <= 0:
		_procurar_abrigo()
		return
	if not Combate.linha_livre(npc, alvo):
		_t_tiro = 0.3
		return
	_exposto = npc.global_position
	municao -= 1
	disparos += 1
	_t_tiro = Armas.DADOS[arma].cadencia + randf_range(0.35, 1.1)
	npc.animar("atirar")
	# Gente comum atira mal: nervosismo, distância, bebida e ferimento abrem o tiro.
	var disp: float = 0.07 + dist * 0.0015 + 0.05 * float(npc.ficha.get("embriaguez", 0.0)) + (100.0 - npc.saude) * 0.0005
	if npc.ficha.temperamento in ["nervoso", "assustado"]:
		disp += 0.018
	if disparos == 1:
		disp += 0.03
	Combate.tiro_de_npc(npc, alvo, arma, disp)


## Ponto a 3–9 m em que algo tapa a visão do alvo na altura do peito agachado.
func _procurar_abrigo() -> void:
	var melhor := Vector3.INF
	var nota := INF
	var aqui := npc.global_position
	for i in 12:
		var a := TAU * i / 12.0 + randf() * 0.4
		var p := aqui + Vector3(cos(a), 0, sin(a)) * randf_range(3.0, 9.0)
		if not Combate.tapado(p + Vector3.UP * 0.8, alvo.global_position + Vector3.UP * 1.5):
			continue
		if Combate.tapado(aqui + Vector3.UP * 0.5, p + Vector3.UP * 0.5): # não atravessa parede
			continue
		var n := aqui.distance_to(p) + maxf(0.0, 6.0 - p.distance_to(alvo.global_position)) * 2.0
		if n < nota:
			nota = n
			melhor = p
	if melhor == Vector3.INF:
		_t = randf_range(1.5, 2.5)
		if municao <= 0:
			fase = ABRIGADO
			npc.animar("ajoelhado")
			coragem -= 12.0
			_recarregar()
		return
	_abrigo = melhor
	fase = INDO
	_t = 4.0
	npc.ir_para(melhor, true)


func _faca(dist: float) -> void:
	if dist < 9.0:
		Combate.ameacou(npc, alvo)
	if dist > 1.45:
		if _t <= 0.0:
			_t = 0.3
			npc.ir_para(alvo.global_position, true)
	elif alvo == Jogo.jogador:
		if not Combate.em_luta():
			_brigar()
	elif _t_tiro <= 0.0:
		_t_tiro = 1.3
		npc.parar()
		npc.animar("soco")
		alvo.levar_dano(Armas.DADOS.faca.dano * randf_range(0.4, 1.0), "faca", npc)


func _brigar() -> void:
	set_physics_process(false)
	npc.parar()
	var r: String = await Combate.lutar(npc)
	if not is_inside_tree():
		return
	if npc.estado == "agredindo":
		if r == "venceu":
			npc.render()
		else:
			npc.fugir_de(Jogo.jogador if Jogo.jogador else npc.global_position + Vector3.FORWARD)
	terminar()


## Ordem de largar a arma, dada pelo jogador.
func ouvir_ordem() -> void:
	coragem -= 9.0 + Vida.atributo("comunicacao") * 0.12
	_t_animo = minf(_t_animo, 0.4)


## Devolve true se desistiu.
func _animo() -> bool:
	coragem -= maxf(0.0, _saude - npc.saude) * 0.9
	_saude = npc.saude
	coragem -= 1.2 + 2.5 * Combate.policiais_perto(npc.global_position, 25.0)
	if Combate.mirando_em(npc):
		coragem -= 4.0
	if municao <= 0:
		coragem -= 5.0
	if coragem > 0.0:
		return false
	if npc.global_position.distance_to(alvo.global_position) > 14.0 and randf() < 0.45:
		npc.fugir_de(alvo)
	else:
		npc.falar("Perdi! Tô largando, não atira!")
		npc.render()
	terminar()
	return true


func terminar() -> void:
	set_physics_process(false)
	if npc.estado != "fugindo":
		Combate.largar_arma(npc)
	queue_free()
