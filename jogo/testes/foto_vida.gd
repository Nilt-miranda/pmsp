extends Node
## foto ... partida=1 codigo=res://testes/foto_vida.gd tela=despertador|compras|supino|agachamento|esteira|saco|judo|faixa|contas|condicao|aulas|cama|fogao


func preparar(_raiz: Node) -> void:
	var tela := "condicao"
	for s in OS.get_cmdline_user_args():
		if s.begins_with("tela="):
			tela = s.trim_prefix("tela=")
	Relogio.correndo = false
	Relogio.reiniciar(22, 10)
	Vida.energia = 31.0
	Vida.estresse = 64.0
	Vida.fadiga = 45.0
	Vida.faixas = {"judo": 2, "jiu_jitsu": 0}
	Vida.academia.pontos.judo = 17.0
	Vida.academia.aulas.judo = 9
	Vida.marmitas_na_mochila = 1
	Vida.receber(3250.0, "Salário")
	Vida.pagar(86.4, "Mercado Bom Dia")
	Vida.contas._emitir("aluguel", 1350.0, 9)
	Vida.contas._emitir("luz", 118.35, -2)
	var r: Dictionary = Vida.academia.regras()
	match tela:
		"cama":
			Vida.casa.fazer(Vida.casa.deitar)
		"fogao":
			Vida.casa.fazer(Vida.casa.cozinhar)
		"despertador":
			Interface.abrir_painel(preload("res://vida/telas/despertador.gd").new(1440 + 330, 1440 + 420))
		"compras":
			Interface.abrir_painel(preload("res://vida/telas/compras.gd").new({"pao": 1, "carne": 2, "ovo": 1}))
		"faixa":
			Interface.abrir_painel(preload("res://vida/telas/cerimonia.gd").new("judo", 5))
		"contas":
			Interface.abrir_painel(preload("res://vida/telas/banco.gd").em_folha())
		"condicao", "aulas":
			var f := Interface.folha("Ficha" if tela == "condicao" else "Academia", "", 1092 if tela == "condicao" else 520, 780)
			f.corpo.add_child(load("res://vida/telas/%s.gd" % ("aba_condicao" if tela == "condicao" else "aulas")).new())
			Interface.abrir_painel(f)
		_:
			Mundo.entrar_interior("academia")
			Vida.academia.posicionar("tatame" if tela == "judo" else tela, "parado")
			var t: Control = preload("res://vida/telas/treino.gd").new(r.exercicios.get(tela, r.artes.get(tela)), 45.0)
			Interface.abrir_painel(t)
			for i in 60 * 6:
				t.passo(1.0 / 60.0)
				if t.jogo == "sequencia" and i % 45 == 44:
					t.tecla(t.fila[t.feitas] if i % 4 else "X")
				elif t.jogo == "ritmo" and absf(t.ponteiro - t.alvo) < 0.02:
					t.espaco(true)
				elif t.jogo in ["controle", "profundidade"]:
					t.espaco(t.ponteiro < t.alvo and not t._subindo)
