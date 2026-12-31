extends "res://testes/abordagem_comum.gd"
## Equilíbrio das regras e centenas de abordagens com menus sorteados.


# --- Equilíbrio ---

const TEMPERAMENTOS := ["calmo", "nervoso", "folgado", "agressivo", "assustado"]
const COOP := {"calmo": 76.0, "nervoso": 58.0, "folgado": 38.0, "agressivo": 24.0, "assustado": 66.0}


## Uma conversa só com as regras, por um policial que segue roteiro com o tom dado.
func _simular(rng: RandomNumberGenerator, temperamento: String, tom: String, culpado: bool, estresse := 0.0) -> Dictionary:
	var f := _ficha({"id": rng.randi(), "temperamento": temperamento, "cooperacao": clampf(COOP[temperamento] + rng.randf_range(-14, 14), 0, 100),
		"procurado": culpado and rng.randf() < 0.5, "itens": ["porcoes_venda"] if culpado else ["celular"]})
	var fatos: Array[Dictionary] = [Fatos.fato("escondeu_objeto")]
	var amb := {"comunicacao": 1.0, "controle": 1.0, "percepcao": 1.0, "descontrole": estresse, "colegas": 1}
	var c := Conversa.new(f, amb, fatos, rng)
	var eventos: Array = []
	var fila := ["verbalizar", "justificar", "posicionar", "documento", "pergunta", "radio", "busca"]
	var guarda := 0
	while not fila.is_empty() and guarda < 60:
		guarda += 1
		var a: String = fila[0]
		var r := {}
		if a == "radio":
			r = c.resultado_consulta({"encontrado": c.identificacao != "nome_falso", "procurado": f.procurado, "antecedentes": []})
			r.cedeu = true
		else:
			r = c.agir(a, {"verbalizar": tom, "justificar": "escondeu_objeto", "pergunta": "fato"}.get(a, ""))
		if r.evento != "":
			eventos.append(r.evento)
			c.conter({"fuga": "fuga", "luta": "luta", "saque": "arma"}[r.evento])
		if r.get("cedeu", true):
			fila.pop_front()
			if a == "busca":
				c.revistar()
	var res := c.encerrar(c.cabivel())
	res.eventos = eventos
	res.terminou = guarda < 60
	return res


func teste_equilibrio() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var n := 400
	var tab := {}
	for culpado in [false, true]:
		for t in TEMPERAMENTOS:
			for tom in ["calmo", "firme", "duro"]:
				var s := {"passos": 0.0, "fuga": 0.0, "luta": 0.0, "saque": 0.0, "queixa": 0.0, "excesso": 0.0, "correto": 0.0}
				for i in n:
					var r := _simular(rng, t, tom, culpado)
					conferir(r.terminou, "conversa travou: %s %s" % [t, tom])
					s.passos += r.passos
					for e in r.eventos:
						s[e] += 1.0
					s.queixa += float(r.reclamacao)
					s.excesso += float(r.excessos > 0)
					s.correto += float(r.correto)
				for k in s:
					s[k] = snappedf(s[k] / n, 0.01)
				tab["%s/%s/%s" % ["culpado" if culpado else "inocente", t, tom]] = s
				print("  %-30s %s" % ["%s/%s/%s" % ["culpado" if culpado else "inocente", t, tom], s])
	conferir(tab["inocente/folgado/calmo"].passos > tab["inocente/folgado/firme"].passos + 0.5, "calmo com folgado demora mais que firme")
	conferir(tab["inocente/folgado/duro"].passos < tab["inocente/folgado/calmo"].passos, "duro encurta com folgado")
	for t in TEMPERAMENTOS:
		var calmo: Dictionary = tab["inocente/%s/calmo" % t]
		var duro: Dictionary = tab["inocente/%s/duro" % t]
		conferir(duro.queixa > calmo.queixa + 0.05, "duro gera mais queixa: " + t)
		conferir(duro.excesso > calmo.excesso, "duro gera mais excesso: " + t)
		conferir(calmo.fuga + calmo.luta < 0.08, "inocente bem tratado quase nunca reage: %s %s" % [t, calmo])
		conferir(calmo.correto > 0.9, "roteiro correto é avaliado correto: " + t)
	var foge := 0.0
	for t in TEMPERAMENTOS:
		foge += tab["culpado/%s/firme" % t].fuga / TEMPERAMENTOS.size()
	conferir(foge > 0.08 and foge < 0.5, "culpado às vezes foge, não sempre: %.2f" % foge)


