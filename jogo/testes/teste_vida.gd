extends "res://testes/caso.gd"

const Pontos := preload("res://vida/pontos.gd")
const Treino := preload("res://vida/telas/treino.gd")


func _exit_tree() -> void:
	Pontos.respostas_teste.clear()
	Interface.respostas_teste.clear()
	Relogio.correndo = false
	Jogo.estado = Jogo.Estado.MENU


func _perto(obtido: float, esperado: float, margem: float, mensagem: String) -> void:
	conferir(absf(obtido - esperado) <= margem, "%s: esperado ~%.2f, veio %.2f" % [mensagem, esperado, obtido])


func teste_fatores() -> void:
	Vida.novo_jogo()
	for a: String in Vida.atributos:
		Vida.atributos[a] = 50.0
	Vida.energia = 100.0
	Vida.fome = 100.0
	Vida.estresse = 10.0
	for f: String in ["percepcao", "comunicacao", "controle", "forca", "defesa", "folego", "corrida", "mira", "recuperacao", "paciencia"]:
		_perto(Vida.call("fator_" + f), 1.0, 0.001, "fator_%s em condição normal" % f)
	var percepcao: float = Vida.fator_percepcao()
	Vida.energia = 5.0
	conferir(Vida.fator_percepcao() < percepcao * 0.75, "cansaço reduz percepção")
	conferir(Vida.fator_corrida() < 0.85, "cansaço reduz corrida")
	Vida.energia = 100.0
	Vida.fome = 0.0
	conferir(Vida.fator_recuperacao() < 0.4, "fome reduz recuperação")
	Vida.fome = 100.0
	igual(Vida.chance_descontrole(), 0.0, "calmo não descontrola")
	Vida.estresse = 100.0
	_perto(Vida.fator_paciencia(), 0.4, 0.01, "paciência no limite")
	conferir(Vida.fator_controle() < 0.6, "estresse derruba o controle")
	conferir(Vida.chance_descontrole() > 0.25, "estresse pode descontrolar")


func teste_pratica_e_abandono() -> void:
	Relogio.reiniciar(5, 30)
	Vida.novo_jogo()
	var primeiro: float = Vida.praticar("forca", 1.0)
	var depois := 0.0
	for i in 12:
		depois = Vida.praticar("forca", 1.0)
	conferir(primeiro > 0.4 and depois < primeiro * 0.4, "repetir no mesmo dia rende cada vez menos")
	conferir(Vida.praticar("comunicacao", -1.0) < 0.0, "erro desce")
	var forca: float = Vida.atributo("forca")
	for d in 4:
		Relogio.minutos += 1440
		Vida._dia(Relogio.dia())
	igual(Vida.atributo("forca"), forca, "quatro dias parado ainda não cai")
	for d in 5:
		Relogio.minutos += 1440
		Vida._dia(Relogio.dia())
	_perto(Vida.atributo("forca"), forca - 4.0, 0.01, "cinco dias além da carência")
	conferir(Vida.em_queda("forca"), "marca a queda")
	for d in 200:
		Relogio.minutos += 1440
		Vida._dia(Relogio.dia())
	igual(Vida.atributo("forca"), 15.0, "para no piso")


func teste_dormir_e_perder_a_hora() -> void:
	await iniciar_partida()
	Relogio.correndo = false
	Relogio.reiniciar(22, 0)
	Vida.energia = 25.0
	Vida.fome = 70.0
	Vida.estresse = 40.0
	var inicio: int = 1440 + 7 * 60
	await Vida.casa.dormir_com("despertador", 1440 + 330, inicio)
	igual(Relogio.texto_hora(), "05:30", "acordou no despertador")
	conferir(Vida.energia > 90.0, "noite inteira descansa: %.0f" % Vida.energia)
	conferir(Vida.estresse < 30.0, "sono baixa o estresse")
	conferir(Jogo.controle_livre(), "destravou o jogador")
	# Sem despertador, depois de virar a noite: passa da hora e paga por isso.
	Relogio.reiniciar(3, 0)
	Vida.energia = 10.0
	Vida.estresse = 20.0
	var disciplina: float = Vida.atributo("disciplina")
	await Vida.casa.dormir_com("livre", 0, 7 * 60)
	conferir(Relogio.minutos > 7 * 60, "acordou depois do turno")
	conferir(Vida.atributo("disciplina") < disciplina, "perder a hora custa disciplina")
	# Dormiu pouco: soneca adia e custa.
	Relogio.reiniciar(4, 0)
	Vida.energia = 10.0
	Interface.respostas_teste.assign([1, 0])
	await Vida.casa.dormir_com("despertador", 5 * 60, 12 * 60)
	igual(Relogio.texto_hora(), "05:10", "uma soneca de dez minutos")


