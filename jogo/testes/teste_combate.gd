extends "res://testes/combate_base.gd"
## Julgamento do tiro, arma na mão, regras da luta e tamanho do save.

const Forca := preload("res://combate/forca.gd")
const Regras := preload("res://combate/luta_regras.gd")


func teste_avaliacao_cada_caso() -> void:
	var casos := [
		["arma apontada para o policial", {"arma": "revolver", "ameaca": "jogador", "ameaca_ha": 0.0}, "legitimo"],
		["arma no refém", {"arma": "pistola", "ameaca": "refem", "ameaca_ha": 0.1, "dist": 0.4}, "legitimo"],
		["largou há meio segundo", {"arma": "pistola", "ameaca": "terceiro", "ameaca_ha": 0.5, "rendido": true}, "legitimo"],
		["rendido há 3 s", {"arma": "", "ameaca": "jogador", "ameaca_ha": 3.0, "rendido": true}, "indevido"],
		["algemado", {"arma": "", "algemado": true}, "indevido"],
		["caído", {"arma": "revolver", "ameaca": "jogador", "ameaca_ha": 0.2, "caido": true}, "indevido"],
		["foge armado sem apontar", {"arma": "pistola", "fugindo": true, "verbalizou": true}, "dubio"],
		["arma na mão, mandou largar", {"arma": "pistola", "verbalizou": true, "dist": 10.0}, "legitimo"],
		["arma na mão, não mandou largar", {"arma": "pistola", "dist": 10.0}, "dubio"],
		["faca a 3 m", {"arma": "faca", "ameaca": "jogador", "ameaca_ha": 0.0, "dist": 3.0}, "legitimo"],
		["faca a 15 m", {"arma": "faca", "ameaca": "jogador", "ameaca_ha": 0.0, "dist": 15.0}, "dubio"],
		["foge com faca", {"arma": "faca", "fugindo": true}, "indevido"],
		["soco", {"arma": "", "ameaca": "jogador", "ameaca_ha": 0.0}, "indevido"],
		["apanhando muito", {"arma": "", "ameaca": "jogador", "ameaca_ha": 0.0, "ferido": true}, "dubio"],
		["foge desarmado", {"arma": "", "fugindo": true, "verbalizou": true}, "indevido"],
		["pedestre", {}, "indevido"]]
	for c: Array in casos:
		var r := Forca.avaliar(c[1])
		igual(r.classe, c[2], c[0])
		conferir(r.motivo != "" and r.legitimo == (c[2] == "legitimo"), c[0] + ": motivo e campo legitimo")
	conferir(Forca.avaliar({"arma": "pistola", "ameaca": "jogador", "ameaca_ha": 0.0, "terceiro_atras": true}).risco, "terceiro atrás fica anotado")
	igual(Forca.avaliar({"arma": "", "fugindo": true, "genero": "f"}).motivo, "Ela fugia desarmada. Fuga não autoriza tiro.", "frase no feminino")
	igual(Forca.avaliar_desvio({"classe": "legitimo"}).classe, "dubio", "bala perdida em agressão real")
	igual(Forca.avaliar_desvio({}).classe, "indevido", "acertou inocente sem agressão")


func teste_arma_na_mao() -> void:
	var j: Node3D = await _na_rua()
	igual(Combate.atirar(), {}, "guardada não atira")
	Combate.sacar("fuzil")
	igual(Combate.arma_atual, "", "não saca o que não cautelou")
	Combate.sacar("pistola")
	await quadros(40)
	conferir(j.ponto_mao().get_node_or_null("Arma") != null, "arma presa na mão")
	for peca in ["Boca/Clarao", "Ejecao", "Ferrolho", "Carregador"]:
		conferir(j.ponto_mao().get_node_or_null("Arma/" + peca) != null, "a pistola tem " + peca)
	conferir(not Combate.atirar().is_empty(), "atira")
	igual(Combate.municao.pistola[0], 15, "gastou um cartucho")
	await quadros(20)
	conferir(Combate.recarregar(), "recarrega")
	igual(Combate.atirar(), {}, "não atira recarregando")
	await quadros(130)
	igual(Combate.municao.pistola, [16, 31], "carregador completo")
	Jogo.travar("menu_teste")
	Input.action_press("atirar")
	await quadros(4)
	Jogo.destravar("menu_teste")
	await quadros(4)
	igual(Combate.municao.pistola[0], 16, "o clique que fechou o menu não dispara")
	Input.action_release("atirar")
	await quadros(3)
	Input.action_press("atirar")
	await quadros(3)
	Input.action_release("atirar")
	igual(Combate.municao.pistola[0], 15, "clique novo dispara")
	Combate.guardar()
	await quadros(3)
	igual(Combate.atirar(), {}, "guardou, não atira")
	conferir(j.ponto_mao().get_node_or_null("Arma") == null, "mão vazia")


