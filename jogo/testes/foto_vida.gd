extends Node
## uso_<ponto> mostra o corpo no lugar de uso.
## foto ... partida=1 codigo=res://testes/foto_vida.gd tela=despertador|compras|supino|agachamento|esteira|saco|judo|faixa|contas|condicao|aulas|cama|fogao|farmacia
## tela=faixa aceita nivel=1 a 7 (judô). tela=farmacia nivel=0 mostra só o balcão, com a dica de interação.


func preparar(_raiz: Node) -> void:
	var tela := "condicao"
	var nivel := 7
	for s in OS.get_cmdline_user_args():
		if s.begins_with("tela="):
			tela = s.trim_prefix("tela=")
		elif s.begins_with("nivel="):
			nivel = int(s.trim_prefix("nivel="))
	Relogio.correndo = false
	Relogio.reiniciar(22, 10)
	Vida.energia = 31.0
	Vida.estresse = 64.0
	Vida.fadiga = 45.0
	Vida.faixas = {"judo": 4, "jiu_jitsu": 2}
	Vida.academia.pontos.judo = 21.0
	Vida.academia.aulas.judo = 12
	Vida.academia.pontos.jiu_jitsu = 14.0
	Vida.academia.aulas.jiu_jitsu = 8
	Vida.marmitas_na_mochila = 1
	Vida.receber(3250.0, "Salário")
	Vida.pagar(86.4, "Mercado Bom Dia")
	Vida.contas._emitir("aluguel", 1350.0, 9)
	Vida.contas._emitir("luz", 118.35, -2)
	var r: Dictionary = Vida.academia.regras()
	match tela:
		"uso_cama", "uso_tv", "uso_chuveiro":
			await _corpo(Vida.casa, tela.trim_prefix("uso_"), {"cama": "dormir", "tv": "sentar", "chuveiro": "parado"})
		"uso_supino", "uso_esteira", "uso_agachamento", "uso_saco", "uso_tatame":
			Mundo.entrar_interior("academia")
			await _corpo(Vida.academia, tela.trim_prefix("uso_"),
				{"supino": "supino", "esteira": "correr", "agachamento": "agachamento", "saco": "soco", "tatame": "parado"})
		"cama":
			Vida.casa.fazer(Vida.casa.deitar)
		"fogao":
			Vida.casa.fazer(Vida.casa.cozinhar)
		"farmacia":
			Relogio.reiniciar(15, 0)
			Vida.saude = 72.0
			Vida.farmacia.ferido = true
			Vida.farmacia._usos = {"vitamina": Relogio.minutos - 300}
			Mundo.entrar_interior("farmacia")
			await get_tree().physics_frame
			Jogo.jogador.teleportar(Vida.farmacia.marcador("balcao").global_transform)
			if nivel != 0:
				Vida.farmacia.fazer(Vida.farmacia.atender)
		"despertador":
			Interface.abrir_painel(preload("res://vida/telas/despertador.gd").new(1440 + 330, 1440 + 420))
		"compras":
			Interface.abrir_painel(preload("res://vida/telas/compras.gd").new({"pao": 1, "carne": 2, "ovo": 1}))
		"faixa":
			Interface.abrir_painel(preload("res://vida/telas/cerimonia.gd").new("judo", nivel))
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


## Corpo no lugar de uso, visto por uma câmera de lado.
func _corpo(lugar: Node, ponto: String, animacoes: Dictionary) -> void:
	await get_tree().physics_frame
	lugar.posicionar(ponto, animacoes[ponto])
	var j := Jogo.jogador
	var cam := Camera3D.new()
	cam.fov = 60.0
	add_child(cam)
	var olho: Vector3 = j.global_position + j.global_basis.x * 1.7 - j.global_basis.z * 1.3 + Vector3.UP * 1.9
	cam.look_at_from_position(olho, j.global_position + Vector3.UP * 0.7)
	for i in 30:
		await get_tree().physics_frame
	cam.make_current()