## Dois dias de uma vez com o jogador livre: apaga uma vez só, não centenas.
func teste_apagar_de_cansaco() -> void:
	await iniciar_partida()
	Relogio.correndo = false
	var sonos := [0]
	var conta := func(_h: float) -> void: sonos[0] += 1
	Eventos.dormiu.connect(conta)
	conferir(Vida._pode_apagar(), "jogador livre em casa")
	Relogio.avancar(2 * 1440)
	var fim: int = Relogio.minutos
	await quadros(30)
	Eventos.dormiu.disconnect(conta)
	igual(sonos[0], 1, "apagões depois do salto")
	igual(Relogio.minutos, fim + 4 * 60, "dormiu quatro horas")
	conferir(Vida.energia > 30.0, "acordou com alguma energia")
	conferir(Jogo.controle_livre(), "destravou")


func teste_sugestao_do_despertador() -> void:
	Relogio.reiniciar(22, 0)
	var s: Dictionary = Vida.casa.sugestao()
	conferir(s.alvo > Relogio.minutos and s.alvo <= 1440 + 8 * 60, "propõe acordar até as 8h do dia seguinte")
	if s.inicio >= 0 and s.inicio < 1440 + 9 * 60:
		igual(int(s.alvo), int(s.inicio) - 90, "1h30 antes do turno")


func teste_casa_pelos_pontos() -> void:
	await iniciar_partida()
	Relogio.correndo = false
	for nome: String in ["cama", "geladeira", "fogao", "chuveiro", "tv", "guarda_roupa", "mesa"]:
		var m: Node3D = Vida.casa.marcador(nome)
		conferir(m != null, "casa tem o ponto " + nome)
		if m:
			var ligado := m.get_children().filter(func(f: Node) -> bool: return f.is_in_group("interativo"))
			igual(ligado.size(), 1, "um interativo em " + nome)
			if ligado.size() == 1:
				conferir(ligado[0].global_position.distance_to(m.global_position) <= 1.5, nome + " ao alcance")
	var fome: float = Vida.fome
	Vida.fome = 40.0
	Interface.respostas_teste.assign([0])
	await Vida.casa.fazer(Vida.casa.abrir_geladeira)
	conferir(Vida.fome > 45.0, "comeu da geladeira")
	igual(Vida.estoque.get("pao", 0), 2, "pão saiu do estoque")
	Interface.respostas_teste.assign([0])
	Vida.fome = 30.0
	await Vida.casa.fazer(Vida.casa.cozinhar)
	conferir(Vida.fome > 50.0, "cozinhou e comeu")
	igual(Vida.estoque.get("cafe", 0), 7, "receita gastou café")
	conferir(not Vida.casa.fazer_receita("frango_legumes"), "sem ingrediente não cozinha")
	conferir(Vida.casa.fazer_receita("arroz_feijao_ovo"), "almoço")
	igual(Vida.estoque.get("marmita", 0), 2, "sobra vira marmita")
	Vida.estresse = 50.0
	Relogio.avancar(7 * 60)
	var antes: float = Vida.estresse
	await Vida.casa.fazer(Vida.casa.tomar_banho)
	conferir(Vida.estresse < antes - 5.0, "banho alivia")
	igual(Vida.minutos_desde_banho(), 0, "banho tomado")
	Interface.respostas_teste.assign([1])
	antes = Vida.estresse
	await Vida.casa.fazer(Vida.casa.ver_tv)
	conferir(Vida.estresse < antes - 5.0, "TV alivia")
	Interface.respostas_teste.assign([0])
	Vida.energia = 20.0
	await Vida.casa.fazer(Vida.casa.deitar)
	conferir(Vida.energia > 40.0, "deitou pela cama")
	conferir(Jogo.controle_livre(), "nada ficou travado")
	conferir(fome > 0.0, "fome inicial válida")


