extends "res://testes/abordagem_comum.gd"
## Equilíbrio das regras. As centenas de abordagens com menus sorteados estão em teste_abordagem_centenas.gd.


# --- Equilíbrio ---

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
