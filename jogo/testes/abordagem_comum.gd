extends "res://testes/caso.gd"
## Peças comuns dos testes de abordagem: pessoa e carro falsos, robô que responde aos menus por id e montagem mínima da cena.

const Conversa := preload("res://abordagem/conversa.gd")
const Fatos := preload("res://abordagem/fatos.gd")
const Falas := preload("res://abordagem/falas.gd")
const TEMPERAMENTOS := ["calmo", "nervoso", "folgado", "agressivo", "assustado"]


class PessoaFalsa extends Node3D:
	var ficha := {}
	var estado := "andando"
	var saude := 100.0
	var algemado := false
	var veiculo: Node3D
	var resposta := "obedeceu"
	var luta := "rendido" ## como termina uma agressão: rendido, fugindo, caido
	var falas := 0
	var _tempo := 0.0

	func _physics_process(delta: float) -> void:
		_tempo += delta
		if estado == "fugindo":
			global_position += Vector3(3.0 * delta, 0, 0)
			if _tempo > 4.0:
				estado = "rendido" if resposta != "some" else "parado"
		elif estado == "agredindo" and _tempo > 1.0:
			estado = luta
			_tempo = 0.0

	func mandar_parar(_autor: Node3D) -> String:
		var r: String = ficha.get("reacao_forcada", "")
		if r == "":
			r = "fugiu" if resposta == "some" else resposta
		match r:
			"obedeceu": estado = "abordado"
			"fugiu": fugir_de(_autor)
			"reagiu": agredir(_autor)
		return r

	func ir_para(pos: Vector3, _correndo := false) -> void: global_position = pos
	func olhar_para(_pos: Vector3) -> void: pass
	func animar(_nome: String) -> void: pass
	func falar(_texto: String, _segundos := 3.0) -> void: falas += 1
	func seguir(_alvo: Node3D) -> void: estado = "seguindo"
	func parar() -> void: pass
	func ponto_mao() -> Node3D: return self
	func levantar() -> void: estado = "parado"
	func levar_dano(_qtd: float, _tipo: String, _autor: Node, _parte := "tronco") -> void: pass
	func render() -> void: estado = "rendido"
	func soltar() -> void: estado = "parado"
	func algemar() -> void:
		algemado = true
		estado = "algemado"
	func fugir_de(_de: Variant) -> void:
		estado = "fugindo"
		_tempo = 0.0
	func agredir(_quem: Node3D) -> void:
		estado = "agredindo"
		_tempo = 0.0


class CarroFalso extends Node3D:
	signal fuga_encerrada(como: String)
	var ficha := {}
	var motorista: Node3D
	var tem_condutor := true
	var em_fuga := false
	var ordem := "obedeceu"
	var liberado := false
	var dono_pessoas: Node
	func _physics_process(delta: float) -> void:
		if em_fuga:
			global_position.z += 14.0 * delta
	func velocidade_kmh() -> float: return 50.0 if em_fuga else 0.0
	func parado() -> bool: return ordem == "obedeceu" and not em_fuga
	func abordado() -> bool: return false
	func mandar_encostar() -> String:
		em_fuga = ordem == "fugiu"
		return ordem
	func fugir_de(_de: Node3D) -> void: em_fuga = true
	func ficha_condutor() -> Dictionary: return ficha.condutor
	func liberar_abordagem() -> void: liberado = true
	func fazer_descer() -> Node3D:
		if motorista == null:
			var n := PessoaFalsa.new()
			n.ficha = ficha.condutor
			dono_pessoas.add_child(n)
			n.global_position = global_position + Vector3(1.5, 0, 0)
			motorista = n
			tem_condutor = false
		return motorista


## Responde aos menus por id. plano: ids em ordem; acabou o plano, tenta `depois`.
class Robo extends RefCounted:
	var plano: Array = []
	var depois: Array = ["decidir", "liberado"]
	var vistos: Array = []

	func responder(_titulo: String, _texto: String, opcoes: Array) -> int:
		var ids := opcoes.map(func(o: Dictionary) -> String: return str(o.get("id", "")) if o.get("bloqueada", "") == "" else "-")
		vistos.append_array(ids)
		for i in plano.size():
			if ids.has(plano[i]):
				var id: String = plano[i]
				plano.remove_at(i)
				return ids.find(id)
		for id in depois:
			if ids.has(id):
				return ids.find(id)
		return ids.find("Voltar") if ids.has("Voltar") else 0


