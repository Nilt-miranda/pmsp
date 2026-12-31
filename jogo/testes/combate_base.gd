extends "res://testes/caso.gd"
## Apoio dos testes de combate: policial armado na avenida, pessoas à mão e tiro sem depender da sorte.

const LUGAR := Vector3(0, 0, -60)


func _exit_tree() -> void:
	Combate.luta_automatica = -1.0
	Ocorrencias.ativa = {}
	for a in ["atirar", "mirar", "interagir", "pular"]:
		Input.action_release(a)


## Policial fardado, armado e descansado no meio da avenida, virado para o norte.
func _na_rua() -> Node3D:
	await iniciar_partida()
	Mundo.sair_interior()
	await quadros(5)
	var j := Jogo.jogador
	j.teleportar(Transform3D(Basis.IDENTITY, LUGAR + Vector3.UP * 0.2))
	j.vestir(true)
	Vida.energia = 100.0
	Vida.estresse = 0.0
	Combate.receber_arma("pistola", 16, 32)
	await quadros(20)
	return j


func _pessoa(papel: String, onde: Vector3, extra := {}) -> Node3D:
	var f := {"papel": papel, "idade": 30, "temperamento": "calmo", "armado": "", "embriaguez": 0.0, "procurado": false}
	f.merge(extra, true)
	var n := Populacao.criar(f, onde + Vector3.UP * 0.1, "teste")
	await quadros(3)
	return n


func _mirar_em(npc: Node3D, altura := 1.2) -> void:
	Jogo.jogador.virar_para(npc.global_position + Vector3.UP * altura)
	await quadros(3)


## Tira a sorte da conta: só importa o que o tiro faz quando acerta.
func _tiro_certo(npc: Node3D, altura := 1.2) -> Dictionary:
	for i in 12:
		await _mirar_em(npc, altura)
		Combate._abertura = 0.0
		Input.action_press("mirar")
		await quadros(16)
		Jogo.jogador.virar_para(npc.global_position + Vector3.UP * altura)
		await quadros(2)
		var r := Combate.atirar()
		if r.get("acertou", "nada") != "nada":
			Input.action_release("mirar")
			return r
	Input.action_release("mirar")
	return {}


func _montar_refem() -> Array:
	var s: Node3D = await _pessoa("suspeito", LUGAR + Vector3(0, 0, -10), {"armado": "revolver", "temperamento": "nervoso"})
	var v: Node3D = await _pessoa("vitima", LUGAR + Vector3(0, 0, -9.4), {"temperamento": "assustado"})
	Ocorrencias.ativa = _ocorrencia()
	return [s, v]


## Ocorrência de mentira, no local. A fase "teste" não existe no roteiro real, então `ocorrencias` não monta cena por cima.
func _ocorrencia() -> Dictionary:
	return {"id": 9, "tipo": "refem", "natureza": "teste", "pos": LUGAR, "endereco": "Avenida", "bairro": "centro", "prioridade": 3,
		"criada": Relogio.minutos, "prazo": Relogio.minutos + 60, "estado": "no_local", "dados": {"fase": "teste"}}