func teste_dispersao_e_recuo() -> void:
	var j: Node3D = await _na_rua()
	Combate.sacar("pistola")
	await quadros(40)
	var solta := Combate.dispersao()
	Input.action_press("mirar")
	await quadros(5)
	var mirada := Combate.dispersao()
	conferir(mirada < solta * 0.4, "mirar fecha a dispersão (%.3f para %.3f)" % [solta, mirada])
	Vida.estresse = 95.0
	Vida.energia = 10.0
	conferir(Combate.dispersao() > mirada * 1.15, "cansado e estressado erra mais")
	var antes: Vector3 = j.mira().direcao
	Combate.atirar()
	await quadros(2)
	conferir(j.mira().direcao.y > antes.y + 0.005, "a câmera sobe com o recuo")
	await quadros(60)
	conferir(absf(j.mira().direcao.y - antes.y) < 0.012, "e volta")
	Input.action_release("mirar")


func _taxa(forca: float, defesa: float, folego: float, faixa: int, colegas: int, acerto: float, temperamento := "folgado") -> Dictionary:
	var c := {"venceu": 0, "perdeu": 0, "fugiu": 0, "trocas": 0}
	for i in 2000:
		var r := Regras.new()
		r.preparar_jogador(forca, defesa, folego, faixa, colegas, 100.0)
		r.preparar_adversario({"temperamento": temperamento, "idade": 28})
		while r.fim == "":
			r.nova_intencao()
			var acao: String = Regras.RESPOSTA[r.intencao] if randf() < acerto else [Regras.GOLPEAR, Regras.BLOQUEAR, Regras.SOLTAR, Regras.NADA].pick_random()
			r.resolver(acao, 0.5)
		c[r.fim] += 1
		c.trocas += r.trocas
	for k in ["venceu", "perdeu", "fugiu"]:
		c[k] = c[k] / 20.0
	c.trocas /= 2000.0
	return c


func teste_luta_em_massa() -> void:
	var niveis := [
		["fraco, exausto", 0.55, 0.55, 0.6, 0, 0], ["fraco, sem treino", 0.7, 0.65, 0.85, 0, 0], ["mediano", 1.0, 1.0, 1.0, 0, 0],
		["mediano, faixa azul", 1.0, 1.0, 1.0, 2, 0], ["treinado, faixa roxa", 1.2, 1.2, 1.15, 3, 0], ["forte, faixa preta", 1.35, 1.35, 1.3, 5, 0],
		["fraco com um colega", 0.7, 0.65, 0.85, 0, 1]]
	var bom := []
	for n: Array in niveis:
		var a := _taxa(n[1], n[2], n[3], n[4], n[5], 0.75)
		var b := _taxa(n[1], n[2], n[3], n[4], n[5], 0.35)
		bom.append(a)
		print("       %-22s bom reflexo: vence %4.1f%% perde %4.1f%% | ruim: vence %4.1f%% perde %4.1f%% | %.1f trocas" % [
			n[0], a.venceu, a.perdeu, b.venceu, b.perdeu, a.trocas])
	conferir(bom[0].perdeu > 65.0, "exausto e fraco perde quase sempre")
	conferir(bom[1].perdeu > 45.0, "fraco e sem treino perde de verdade")
	conferir(bom[2].venceu > 45.0 and bom[2].perdeu > 8.0, "mediano que responde bem costuma vencer")
	conferir(bom[4].venceu > bom[3].venceu and bom[3].venceu > bom[2].venceu, "faixa ajuda")
	conferir(bom[5].venceu > 80.0, "faixa preta domina")
	conferir(bom[6].perdeu < bom[1].perdeu - 15.0, "colega muda a briga")
	conferir(_taxa(1.0, 1.0, 1.0, 0, 0, 0.35).perdeu > 40.0, "mediano que responde mal perde")


## Os degraus vêm da `rotina` (Vida.bonus_luta): aqui só se garante que meio ponto conta e que passar de 5 não.
func teste_bonus_de_faixa() -> void:
	var antes := -1.0
	for bonus: float in [0.0, 1.0, 1.5, 2.0, 2.5, 3.0, 4.0, 5.0]:
		var r := Regras.new()
		r.preparar_jogador(1.0, 1.0, 1.0, bonus, 0, 100.0)
		conferir(r.poder > antes, "bônus %.1f vale mais que o anterior" % bonus)
		antes = r.poder
	var alem := Regras.new()
	alem.preparar_jogador(1.0, 1.0, 1.0, 7.0, 0, 100.0)
	igual(alem.poder, antes, "o bônus para em 5")


func teste_excesso_em_rendido() -> void:
	var r := Regras.new()
	r.preparar_jogador(1.0, 1.0, 1.0, 0, 0, 100.0)
	r.preparar_adversario({"temperamento": "assustado"})
	r.intencao = "rendido"
	r.resolver(Regras.GOLPEAR)
	igual(r.excesso, 1, "bater em rendido é excesso")
	r.intencao = "rendido"
	r.resolver(Regras.IMOBILIZAR)
	igual(r.fim, "venceu", "imobilizar encerra")


func teste_save_nao_cresce_com_a_foto_do_dia() -> void:
	await _na_rua()
	var a := JSON.stringify(Salvamento.capturar()).length()
	Combate.retorno.dia = Combate.retorno.tirar()
	conferir(not Combate.retorno.dia.sistemas.Combate.has("inicio_dia"), "a foto não carrega outra")
	var b := JSON.stringify(Salvamento.capturar()).length()
	conferir(b < a * 2.3, "tamanho estável (%d para %d)" % [a, b])