var _robo: Robo
var _sinais := {"ini": 0, "fim": 0, "detido": 0, "ultimo": {}}


func _montar(ficha: Dictionary = {}, farda := true) -> PessoaFalsa:
	var j: Node3D = load("res://jogador/jogador.tscn").instantiate()
	add_child(j)
	j.set_physics_process(false) # não há chão neste cenário
	j.fardado = farda
	Jogo.jogador = j
	Jogo.estado = Jogo.Estado.JOGANDO
	Relogio.reiniciar(14, 0)
	for a in Vida.atributos:
		Vida.atributos[a] = 50.0
	Vida.estresse = 15.0
	Combate.armas_cauteladas = ["pistola"]
	Abordagem.novo_jogo()
	Abordagem.ritmo = 0.0
	if "automatico" in Copom:
		Copom.automatico = true
	_robo = Robo.new()
	Interface.responder_teste = _robo.responder
	Eventos.abordagem_iniciada.connect(_ini)
	Eventos.abordagem_encerrada.connect(_fim)
	Eventos.npc_detido.connect(_detido)
	return _pessoa(ficha)


func _pessoa(ficha: Dictionary) -> PessoaFalsa:
	var p := PessoaFalsa.new()
	p.ficha = _ficha(ficha)
	add_child(p)
	p.global_position = Jogo.jogador.global_position + Vector3(2, 0, 0)
	return p


func _ficha(extra: Dictionary) -> Dictionary:
	var f := {"id": 1000, "nome": "Ana Prado", "idade": 31, "genero": "m", "documento": "1", "papel": "civil", "temperamento": "calmo",
		"procurado": false, "motivo_procurado": "", "antecedentes": [], "armado": "", "embriaguez": 0.0, "itens": ["celular"],
		"cooperacao": 90.0, "conhece_jogador": false, "sinais": []}
	f.merge(extra, true)
	return f


func _exit_tree() -> void:
	Interface.responder_teste = Callable()
	Abordagem.ritmo = 1.0
	if "automatico" in Copom:
		Copom.automatico = false
	for par in [[Eventos.abordagem_iniciada, _ini], [Eventos.abordagem_encerrada, _fim], [Eventos.npc_detido, _detido]]:
		if par[0].is_connected(par[1]):
			par[0].disconnect(par[1])
	Combate.devolver_armas()
	Abordagem.novo_jogo()


func _ini(_a: Node3D) -> void: _sinais.ini += 1
func _detido(_n: Node3D) -> void: _sinais.detido += 1
func _fim(_a: Node3D, r: Dictionary) -> void:
	_sinais.fim += 1
	_sinais.ultimo = r


func _tem(r: Dictionary, tipo: String) -> bool:
	return r.get("excessos_lista", []).any(func(e: Dictionary) -> bool: return e.tipo == tipo)


func _livre() -> void:
	conferir(not Abordagem.em_andamento, "encerrou")
	conferir(Jogo.controle_livre(), "jogador destravado")
	igual(_sinais.ini, _sinais.fim, "iniciada e encerrada em par")
	# Detido fora de ocorrência abre uma condução ao DP; aqui só interessa a abordagem.
	await get_tree().process_frame
	Ocorrencias.novo_jogo()


func _carro(ficha: Dictionary, condutor: Dictionary = {}) -> CarroFalso:
	var c := CarroFalso.new()
	c.ficha = {"placa": "BRA2E19", "modelo": "sedan", "cor": "prata", "ano": 2019, "situacao": "regular", "sinais": [], "itens": [],
		"condutor": _ficha(condutor.merged({"cnh": true}))}
	c.ficha.merge(ficha, true)
	c.dono_pessoas = self
	add_child(c)
	c.global_position = Jogo.jogador.global_position + Vector3(2.5, 0, 0)
	Veiculos.registro[c.ficha.placa] = c.ficha
	return c
