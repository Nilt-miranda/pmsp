extends "res://operacoes/controle.gd"
## Patrulha da ROCAM: dupla de moto, moto roubada no caminho, moto parecida que não é ela.


const Casos := preload("res://operacoes/casos.gd")

signal acabou(completa: bool)

var contas := {"acompanhamentos": 0, "presos": 0, "abortadas": 0, "fugas": 0, "quedas": 0, "boas_decisoes": 0, "abordagens": 0,
	"alarmes_falsos": 0, "excessos": 0, "recuperadas": 0}
var fase := "patrulha" ## patrulha, busca, perseguicao
var alvo: Node3D
var tipo_alvo := ""
var ficha_procurada := {}

var _parceiro: Node3D
var _moto_parceiro: Node3D
var _proximo := 0
var _baralho := []
var _ocupado := false
var _desde := 0
var _t := 0.0


func iniciar(salvo: Dictionary = {}) -> void:
	abrir_cena()
	_baralho = ["roubada", "parecida", "roubada", "parecida", "roubada"]
	_baralho.shuffle()
	if not salvo.is_empty():
		for k in salvo.contas:
			contas[k] = int(salvo.contas[k])
		_baralho = salvo.baralho
	_proximo = Relogio.minutos + randi_range(25, 45)
	Relogio.minuto_passou.connect(_ao_passar_minuto)
	_criar_parceiro()
	Interface.definir_objetivo("Patrulhe de moto com o parceiro")


func _minha_moto() -> Node3D:
	var v: Variant = Quartel.get("viatura")
	if is_instance_valid(v) and v is Node3D:
		return v
	return Jogo.jogador.veiculo if Jogo.jogador else null


func _criar_parceiro() -> void:
	var minha := _minha_moto()
	var perto_de: Vector3 = minha.global_position if minha else Jogo.jogador.global_position
	var base := minha.global_transform.basis if minha else Jogo.jogador.global_transform.basis
	_moto_parceiro = criar_veiculo("moto_rocam", Transform3D(base, perto_de + base.x * 2.2 + Vector3.UP * 0.1))
	var f: Dictionary = Populacao.nova_ficha("policial")
	if not Quartel.equipe.is_empty():
		f.nome = Quartel.equipe[0].nome
	_parceiro = criar_pessoa(f, perto_de + base.x * 3.4)
	if _moto_parceiro and _parceiro:
		_moto_parceiro.entrar(_parceiro, "motorista")
	if _moto_parceiro and minha:
		_moto_parceiro.seguir_veiculo(minha, 9.0)


func _ao_passar_minuto(m: int) -> void:
	if morto or _ocupado or Mundo.em_interior():
		return
	if fase == "patrulha" and m >= _proximo and not _baralho.is_empty() and Jogo.jogador and Jogo.jogador.veiculo != null:
		avisar(_baralho.pop_back())
	elif fase == "busca" and m - _desde > 50:
		Copom.transmitir("COPOM", "Sem mais informação da moto placa %s. Prossigam em patrulha." % ficha_procurada.placa)
		if is_instance_valid(alvo):
			alvo.circular(38.0)
		_voltar_a_patrulha()


## O COPOM passa a moto procurada. Na "parecida", a que cruza o caminho tem outra placa.
func avisar(tipo: String) -> Node3D:
	tipo_alvo = tipo
	fase = "busca"
	_desde = Relogio.minutos
	ficha_procurada = Veiculos.nova_ficha("moto")
	ficha_procurada.situacao = "roubado"
	Veiculos.registro[ficha_procurada.placa] = ficha_procurada
	var ficha := ficha_procurada
	if tipo == "parecida":
		ficha = Veiculos.nova_ficha("moto")
		ficha.cor = ficha_procurada.cor
		ficha.situacao = "regular"
		Veiculos.registro[ficha.placa] = ficha
	alvo = _criar_alvo(ficha)
	if alvo == null:
		_voltar_a_patrulha()
		return null
	Copom.transmitir("COPOM", "ROCAM, roubo há pouco. É uma %s, placa %s. Vista por último na %s." % [Casos.descrever(ficha_procurada),
		Copom.fonetico(ficha_procurada.placa), Mundo.endereco_em(alvo.global_position)])
	Interface.definir_objetivo("Procure a %s, placa %s" % [Casos.descrever(ficha_procurada), ficha_procurada.placa], alvo.global_position)
	return alvo


## Nasce fora da vista, uma ou duas quadras adiante, em trânsito calmo.
func _criar_alvo(ficha: Dictionary) -> Node3D:
	var eu := Jogo.jogador.global_position
	var a := randf() * TAU
	var melhor := PackedVector3Array()
	for i in 8:
		var p := eu + Vector3(cos(a + i * TAU / 8.0), 0, sin(a + i * TAU / 8.0)) * 140.0
		if absf(p.x) > 238.0 or absf(p.z) > 238.0:
			continue
		var destino := Vector3(-p.x * 0.8 + 10.0, 0, -p.z * 0.8 + 10.0)
		var r: PackedVector3Array = Veiculos.rota(Mundo.calcada_perto(p), destino)
		if r.size() >= 2 and r[0].distance_to(eu) > 80.0:
			melhor = r
			break
	if melhor.is_empty():
		return null
	var v := criar_veiculo("moto", Transform3D(Basis.looking_at((melhor[1] - melhor[0]).slide(Vector3.UP)), melhor[0] + Vector3.UP * 0.1), ficha)
	if v:
		v.seguir_rota(melhor, 34.0)
		v.chegou.connect(_dar_outra_volta)
	return v


func _dar_outra_volta() -> void:
	if fase == "busca" and is_instance_valid(alvo):
		var p := alvo.global_position
		alvo.seguir_rota(Veiculos.rota(p, Vector3(-p.x * 0.8, 0, -p.z * 0.6 + 30.0)), 34.0)


