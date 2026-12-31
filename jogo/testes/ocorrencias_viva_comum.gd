extends "res://testes/ocorrencias_comum.gd"
## Base dos testes da rua viva: patrulha pronta na calçada, sinais anotados e a conferência de que nada sobrou.

const Denuncias := preload("res://ocorrencias/denuncias.gd")
const PONTO := Vector3(-60, 0, -60)

var _comecos: Array = []
var _fins: Array = [] ## [tipo, como]
var _escolha := "" ## id da opção na conversa da denúncia
var _pontos := 0


func _enter_tree() -> void:
	super()
	Ocorrencias.rua.comecou.connect(_ao_comecar)
	Ocorrencias.rua.terminou.connect(_ao_terminar)


func _exit_tree() -> void:
	Ocorrencias.rua.comecou.disconnect(_ao_comecar)
	Ocorrencias.rua.terminou.disconnect(_ao_terminar)
	super()


func _ao_comecar(ev: Dictionary) -> void:
	_comecos.append(ev.tipo)


func _ao_terminar(ev: Dictionary, como: String) -> void:
	_fins.append([ev.tipo, como])


func _responder(titulo: String, texto: String, ops: Array) -> int:
	if titulo == "Pessoa que chamou":
		for i in ops.size():
			if ops[i].id == _escolha:
				return i
		return 0 if _escolha != "" else -1
	if titulo.begins_with("Comunicar") or titulo == "Tem gente chamando a viatura":
		return -1
	return super(titulo, texto, ops)


func _rua() -> bool:
	await _partida()
	Relogio.correndo = false
	Quartel.turno_atual.fim = Relogio.minutos + 1400
	Ocorrencias._proxima = 1 << 40
	Ocorrencias.rua._proximo = 1 << 40
	_ir(Mundo.calcada_perto(PONTO))
	await quadros(40)
	_zerar()
	return Quartel.em_servico


func _zerar() -> void:
	_comecos.clear()
	_fins.clear()
	_ultimo = {}
	_trilha.clear()
	_modo = "completo"
	Vida.saude = 100.0
	Vida.estresse = 15.0
	_pontos = Carreira.pontos


func _limpo(quem: String) -> void:
	igual(Ocorrencias.rua.atual(), {}, quem + ": nada em curso")
	conferir(Ocorrencias.rua._ensaio == null and Ocorrencias.rua._alca == null, quem + ": sem sobra")
	var donos := get_tree().get_nodes_in_group("npc").filter(func(n: Node) -> bool: return n.dono == "rua" and not n.is_queued_for_deletion())
	igual(donos.size(), 0, quem + ": ninguém preso ao acontecimento")
	conferir(_da_ocorrencia() == 0 or not Ocorrencias.ativa.is_empty(), quem + ": sobrou gente da cena")
	conferir(Carreira.pontos >= _pontos, quem + ": ninguém perde ponto")
