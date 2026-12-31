extends Node
## Monta uma abordagem na rua com o menu aberto. jogo.py foto x.png partida=1 hora=15 codigo=res://testes/foto_abordagem.gd [caso=carro]


func preparar(_raiz: Node) -> void:
	Mundo.sair_interior()
	var j: Node3D = Jogo.jogador
	j.teleportar(Transform3D(Basis.IDENTITY, Mundo.calcada_perto(Vector3(-60, 0, 30)) + Vector3.UP * 0.1))
	j.vestir(true)
	await _quadros(20)
	var f: Dictionary = Populacao.nova_ficha("civil")
	f.merge({"nome": "Rafael Nunes", "genero": "m", "idade": 34, "temperamento": "folgado", "cooperacao": 60.0, "reacao_forcada": "obedeceu",
		"sinais": ["rondando_veiculos", "apertou_passo"], "embriaguez": 0.0, "procurado": false, "armado": ""}, true)
	var alvo: Node3D
	if OS.get_cmdline_user_args().has("caso=carro"):
		alvo = Veiculos.criar("sedan", Transform3D(Basis.IDENTITY, j.global_position + Vector3(2.8, 0.2, -3.2)), {"placa": "RIO2A18", "modelo": "sedan",
			"cor": "prata", "ano": 2018, "situacao": "regular", "resposta": "obedeceu", "sinais": ["farol_apagado"], "condutor": f})
		alvo.tem_condutor = true
	else:
		alvo = Populacao.criar(f, j.global_position + Vector3(2.4, 0, 0), "foto")
	await _quadros(20)
	j.virar_para(alvo.global_position + Vector3.UP * 1.4)
	await _quadros(5)
	Abordagem.abordar(alvo)
	for escolha in ["Cumprimentar", "motivo", "Rodava" if OS.get_cmdline_user_args().has("caso=carro") else "Olhava"]:
		await get_tree().create_timer(2.5).timeout
		_apertar(escolha)
	await get_tree().create_timer(3.0).timeout


func _apertar(trecho: String) -> void:
	for b in Interface.find_children("*", "BaseButton", true, false):
		var texto := str(b.get("texto") if "texto" in b else b.get("text"))
		if b.is_visible_in_tree() and not b.disabled and texto.contains(trecho):
			b.pressed.emit()
			return


func _quadros(n: int) -> void:
	for i in n:
		await get_tree().physics_frame