func _process(delta: float) -> void:
	if fase != "busca" or not is_instance_valid(alvo) or Jogo.jogador == null:
		return
	_t -= delta
	if _t > 0.0:
		return
	_t = 1.0
	var d := dist_plana(alvo.global_position, Jogo.jogador.global_position)
	if d < 45.0:
		Interface.definir_objetivo("Leia a placa. Se for %s, mande parar (F)" % ficha_procurada.placa, alvo.global_position)
	else:
		Interface.definir_objetivo("Procure a %s, placa %s" % [Casos.descrever(ficha_procurada), ficha_procurada.placa], alvo.global_position)


## Tecla F montado: manda parar a moto à frente.
func usar_tecla() -> bool:
	if fase != "busca" or _ocupado or not is_instance_valid(alvo) or Jogo.jogador.veiculo == null:
		return false
	if dist_plana(alvo.global_position, Jogo.jogador.global_position) > 28.0:
		return false
	mandar_parar()
	return true


func mandar_parar() -> void:
	_ocupado = true
	contas.abordagens += 1
	var minha := _minha_moto()
	if minha:
		minha.ligar_giroflex(true)
	if tipo_alvo == "roubada" and randf() < 0.85:
		await _perseguir(minha)
	else:
		await _parada_calma(minha)
	if morto:
		return
	_ocupado = false
	_voltar_a_patrulha()


func _parada_calma(minha: Node3D) -> void:
	if alvo.mandar_encostar() == "fugiu":
		await _perseguir(minha)
		return
	Interface.definir_objetivo("Desça e fale com o condutor (F)", alvo.global_position)
	fase = "parada"
	var t := 0.0
	while is_instance_valid(alvo) and t < 90.0:
		await pausa(0.25)
		if morto:
			return
		t += 0.25
		if not is_instance_valid(alvo):
			break
		if Jogo.jogador.veiculo == null and dist_plana(alvo.global_position, Jogo.jogador.global_position) < 4.5 and alvo.parado():
			break
	if minha and is_instance_valid(minha):
		minha.apagar_emergencia()
	if not is_instance_valid(alvo):
		return
	if t >= 90.0:
		alvo.liberar_abordagem()
		return
	var r := await abordar(alvo, {"motivo": "Moto com as características informadas pelo COPOM"})
	if morto:
		return
	contas.excessos += int(r.get("excessos", 0))
	if tipo_alvo == "parecida":
		contas.alarmes_falsos += 1
		if r.get("decisao", "") == "liberado":
			contas.boas_decisoes += 1
			Copom.transmitir(Jogo.nome_guerra, "COPOM, moto parecida, placa %s, regular. Condutor liberado." % Copom.fonetico(alvo.ficha.placa if is_instance_valid(alvo) else ""))
	elif r.get("decisao", "") == "detido":
		contas.presos += 1
		contas.recuperadas += 1
		contas.boas_decisoes += 1


func _perseguir(minha: Node3D) -> void:
	fase = "perseguicao"
	contas.acompanhamentos += 1
	var roubada := tipo_alvo == "roubada"
	var fugitivo := alvo
	alvo = null
	_soltos.erase(fugitivo)
	if fugitivo.chegou.is_connected(_dar_outra_volta):
		fugitivo.chegou.disconnect(_dar_outra_volta)
	if is_instance_valid(_moto_parceiro) and minha:
		_moto_parceiro.seguir_veiculo(minha, 14.0)
	_esperas += 1
	var r: Dictionary = await Operacoes.perseguir(fugitivo, minha, {"motivo": "Moto roubada" if roubada else "Fugiu da ordem de parada",
		"natureza": "Receptação" if roubada else "Desobediência", "roubado": roubada, "condutor": null})
	_fim_espera()
	if morto:
		return
	contas.presos += int(r.preso)
	contas.recuperadas += int(r.preso and roubada)
	contas.boas_decisoes += int(r.boa_decisao)
	contas.excessos += int(r.get("excessos", 0))
	match r.desfecho:
		"abortada": contas.abortadas += 1
		"fuga": contas.fugas += 1
		"queda": contas.quedas += 1


func _voltar_a_patrulha() -> void:
	fase = "patrulha"
	if is_instance_valid(alvo):
		Operacoes.guardar_restos([alvo], [])
		_soltos.erase(alvo)
	alvo = null
	_proximo = Relogio.minutos + randi_range(45, 90)
	Interface.definir_objetivo("Patrulhe de moto com o parceiro")
	if is_instance_valid(_moto_parceiro) and _minha_moto():
		_moto_parceiro.seguir_veiculo(_minha_moto(), 9.0)


func resumo(completa: bool = true) -> Dictionary:
	var r := contas.duplicate()
	r.completa = completa
	var decisoes: int = contas.acompanhamentos + contas.alarmes_falsos
	r.nota = 60 if decisoes == 0 else clampi(roundi(30.0 + 70.0 * contas.boas_decisoes / decisoes) - 10 * contas.excessos, 0, 100)
	r.texto = "Acompanhamentos %d, presos %d\nMotos recuperadas %d\nInterrompidos por risco %d, perdidos de vista %d, quedas %d\nMotos parecidas verificadas %d" % [
		contas.acompanhamentos, contas.presos, contas.recuperadas, contas.abortadas, contas.fugas, contas.quedas, contas.alarmes_falsos]
	return r


func exportar() -> Dictionary:
	return {"contas": contas, "baralho": _baralho}


func desmontar() -> void:
	if morto:
		return
	Interface.definir_objetivo("")
	var minha := _minha_moto()
	if _ocupado and minha and minha.eh_viatura():
		minha.apagar_emergencia()
	super()