func _tecla(codigo: Key, apertou: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = codigo
	e.keycode = codigo
	e.pressed = apertou
	Input.parse_input_event(e)


func _conferir_pontos(lugar: Node, nomes: Array) -> void:
	for nome: String in nomes:
		var m: Node3D = lugar.marcador(nome)
		conferir(m != null and m.get_children().any(func(f: Node) -> bool: return f.is_in_group("interativo")), "ponto ligado: " + nome)


## Entra na academia de verdade, assina pela recepção e joga o supino com teclas reais no painel.
func teste_academia_pelos_pontos() -> void:
	await iniciar_partida()
	Relogio.correndo = false
	Relogio.reiniciar(10, 0)
	Mundo.entrar_interior("academia")
	await quadros(5)
	_conferir_pontos(Vida.academia, ["recepcao", "supino", "esteira", "agachamento", "saco", "tatame"])
	Interface.respostas_teste.assign([0])
	await Vida.academia.fazer(Vida.academia.recepcao)
	conferir(Vida.academia.pode_treinar(), "assinou na recepção")
	var forca: float = Vida.atributo("forca")
	Vida.academia.fazer(Vida.academia.treinar.bind("supino"))
	await quadros(2)
	var t := _painel_de_treino()
	conferir(t != null, "abriu o minijogo")
	if t == null:
		return
	conferir(not Jogo.controle_livre(), "jogador travado no treino")
	while is_instance_valid(t) and not t.acabou:
		if not t._subindo and absf(t.ponteiro - t.alvo) < t.meia_faixa * 0.5:
			_tecla(KEY_SPACE, true)
			await get_tree().process_frame
			_tecla(KEY_SPACE, false)
		await get_tree().process_frame
	conferir(t.resultado() > 0.6, "teclas chegam ao minijogo: %.2f" % t.resultado())
	conferir(await ate(func() -> bool: return Jogo.controle_livre(), 5.0), "destrava no fim")
	conferir(Vida.atributo("forca") > forca + 0.3, "treino rendeu força")
	igual(Relogio.texto_hora(), "10:25", "25 minutos de treino")
	# Largar no meio não rende nem cobra.
	forca = Vida.atributo("forca")
	Vida.academia.fazer(Vida.academia.treinar.bind("esteira"))
	await quadros(5)
	Interface.fechar_painel()
	conferir(await ate(func() -> bool: return Jogo.controle_livre(), 5.0), "fechar o painel destrava")
	igual(Vida.atributo("forca"), forca, "largar não rende")


func _painel_de_treino() -> Treino:
	for n: Node in Interface.find_children("*", "Control", true, false):
		if n is Treino:
			return n
	return null


func teste_mercado_pelos_pontos() -> void:
	await iniciar_partida()
	Relogio.correndo = false
	Relogio.reiniciar(10, 0)
	Mundo.entrar_interior("mercado")
	await quadros(5)
	_conferir_pontos(Vida.mercado, ["prateleiras", "caixa"])
	Pontos.respostas_teste.assign([{"banana": 2}])
	await Vida.mercado.fazer(Vida.mercado.escolher_compras)
	await Vida.mercado.fazer(Vida.mercado.passar_no_caixa)
	igual(int(Vida.estoque.get("banana", 0)), 12, "bananas em casa")
	Vida.mercado.cesta = {"carne": 1}
	Mundo.sair_interior()
	conferir(Vida.mercado.cesta.is_empty(), "sair sem pagar devolve a cesta")


func teste_mercado() -> void:
	Relogio.reiniciar(10, 0)
	Vida.novo_jogo()
	Vida.mercado.cesta = {"carne": 2, "arroz": 1}
	var total: float = Vida.mercado.total()
	_perto(total, 57.3, 0.01, "soma da cesta")
	conferir(Vida.mercado.comprar(), "pagou")
	_perto(Vida.dinheiro, 350.0 - total, 0.01, "saldo")
	igual(Vida.estoque.carne, 8, "carne em casa")
	igual(Vida.estoque.arroz, 10, "soma com o que havia")
	Vida.dinheiro = 1.0
	Vida.mercado.cesta = {"carne": 1}
	conferir(not Vida.mercado.comprar(), "sem saldo não leva")
	igual(Vida.dinheiro, 1.0, "não cobrou")
	igual(Vida.reais(1234.5), "R$ 1.234,50", "formato de dinheiro")
	Relogio.reiniciar(23, 0)
	conferir(not Vida.mercado.aberto(), "fecha à noite")


func teste_farmacia_pelos_pontos() -> void:
	await iniciar_partida()
	Relogio.correndo = false
	Relogio.reiniciar(10, 0)
	Mundo.entrar_interior("farmacia")
	await quadros(5)
	_conferir_pontos(Vida.farmacia, ["balcao"])
	Vida.dinheiro = 100.0
	Vida.mudar_saude(-30.0)
	Eventos.jogador_ferido.emit(30.0, null)
	var saude: float = Vida.saude
	Interface.respostas_teste.assign([0])
	await Vida.farmacia.fazer(Vida.farmacia.atender)
	igual(Relogio.minutos % 1440, 605, "compra gasta 5 min")
	_perto(Vida.saude, saude + 8.0, 0.3, "curativo no balcão")
	_perto(Vida.dinheiro, 85.1, 0.01, "pagou o curativo")
	Interface.respostas_teste.assign([-1])
	await Vida.farmacia.fazer(Vida.farmacia.atender)
	_perto(Vida.dinheiro, 85.1, 0.01, "sair sem levar não cobra")
	Relogio.reiniciar(23, 0)
	Vida.fadiga = 50.0
	Interface.respostas_teste.assign([1])
	await Vida.farmacia.fazer(Vida.farmacia.atender)
	igual(Interface.respostas_teste.size(), 1, "fechada nem abre a lista")
	igual(Vida.fadiga, 50.0, "fechada não vende")
	Interface.respostas_teste.clear()
	Mundo.sair_interior()


func teste_farmacia() -> void:
	Relogio.reiniciar(10, 0)
	Vida.novo_jogo()
	var f := Vida.farmacia
	var itens: Dictionary = f.regras().itens
	igual(f.regras().ordem.size(), itens.size(), "todo item está na lista")
	conferir(itens.size() in [4, 5], "4 ou 5 itens")
	# Cada item: bloqueado sem necessidade; com ela cobra o preço, faz exatamente o que promete e tem intervalo.
	for id: String in itens:
		Vida.novo_jogo()
		Vida.fadiga = 0.0
		Vida.estresse = 0.0
		Vida.fome = 100.0
		Vida.saude = 100.0
		igual(f.impedimento(id), itens[id].sem_efeito, "sem necessidade: " + id)
		igual(f.comprar(id), {}, "não leva à toa: " + id)
		igual(Vida.dinheiro, 350.0, "não cobra à toa: " + id)
		Vida.fadiga = 50.0
		Vida.estresse = 50.0
		Vida.fome = 50.0
		Vida.saude = 50.0
		f.ferido = true
		var antes := {"saude": 50.0, "fome": 50.0, "estresse": 50.0, "fadiga": 50.0, "energia": Vida.energia}
		conferir(not f.comprar(id).is_empty(), "levou " + id)
		_perto(Vida.dinheiro, 350.0 - itens[id].preco, 0.01, "preço de " + id)
		for n: String in antes:
			_perto(Vida.get(n), antes[n] + itens[id].efeitos.get(n, 0.0), 0.001, "%s depois de %s" % [n, id])
			conferir(absf(itens[id].efeitos.get(n, 0.0)) <= 12.0, "efeito pequeno: " + id)
		f.ferido = true
		conferir(f.impedimento(id).begins_with("Você já usou"), "tem intervalo: " + id)
		Relogio.minutos += int(itens[id].intervalo_horas) * 60
		igual(f.impedimento(id), "", "liberado depois do intervalo: " + id)
		Vida.dinheiro = 1.0
		conferir(f.impedimento(id).begins_with("Seu saldo"), "sem saldo: " + id)
		igual(f.comprar(id), {}, "sem saldo não leva: " + id)
	Vida.novo_jogo()
	Vida.saude = 50.0
	conferir(f.impedimento("curativo") != "", "saúde baixa sem machucado não pede curativo")
	Vida.saude = 98.0
	igual(f.comprar("vitamina"), {"saude": 2.0}, "diz só o que mudou de fato")
	Relogio.reiniciar(6, 59)
	conferir(not f.aberta(), "fechada às 6h59")
	Relogio.reiniciar(7, 0)
	conferir(f.aberta(), "abre às 7h")
	Relogio.reiniciar(22, 0)
	conferir(not f.aberta(), "fecha às 22h")
	# Save: intervalo e machucado voltam; save de antes da farmácia abre sem erro.
	Relogio.reiniciar(10, 0)
	Vida.novo_jogo()
	Vida.fadiga = 50.0
	f.comprar("analgesico")
	f.ferido = true
	var guardado: Dictionary = JSON.parse_string(JSON.stringify(Vida.exportar()))
	Vida.novo_jogo()
	Vida.importar(guardado)
	conferir(f.ferido, "machucado volta do save")
	conferir(f.impedimento("analgesico").begins_with("Você já usou"), "intervalo volta do save")
	guardado.erase("farmacia")
	guardado.saude = 60.0
	Vida.importar(guardado)
	conferir(f.ferido and f._usos.is_empty(), "save antigo com saúde baixa libera o curativo")
	Vida.novo_jogo()


func teste_contas_do_mes() -> void:
	Jogo.estado = Jogo.Estado.JOGANDO
	Relogio.reiniciar(0, 0)
	Vida.novo_jogo()
	igual(Vida.contas.texto_dia(Vida.contas.proximo_salario()), "08/01", "5º dia útil de janeiro (feriado no dia 1º)")
	for d in 40:
		Relogio.minutos += 1440
		Vida.contas._dia(Relogio.dia())
	# Um mês e pouco sem pagar nada: dois salários, aluguel e luz vencidos com multa, luz cortada.
	_perto(Vida.dinheiro, 350.0 + 2.0 * 3250.0, 0.01, "dois salários em 40 dias")
	conferir(Vida.contas.luz_cortada, "luz cortada por falta de pagamento")
	conferir(Vida.contas.conta("aluguel").valor > 1350.0, "multa do aluguel")
	for c: Dictionary in Vida.contas.abertas.duplicate():
		conferir(Vida.contas.pagar(c), "pagou " + c.nome)
	conferir(not Vida.contas.luz_cortada, "luz religada")
	conferir(Vida.contas.abertas.is_empty(), "sem contas abertas")


func teste_academia_plano_e_aula() -> void:
	Jogo.estado = Jogo.Estado.JOGANDO
	Relogio.reiniciar(19, 30) # terça: jiu-jitsu às 20h
	Vida.novo_jogo()
	conferir(Vida.academia.impedimento() != "", "sem plano não treina")
	conferir(Vida.academia.assinar(true), "assinou com luta")
	_perto(Vida.dinheiro, 160.0, 0.01, "pagou o plano")
	igual(Vida.academia.aula_da_vez(), "jiu_jitsu", "terça às 20h é jiu-jitsu")
	Pontos.respostas_teste.assign([0.8, true])
	await Vida.academia.ir_ao_tatame()
	igual(Vida.faixas.jiu_jitsu, 1, "primeira aula dá a branca")
	igual(Vida.academia.aulas.jiu_jitsu, 1, "aula contada")
	conferir(Vida.academia.aula_da_vez() != "jiu_jitsu", "não repete a mesma aula")
	var n := 1
	var viradas := {}
	while Vida.faixas.jiu_jitsu < 5 and n < 100:
		n += 1
		if Vida.academia.registrar_aula("jiu_jitsu", 0.7):
			viradas[int(Vida.faixas.jiu_jitsu)] = n
	print("       aulas até cada faixa com 70%% de desempenho: %s" % viradas)
	igual(Vida.bonus_luta(), 5, "preta vale 5")
	conferir(n >= 30 and n <= 50, "preta em 30 a 50 aulas: %d" % n)
	Vida.fadiga = 95.0
	conferir(Vida.academia.impedimento() != "", "corpo moído não treina")


func teste_faixas_das_duas_artes() -> void:
	var a := Vida.academia
	var nomes := {"judo": ["nenhuma", "branca", "amarela", "laranja", "verde", "roxa", "marrom", "preta"],
		"jiu_jitsu": ["nenhuma", "branca", "azul", "roxa", "marrom", "preta"]}
	var bonus := {"judo": [0.0, 1.0, 1.5, 2.0, 2.5, 3.0, 4.0, 5.0], "jiu_jitsu": [0.0, 1.0, 2.0, 3.0, 4.0, 5.0]}
	var textos := {1.0: "+1", 1.5: "+1,5", 2.0: "+2", 2.5: "+2,5", 3.0: "+3", 4.0: "+4", 5.0: "+5"}
	for arte: String in nomes:
		Vida.novo_jogo()
		igual(Vida.bonus_luta(), 0.0, "sem faixa não há bônus")
		igual(a.regras().faixas[arte].map(func(f: Dictionary) -> String: return f.nome), nomes[arte], "faixas de " + arte)
		igual(a.faixa_maxima(arte), nomes[arte].size() - 1, "última faixa de " + arte)
		var viradas := {}
		var n := 0
		while Vida.faixas[arte] < a.faixa_maxima(arte) and n < 100:
			n += 1
			if not a.registrar_aula(arte, 0.7):
				continue
			var nivel := int(Vida.faixas[arte])
			var nome: String = nomes[arte][nivel]
			var valor: String = textos[bonus[arte][nivel]]
			viradas[nivel] = n
			igual(Vida.bonus_luta(), bonus[arte][nivel], "bônus da %s de %s" % [nome, arte])
			var tela: Control = preload("res://vida/telas/cerimonia.gd").new(arte, nivel)
			conferir(_textos(tela).has("Faixa " + nome) and _textos(tela).has(valor), "cerimônia da %s de %s: %s" % [nome, arte, _textos(tela)])
			tela.free()
			var bloco: Control = preload("res://vida/telas/aulas.gd").bloco_arte(arte)
			conferir(_textos(bloco).has("Faixa %s, %s na luta" % [nome, valor]), "tela de aulas na %s de %s" % [nome, arte])
			bloco.free()
		print("       %s, aulas até cada faixa: %s" % [arte, viradas])
		igual(viradas.keys(), range(1, nomes[arte].size()), "passa por todas as faixas de " + arte)
		igual(a.progresso(arte), 1.0, "preta é o fim do caminho de " + arte)
		conferir(not a.registrar_aula(arte, 1.0), "não passa da preta de " + arte)
	Vida.novo_jogo()
	Vida.faixas = {"judo": 4, "jiu_jitsu": 3}
	igual(Vida.bonus_luta(), 3.0, "vale o melhor bônus, não o maior número de faixa")
	Vida.novo_jogo()


func _textos(no: Node) -> Array[String]:
	var r: Array[String] = []
	if no is Label:
		r.append(no.text)
	for f in no.get_children():
		r.append_array(_textos(f))
	return r


## Save da 0.1: o judô de 5 faixas vira o equivalente no de 7 uma vez só, sem mexer no jiu-jitsu.
func teste_save_antigo_de_judo() -> void:
	var esperado := [0, 1, 3, 5, 6, 7]
	for antiga in 6:
		Vida.novo_jogo()
		var velho: Dictionary = JSON.parse_string(JSON.stringify(Vida.exportar()))
		velho.erase("faixas_judo")
		velho.faixas = {"judo": antiga, "jiu_jitsu": antiga}
		Vida.importar(JSON.parse_string(JSON.stringify(velho)))
		igual(Vida.faixas.judo, esperado[antiga], "judô antigo %d" % antiga)
		igual(Vida.faixas.jiu_jitsu, antiga, "jiu-jitsu não muda")
		Vida.faixas.jiu_jitsu = 0
		igual(Vida.bonus_luta(), float(antiga), "bônus do judô antigo %d continua igual" % antiga)
		for vez in 2:
			Vida.importar(JSON.parse_string(JSON.stringify(Vida.exportar())))
			igual(Vida.faixas.judo, esperado[antiga], "salvar e abrir de novo não converte outra vez")
	Vida.novo_jogo()


## Joga os minijogos de verdade: um jogador atento vai bem, um parado vai mal, e a duração fica na conta.
func teste_minijogos() -> void:
	var r: Dictionary = Vida.academia.regras()
	for grupo: String in ["exercicios", "artes"]:
		for id: String in r[grupo]:
			for atento: bool in [true, false]:
				var t := Treino.new(r[grupo][id], 20.0)
				var fim := [-1.0]
				t.decidido.connect(func(v: Variant) -> void: fim[0] = v)
				var tempo := 0.0
				var reacao := 0.0
				var visto := -1
				while fim[0] < 0.0 and tempo < 90.0:
					t.passo(1.0 / 60.0)
					tempo += 1.0 / 60.0
					if atento and not t.acabou:
						match t.jogo:
							"ritmo":
								if not t._subindo and absf(t.ponteiro - t.alvo) < t.meia_faixa * 0.5:
									t.espaco(true)
							"profundidade":
								t.espaco(t.ponteiro < t.alvo and not t._subindo)
							"controle":
								t.espaco(t.ponteiro + t._velocidade * 0.35 < t.alvo)
							"sequencia":
								reacao = 0.0 if visto != t.feitas else reacao + 1.0 / 60.0
								visto = t.feitas
								if reacao > 0.55:
									t.tecla(t.fila[t.feitas])
				print("       %s %s: %.0f%% em %.0f s" % [id, "atento" if atento else "parado", fim[0] * 100.0, tempo])
				if atento:
					conferir(fim[0] > 0.7, "%s: atento vai bem (%.2f)" % [id, fim[0]])
					conferir(tempo >= 18.0 and tempo <= 42.0, "%s: duração %.0f s" % [id, tempo])
				else:
					conferir(fim[0] < 0.35, "%s: parado vai mal (%.2f)" % [id, fim[0]])
				t.free()


func teste_salvar() -> void:
	Relogio.reiniciar(12, 0)
	Vida.novo_jogo()
	Vida.academia.assinar(true)
	Vida.academia.registrar_aula("judo", 1.0)
	Vida.estoque["banana"] = 5
	Vida.marmitas_na_mochila = 2
	Vida.fadiga = 33.0
	Vida.contas.debito_automatico = true
	Vida.contas._emitir("luz", 100.0, 20)
	var antes := JSON.stringify(Vida.exportar())
	var guardado: Dictionary = JSON.parse_string(antes)
	Vida.novo_jogo()
	Vida.importar(guardado)
	igual(JSON.stringify(Vida.exportar()).replace(".0", ""), antes.replace(".0", ""), "ida e volta do save")
	igual(typeof(Vida.faixas.judo), TYPE_INT, "faixa volta inteira")
	igual(typeof(Vida.estoque.banana), TYPE_INT, "estoque volta inteiro")
	conferir(Vida.contas.pagar(Vida.contas.abertas[0]), "conta importada pode ser paga")


## 14 dias em 12x36 (turnos 7h às 19h em dias alternados) com três rotinas. Relógio isolado dos outros sistemas.
func teste_simular_14_dias() -> void:
	var com := _simular(true, true)
	var sem := _simular(false, true)
	var ruim := _simular(false, false)
	conferir(com.forca > sem.forca + 8.0, "treinar faz diferença na força (%.1f x %.1f)" % [com.forca, sem.forca])
	conferir(sem.forca < 30.0, "sem treino a força cai")
	conferir(com.energia_min > 5.0, "rotina cheia não derruba")
	conferir(com.energia_min < 40.0, "dia cheio cansa")
	conferir(com.fome_min > 15.0, "três refeições bastam")
	conferir(com.estresse_max < 60.0, "vida equilibrada segura o estresse")
	conferir(ruim.estresse_max > com.estresse_max + 15.0, "vida ruim cobra")
	conferir(com.dinheiro > 0.0, "o dinheiro fecha")


func _simular(treina: bool, cuida: bool) -> Dictionary:
	Jogo.estado = Jogo.Estado.JOGANDO
	Relogio.set_block_signals(true)
	Relogio.reiniciar(5, 30)
	Vida.novo_jogo()
	var em_servico: bool = Quartel.em_servico
	var m := {"energia_min": 100.0, "fome_min": 100.0, "estresse_max": 0.0}
	print("       --- %s ---" % ("com treino" if treina else ("sem treino" if cuida else "descuidado: 5 h de sono, lanche e marmita, sem lazer")))
	print("       dia turno energia(acorda/deita) fome min estresse(max/acorda) força resist. defesa R$")
	for d in 14:
		var turno := d % 2 == 0
		var dia := {"acorda": Vida.energia, "fome": 100.0, "estresse": 0.0, "estresse_acorda": Vida.estresse}
		var deitar := 1320 if cuida else 1470
		var acordar := (d + 1) * 1440 + (330 if d % 2 == 1 or not cuida else 480)
		while Relogio.minutos < d * 1440 + deitar:
			var h := Relogio.minutos - d * 1440
			Quartel.em_servico = turno and h >= 420 and h < 1140
			_acoes(h, turno, treina, cuida)
			_um_minuto()
			dia.fome = minf(dia.fome, Vida.fome)
			dia.estresse = maxf(dia.estresse, Vida.estresse)
		dia.deita = Vida.energia
		Vida.dormindo = true
		while Relogio.minutos < acordar:
			_um_minuto()
		Vida.dormindo = false
		m.energia_min = minf(m.energia_min, dia.deita)
		m.fome_min = minf(m.fome_min, dia.fome)
		m.estresse_max = maxf(m.estresse_max, dia.estresse)
		print("       %2d  %s   %3.0f / %3.0f   %3.0f   %3.0f / %3.0f   %.1f  %.1f  %.1f  %.0f" % [d + 1, "sim" if turno else "não", dia.acorda, dia.deita,
			dia.fome, dia.estresse, dia.estresse_acorda, Vida.atributo("forca"), Vida.atributo("resistencia"), Vida.atributo("defesa_pessoal"), Vida.dinheiro])
	Quartel.em_servico = em_servico
	Relogio.set_block_signals(false)
	m.forca = Vida.atributo("forca")
	m.dinheiro = Vida.dinheiro
	return m


func _um_minuto() -> void:
	Relogio.minutos += 1
	Vida._minuto(Relogio.minutos)
	if Relogio.minutos % 1440 == 0:
		Vida._dia(Relogio.dia())
		Vida.contas._dia(Relogio.dia())
		Vida.academia._dia(Relogio.dia())
		for c: Dictionary in Vida.contas.abertas.duplicate():
			Vida.contas.pagar(c)


## Refeições, eventos do turno, treino e lazer de um dia típico, por minuto do dia.
func _acoes(h: int, turno: bool, treina: bool, cuida: bool) -> void:
	var r: Dictionary = Vida.academia.regras()
	if cuida:
		match h:
			345:
				if turno:
					_refeicao("cafe_da_manha", 5.0)
			490:
				if not turno:
					_refeicao("cafe_da_manha", 5.0)
			750: _refeicao("rancho" if turno else "arroz_feijao_carne", 0.0 if turno else 14.0)
			1200: _refeicao("macarronada", 12.0)
			1230: _banho()
			1290: Vida.mudar_estresse(maxf(10.0 - Vida.estresse, -7.0) if Vida.estresse > 10.0 else 0.0)
	elif h == 800:
		_refeicao("lanche_rua", 22.0)
	elif h == 1300:
		_refeicao("marmita", 8.0)
	# Turno típico: seis acontecimentos, dois deles tensos.
	if turno and h in [500, 590, 700, 840, 960, 1080]:
		Vida.mudar_estresse(6.0 if h in [700, 960] else 2.0)
	if treina and not turno:
		if h == 540 and not Vida.academia.tem_plano() and Vida.dinheiro > 190.0:
			Vida.academia.assinar(true)
		if Vida.academia.tem_plano():
			match h:
				600: Vida.academia.aplicar_treino(r.exercicios.supino, 0.7)
				630: Vida.academia.aplicar_treino(r.exercicios.agachamento, 0.7)
				660: Vida.academia.aplicar_treino(r.exercicios.esteira, 0.7)
				1205: Vida.academia.registrar_aula("judo", 0.7)


func _refeicao(id: String, custo: float) -> void:
	Vida.comer(id, false)
	Vida.receber(-custo, "Comida")


func _banho() -> void:
	Vida.mudar_estresse(-7.0)
	Vida.mudar_energia(3.0)
	Vida.tomou_banho()