func teste_estresse_escapa_o_tom() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var tenso := 0
	var normal := 0
	for i in 300:
		tenso += int(_simular(rng, "folgado", "firme", false, 0.35).excessos > 0)
		normal += int(_simular(rng, "folgado", "firme", false, 0.0).excessos > 0)
	conferir(tenso > normal, "estresse leva a mais excesso (%d x %d)" % [tenso, normal])


## Centenas de abordagens completas, com menus sorteados: nada pode prender o jogo.
func teste_centenas_sem_travar() -> void:
	_montar().queue_free()
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	Interface.responder_teste = func(_t: String, _x: String, o: Array) -> int:
		if rng.randf() < 0.03:
			return -1
		var livres := range(o.size()).filter(func(i: int) -> bool: return o[i].get("bloqueada", "") == "")
		return livres[rng.randi() % livres.size()]
	var conta := {}
	for i in 300:
		Vida.estresse = rng.randf_range(0, 100)
		Vida.saude = 100.0
		Jogo.jogador.fardado = rng.randf() < 0.9
		var f := {"id": 5000 + i, "temperamento": TEMPERAMENTOS[i % 5], "cooperacao": rng.randf_range(10, 95),
			"procurado": rng.randf() < 0.3, "armado": ["", "", "", "faca", "revolver"][rng.randi() % 5], "genero": ["m", "f"][rng.randi() % 2],
			"documento": ["", "1"][rng.randi() % 2], "embriaguez": maxf(0.0, rng.randf_range(-1, 1)), "sinais": ["mao_cintura"] if rng.randf() < 0.5 else []}
		var alvo: Node3D
		if i % 3 == 0:
			alvo = _carro({"situacao": ["regular", "roubado", "licenciamento_vencido"][rng.randi() % 3], "adulterado": rng.randf() < 0.3,
				"itens": ["objeto_furtado"] if rng.randf() < 0.3 else []}, f)
		else:
			alvo = _pessoa(f)
			alvo.resposta = ["obedeceu", "obedeceu", "obedeceu", "ignorou", "fugiu", "reagiu", "some"][rng.randi() % 7]
			alvo.luta = ["rendido", "caido", "fugindo"][rng.randi() % 3]
		var r: Dictionary = await Abordagem.abordar(alvo, {"blitz": true} if i % 6 == 0 else {})
		conferir(r.decisao in ["liberado", "detido", "autuado", "fugiu", "luta"], "decisão fora do contrato: " + str(r.decisao))
		conferir(not Abordagem.em_andamento and Jogo.controle_livre(), "preso na abordagem %d" % i)
		var chave: String = "cancelada" if r.get("cancelada", false) else str(r.decisao)
		conta[chave] = conta.get(chave, 0) + 1
		# Detido fora de ocorrência abre uma condução ao DP; aqui só interessa a abordagem.
		await get_tree().process_frame
		Ocorrencias.novo_jogo()
		if is_instance_valid(alvo):
			if alvo is CarroFalso and is_instance_valid(alvo.motorista):
				alvo.motorista.queue_free()
			alvo.queue_free()
	print("  desfechos: ", conta)
	for d in ["liberado", "detido", "autuado", "fugiu", "luta"]:
		conferir(conta.get(d, 0) > 0, "nunca aconteceu: " + d)
	igual(_sinais.ini, _sinais.fim, "sinais em par")
