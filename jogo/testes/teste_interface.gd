extends "res://testes/caso.gd"


func _opcoes(n: int) -> Array:
	var l := []
	for i in n:
		l.append({"texto": "Opção %d" % (i + 1)})
	return l


func _tecla(codigo: Key) -> void:
	for p in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = codigo
		e.keycode = codigo
		e.pressed = p
		Input.parse_input_event(e)
		await get_tree().process_frame


func teste_respostas_automaticas() -> void:
	Interface.respostas_teste = [2, 0]
	igual(await Interface.escolher("t", "", _opcoes(3)), 2, "fila")
	igual(await Interface.escolher("t", "", _opcoes(3)), 0, "fila 2")
	Interface.responder_teste = func(_t: String, _x: String, o: Array) -> int: return o.size() - 1
	igual(await Interface.escolher("t", "", _opcoes(4)), 3, "por função")
	Interface.responder_teste = Callable()


func teste_escolha_por_tecla_e_cancelar() -> void:
	await iniciar_partida()
	var r := [-9]
	var perguntar := func(op: Array, seg: float, canc: bool): r[0] = await Interface.escolher("Pergunta", "Texto", op, seg, canc)
	var op := _opcoes(3)
	op[0].bloqueada = "Motivo"
	perguntar.call(op, 0.0, false)
	conferir(not Jogo.controle_livre(), "trava o jogador")
	await get_tree().create_timer(0.3).timeout
	await _tecla(KEY_1)
	igual(r[0], -9, "bloqueada não responde")
	await _tecla(KEY_3)
	igual(r[0], 2, "tecla 3")
	conferir(Jogo.controle_livre(), "destrava")
	perguntar.call(op, 0.4, false)
	await get_tree().create_timer(0.7).timeout
	igual(r[0], -1, "tempo esgotado")
	r[0] = -9
	perguntar.call(op, 0.0, false)
	Interface.cancelar_escolha()
	igual(r[0], -1, "cancelar_escolha")
	# duas perguntas ao mesmo tempo: a segunda espera a primeira
	var ordem := []
	var f := func(nome: String): ordem.append([nome, await Interface.escolher(nome, "", _opcoes(2))])
	f.call("a")
	f.call("b")
	await get_tree().create_timer(0.3).timeout
	await _tecla(KEY_1)
	await get_tree().create_timer(0.3).timeout
	await _tecla(KEY_2)
	igual(ordem, [["a", 0], ["b", 1]], "fila de perguntas")


func teste_esc_pausa_e_volta() -> void:
	await iniciar_partida()
	await _tecla(KEY_ESCAPE)
	igual(Jogo.estado, Jogo.Estado.PAUSADO, "Esc pausa")
	conferir(get_tree().paused, "árvore parada")
	conferir(Interface.painel_aberto(), "pausa conta como tela aberta")
	Interface._tela._opcoes()
	await _tecla(KEY_ESCAPE)
	igual(Jogo.estado, Jogo.Estado.PAUSADO, "Esc volta uma página antes de despausar")
	await _tecla(KEY_ESCAPE)
	igual(Jogo.estado, Jogo.Estado.JOGANDO, "Esc despausa")
	conferir(not get_tree().paused and Jogo.controle_livre(), "jogo solto")


func teste_atalhos_um_painel_por_vez() -> void:
	await iniciar_partida()
	await _tecla(KEY_M)
	igual(Interface._painel_id, "mapa", "M abre o mapa")
	conferir(not Jogo.controle_livre(), "mapa trava")
	await _tecla(KEY_TAB)
	igual(Interface._painel_id, "ficha", "Tab troca para a ficha")
	await _tecla(KEY_T)
	igual(Interface._painel_id, "celular", "T troca para o celular")
	await _tecla(KEY_T)
	conferir(not Interface.painel_aberto() and Jogo.controle_livre(), "T de novo guarda")
	var alheio := Control.new()
	Interface.abrir_painel(alheio)
	await _tecla(KEY_M)
	conferir(is_instance_valid(alheio) and Interface._painel == alheio, "atalho não derruba painel de outro sistema")
	await _tecla(KEY_ESCAPE)
	conferir(not Interface.painel_aberto(), "Esc fecha painel")


func teste_celular_e_ficha_abrem_tudo_que_foi_registrado() -> void:
	await iniciar_partida()
	Interface.abrir_proprio("celular")
	for id: String in Interface.apps():
		Interface._painel._abrir(id)
		await quadros(2)
	Interface.abrir_proprio("ficha")
	for id: String in Interface.abas_ficha():
		Interface._painel._mostrar(id)
		await quadros(2)
	Interface.fechar_painel()


func teste_salvar_bloqueado_e_vagas() -> void:
	await iniciar_partida()
	igual(Interface.motivo_sem_salvar(), "", "livre")
	Interface.registrar_bloqueio_salvar("teste", func() -> String: return "Motivo de teste.")
	Interface.pausar()
	conferir(Interface._tela.find_child("salvar", true, false).disabled, "botão salvar desligado")
	Interface.despausar()
	Interface.registrar_bloqueio_salvar("teste", func() -> String: return "")
	Jogo.travar("luta")
	Interface.pausar()
	conferir(Interface._tela.find_child("salvar", true, false).disabled, "não salva com o jogador preso por outro sistema")
	Interface.despausar()
	Jogo.destravar("luta")
	Relogio.avancar(60)
	var minutos: int = Relogio.minutos
	Interface.pausar()
	Interface._tela._gravar(2)
	Interface.despausar()
	igual(Interface.vaga_mais_nova(), 2, "vaga mais nova")
	Relogio.avancar(300)
	await Interface.carregar_vaga(2)
	conferir(absi(Relogio.minutos - minutos) <= 2, "voltou no relógio salvo")
	igual(Jogo.estado, Jogo.Estado.JOGANDO, "jogando")
	DirAccess.remove_absolute(Salvamento.caminho(2))


func teste_opcoes_gravam() -> void:
	Interface.definir_opcao("sensibilidade", 1.7)
	Interface.definir_opcao("vol_radio", 0.3)
	conferir(absf(AudioServer.get_bus_volume_linear(AudioServer.get_bus_index("Radio")) - 0.3) < 0.01, "volume do rádio aplicado")
	var outra := Interface.Preferencias.new()
	outra.ler()
	igual(outra.valores.sensibilidade, 1.7, "gravou")
	Interface.definir_opcao("tempo", 0)
	igual(Relogio.escala, 15.0, "duração do dia")
	Interface.definir_opcao("tempo", 1)
	for q in [0, 2, 1]:
		Interface.definir_opcao("qualidade", q)


func teste_avisos_em_fila_sem_repetir() -> void:
	await iniciar_partida()
	Interface._hud.limpar()
	for i in 6:
		Interface.notificar("Aviso %d" % i)
		Interface.notificar("Aviso %d" % i)
	await quadros(3)
	igual(Interface._hud.avisos_visiveis(), 4, "no máximo 4 na tela")
	igual(Interface._hud._fila.size(), 2, "dois esperando")


func teste_aviso_por_cima_da_folha_larga() -> void:
	await iniciar_partida()
	Interface._hud.limpar()
	for i in 3:
		Interface.notificar("Aviso %d" % i)
	await quadros(3)
	Interface.abrir_painel(Interface.folha("Larga", "", 1700.0, 900.0))
	Interface.notificar("O BO voltou para correção")
	await quadros(3)
	var avisos: Control = Interface._hud._avisos
	conferir(avisos.is_visible_in_tree(), "aviso visível com a folha aberta")
	conferir(avisos.get_parent().get_index() > Interface._camada_painel.get_index(), "camada acima da folha")
	igual(avisos.get_children().filter(func(p: Control) -> bool: return p.visible).size(), 1, "um por vez com folha aberta")
	conferir(await ate(func() -> bool: return Interface._hud._fila.is_empty() and avisos.get_child_count() == 1 \
		and avisos.get_child(0).get_meta("texto") == "O BO voltou para correção", 20.0), "os que esperavam aparecem depois")
	Interface.pausar()
	await quadros(3)
	conferir(not avisos.visible, "some no menu de pausa")
	Interface.despausar()
	Interface.fechar_painel()


func teste_fim_de_jogo_e_menu() -> void:
	await iniciar_partida()
	var r := [-9]
	var f := func(): r[0] = await Interface.escolher("a", "", _opcoes(2))
	f.call()
	Jogo.terminar("Motivo.")
	await quadros(3)
	igual(r[0], -1, "pergunta aberta devolve -1 no fim de jogo")
	conferir(Interface._tela != null, "tela de fim")
	igual(await Interface.escolher("a", "", _opcoes(2)), -1, "não pergunta depois do fim")
	await Interface.sair_para_menu()
	igual(Jogo.estado, Jogo.Estado.MENU, "menu")
	Interface._tela._novo()
	Interface._tela._digitou("jô 9 silva")
	igual(Interface._tela._nome.text, "JÔ  SILVA", "só letras, em maiúsculas")
	Interface._tela._nome.text = "LIMA"
	await Interface.comecar_jogo("LIMA")
	igual(Jogo.nome_guerra, "LIMA", "nome")
	conferir(Interface._tela == null and Jogo.estado == Jogo.Estado.JOGANDO, "partida")


## Partida na rua, a pé, parado e com o relógio parado, longe da calçada do batalhão.
func _na_rua(onde: Vector3) -> void:
	await iniciar_partida()
	Relogio.correndo = false
	Mundo.sair_interior()
	Jogo.jogador.teleportar(Transform3D(Basis.IDENTITY, onde))
	await quadros(3)


func teste_barras_sempre_visiveis() -> void:
	await iniciar_partida()
	Relogio.correndo = false
	var b: Control = Interface._hud._barras
	Vida.energia = 90.0
	Vida.fome = 80.0
	Vida.estresse = 10.0
	Vida.saude = 100.0
	await quadros(2)
	conferir(b.is_visible_in_tree(), "à vista mesmo com tudo bem")
	igual(b.estado.keys(), ["fome", "energia", "estresse", "saude"], "as quatro")
	igual(b.estado.fome, {"valor": 80, "texto": "Alimentação", "nivel": 0}, "alimentado")
	Vida.fome = 5.0
	Vida.estresse = 70.0
	Vida.saude = 30.0
	await quadros(2)
	igual(b.estado.fome, {"valor": 5, "texto": "Faminto", "nivel": 2}, "faminto")
	igual(b.estado.estresse.nivel, 1, "estressado é aviso")
	igual(b.estado.saude.nivel, 2, "saúde baixa")
	igual(b.estado.energia.nivel, 0, "energia continua bem")
	# Barra pequena em vermelho; no estresse é o contrário, vermelho é a barra grande.
	for caso: Array in [["fome", 20.0, 80.0], ["energia", 15.0, 80.0], ["saude", 30.0, 90.0], ["estresse", 70.0, 10.0]]:
		Vida.set(caso[0], caso[1])
		await quadros(2)
		igual(b.cor_da_barra(caso[0]), b.COR_RUIM, caso[0] + " ruim em vermelho")
		Vida.set(caso[0], caso[2])
		await quadros(2)
		igual(b.cor_da_barra(caso[0]), b.COR_BEM, caso[0] + " bem sem vermelho")


func teste_canto_esquerdo_empilha_sem_cobrir_minimapa() -> void:
	await iniciar_partida()
	var outro := Control.new()
	outro.custom_minimum_size = Vector2(300, 120)
	Interface.registrar_hud("teste", outro, "inf_esq")
	await quadros(3)
	var mapa: Control = Interface._hud._minimapa
	conferir(not outro.get_global_rect().intersects(mapa.get_global_rect()), "painel de operação não cobre o minimapa")
	conferir(outro.get_global_rect().end.y <= mapa.get_global_rect().position.y, "painel fica em cima")
	var tela := mapa.get_viewport_rect()
	conferir(tela.encloses(mapa.get_global_rect()) and tela.encloses(Interface._hud._barras.get_global_rect()), "cabe na tela")
	Jogo.travar("teste") # sem a dica de tecla do que estiver por perto
	for quem: String in ["", "Cb Moreira"]:
		Interface.legenda(quem, "Fala muito comprida de quem não para de falar. ".repeat(8), 30.0)
	await quadros(3)
	conferir(not Interface._hud._legendas.get_global_rect().intersects(mapa.get_global_rect()), "fala comprida não cobre o minimapa")
	conferir(Interface._hud._legendas.get_global_rect().end.x <= 1435.0, "nem a faixa do rádio")
	conferir(absf(tela.size.y - Interface.altura_das_falas() - Interface._hud._legendas.get_global_rect().position.y) < 2.0, "altura_das_falas bate com a tela")
	Interface.remover_hud("teste")
	Interface._hud.limpar()
	Interface.mostrar_dica("")
	await quadros(3)
	igual(Interface.altura_das_falas(), 0.0, "sem falas")
	Jogo.destravar("teste")


func teste_marca_e_objetivo_juntos() -> void:
	await _na_rua(Vector3(-60, 0.15, 11))
	Interface.definir_objetivo("Atender furto", Vector3(120, 0, 60))
	Interface.marcar("Bar do Tonhão", Vector3(60, 0.15, 128))
	await quadros(40)
	var h: Control = Interface._hud
	var m: Control = h._minimapa
	igual(h._objetivo.texto, "Atender furto", "objetivo continua")
	igual(h._marca.texto, "Bar do Tonhão", "marca aparece junto")
	conferir(h._objetivo.is_visible_in_tree() and h._marca.is_visible_in_tree(), "as duas tiras à vista")
	conferir(h._marca._distancia.text.begins_with("Sua marca, ") and h._marca._distancia.text.ends_with(" m"), "distância da marca")
	conferir(m._marca.visible and m._objetivo.visible, "os dois sinais no minimapa")
	var area := Rect2(Vector2.ZERO, m.TAMANHO)
	conferir(not area.has_point(m.na_tela(Interface.marca.pos)), "marca está fora do recorte")
	conferir(area.has_point(m._marca.position) and area.has_point(m._objetivo.position), "sinais presos na beirada")
	conferir(m.caminho.size() > 2 and m.caminho[-1].distance_to(Vector2(60, 128)) < 0.5, "caminho a pé vai até a marca")
	Interface.marcar("", null)
	await quadros(40)
	conferir(not h._marca.visible and not m._marca.visible, "marca some")
	conferir(m.caminho.size() > 2 and m.caminho[-1].distance_to(Vector2(120, 60)) < 0.5, "sem marca, caminho até o objetivo")
	Interface.definir_objetivo("")
	await quadros(40)
	conferir(m.caminho.is_empty(), "sem destino, sem caminho")


func teste_minimapa_barato_e_gira() -> void:
	await _na_rua(Vector3(-60, 0.15, 11))
	Interface.marcar("Bar do Tonhão", Vector3(60, 0.15, 128))
	await quadros(40)
	var m: Control = Interface._hud._minimapa
	var antes: int = m.recalculos
	await quadros(120)
	igual(m.recalculos, antes, "parado não recalcula")
	for i in 60:
		Jogo.jogador.teleportar(Transform3D(Basis.IDENTITY, Vector3(-60 + i, 0.15, 11)))
		await quadros(1)
	conferir(m.recalculos > antes and m.recalculos - antes <= 4, "andando, poucas vezes por segundo (%d)" % (m.recalculos - antes))
	var cam := Camera3D.new()
	add_child(cam)
	cam.global_position = Vector3(0, 5, 0)
	cam.make_current()
	for olhar: Vector3 in [Vector3.FORWARD, Vector3.RIGHT, Vector3.BACK]:
		cam.look_at(cam.global_position + olhar)
		await quadros(3)
		var d: Vector2 = m.na_tela(Jogo.jogador.global_position + olhar * 30.0) - m.CENTRO
		conferir(absf(d.x) < 1.0 and d.y < -20.0, "o que está à frente da câmera fica para cima (%s)" % olhar)


func teste_minimapa_dirigindo_e_viatura() -> void:
	await _na_rua(Vector3(-60, 0.15, 11))
	var m: Control = Interface._hud._minimapa
	var v: Node3D = Veiculos.criar("hatch", Transform3D(Basis.looking_at(Vector3.RIGHT), Vector3(-60, 0.1, 4)))
	await quadros(5)
	conferir(v.entrar(Jogo.jogador, "motorista"), "entrou no carro")
	Interface.marcar("Bar do Tonhão", Vector3(60, 0.15, 128))
	await quadros(60)
	conferir(m.caminho.size() > 2, "caminho pelas ruas")
	igual(m._calculado[0], true, "rota de veículo")
	conferir(m.caminho[-1].distance_to(Vector2(60, 128)) < 0.5, "termina na marca")
	conferir(absf(m._escala - m.PIXELS_DIRIGINDO) < 0.1, "de carro mostra mais longe")
	v.sair(Jogo.jogador)
	Quartel.patrulha.viatura = v
	await quadros(3)
	conferir(m._viatura.visible, "viatura no minimapa com o jogador a pé")
	Quartel.patrulha.viatura = null


func teste_chegar_apaga_a_marca() -> void:
	await _na_rua(Vector3(-60, 0.15, 11))
	# Meio de um quarteirão: não dá para pisar lá, mas a calçada mais perto conta.
	Interface.marcar("Meio do quarteirão", Vector3(60, 0, 60))
	var calcada: Vector3 = Interface.marca.chegada
	await quadros(5)
	conferir(not Interface.marca.is_empty(), "longe, continua")
	Jogo.jogador.teleportar(Transform3D(Basis.IDENTITY, calcada))
	await quadros(3)
	conferir(Interface.marca.is_empty(), "chegou, sumiu")
	igual(Interface.ultimo_aviso, "Você chegou: Meio do quarteirão", "avisa")


func _clicar_no_mapa(x: float, z: float) -> void:
	var tela: Control = Interface._painel
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = true
	e.position = tela._p(x, z)
	tela._mapa.gui_input.emit(e)


func teste_clicar_no_mapa_marca() -> void:
	await _na_rua(Vector3(-60, 0.15, 11))
	Interface.definir_objetivo("Atender furto", Vector3(120, 0, 60))
	Interface.abrir_proprio("mapa")
	await quadros(3)
	_clicar_no_mapa(120.0, -60.0)
	conferir(not Interface.marca.is_empty() and Interface.marca.pos.distance_to(Vector3(120, 0, -60)) < 1.0, "ponto qualquer")
	conferir(Interface.marca.get("nome", "").begins_with("Rua Itapuã"), "nome da rua: %s" % Interface.marca.get("nome", ""))
	conferir(Interface._painel._marcado.visible, "o guia mostra a marca")
	_clicar_no_mapa(60.0, 138.0)
	igual(Interface.marca.get("nome", ""), "Bar do Tonhão", "clique no prédio vale a porta")
	_clicar_no_mapa(60.0, 128.0)
	conferir(Interface.marca.is_empty(), "clicar na marca apaga")
	_clicar_no_mapa(-300.0, 0.0)
	conferir(Interface.marca.is_empty(), "fora do mapa não marca")
	_clicar_no_mapa(-180.0, 60.0)
	Interface.fechar_painel()
	await quadros(3)
	conferir(Interface._hud._marca.is_visible_in_tree() and Interface._hud._objetivo.is_visible_in_tree(), "de volta à rua, objetivo e marca")


## Patrulha na calçada, sem rádio nem sorteio da rua atrapalhando.
func _em_patrulha(onde: Vector3) -> void:
	await _na_rua(onde)
	Relogio.avancar(120)
	Quartel.iniciar_servico()
	Quartel.turno_atual.fim = Relogio.minutos + 1400
	Ocorrencias.adiar_radio(1 << 30)
	Ocorrencias.rua._proximo = 1 << 40
	await quadros(40)


func teste_ponto_de_quem_chama_a_policia() -> void:
	await _em_patrulha(Mundo.calcada_perto(Vector3(-60, 0, -60)))
	var m: Control = Interface._hud._minimapa
	var rua: Node = Ocorrencias.rua
	conferir(not m._chamado.visible, "ninguém chamando, sem ponto")
	conferir(rua.forcar("denuncia"), "denúncia começou")
	await quadros(3)
	var n: Node3D = rua.atual().npc
	conferir(m._chamado.visible, "ponto aparece")
	conferir(m._chamado.position.distance_to(m.na_borda(m.na_tela(n.global_position))) < 3.0, "no lugar de quem chama")
	var menor := INF
	var maior := 0.0
	for i in 120:
		await quadros(1)
		if m._chamado.visible:
			menor = minf(menor, m._chamado.scale.x)
			maior = maxf(maior, m._chamado.scale.x)
	conferir(maior - menor > 0.3, "pulsa")
	# Longe, mas ainda dentro do alcance da denúncia: preso à beirada do recorte.
	n.global_position = Jogo.jogador.global_position + Vector3(0, 0, 90)
	await get_tree().process_frame
	await get_tree().process_frame
	conferir(m._chamado.visible and not Rect2(Vector2.ZERO, m.TAMANHO).grow(-14.0).has_point(m.na_tela(n.global_position)), "quem chama está fora do recorte")
	conferir(Rect2(Vector2.ZERO, m.TAMANHO).has_point(m._chamado.position), "ponto na beirada")
	Interface.responder_teste = func(_t: String, _x: String, ops: Array) -> int: return ops.size() - 1
	rua.conversar()
	igual(rua.atual().get("fase", ""), "conversa", "foi atendido")
	await get_tree().process_frame
	await get_tree().process_frame
	conferir(not m._chamado.visible, "atendido, some")
	conferir(await ate(func() -> bool: return rua.atual().is_empty(), 5.0), "conversa acaba")
	Interface.responder_teste = Callable()
	await quadros(30)
	conferir(rua.forcar("denuncia"), "segunda denúncia")
	await quadros(3)
	conferir(m._chamado.visible, "ponto de novo")
	rua.atual().npc.desistiu.emit()
	await quadros(3)
	conferir(not m._chamado.visible, "desistiu, some")
	rua.set_process(false)
	for tipo: String in ["flagrante", "roubado_parado", "camera"]:
		rua._ev = rua._novo_evento(tipo)
		await quadros(2)
		conferir(not m._chamado.visible, tipo + ": o jogador descobre sozinho")
	rua._ev = {}
	rua.set_process(true)


func teste_medidor_de_velocidade_e_tanque() -> void:
	await _na_rua(Vector3(-60, 0.15, 11))
	var m: Control = Interface._hud._medidor
	conferir(not m.visible, "a pé não aparece")
	var minimapa_y: float = Interface._hud._minimapa.global_position.y
	var carro: Node3D = Veiculos.criar("hatch", Transform3D(Basis.looking_at(Vector3.RIGHT), Vector3(-60, 0.1, 4)))
	await quadros(3)
	carro.entrar(Jogo.jogador, "motorista")
	await quadros(15)
	conferir(m.is_visible_in_tree(), "no carro aparece")
	igual(m.tanque, -1, "carro comum não mostra tanque")
	igual(Interface._hud._minimapa.global_position.y, minimapa_y, "o minimapa não sai do lugar")
	carro.linear_velocity = Vector3.RIGHT * 10.0
	conferir(await ate(func() -> bool: return m.kmh > 15, 2.0), "mostra a velocidade")
	carro.sair(Jogo.jogador)
	Veiculos.remover(carro)
	await quadros(15)
	conferir(not m.visible, "desceu, some")
	var v: Node3D = Veiculos.criar("viatura_sw4", Transform3D(Basis.looking_at(Vector3.RIGHT), Vector3(-60, 0.1, 4)))
	await quadros(3)
	v.combustivel = 0.5
	v.entrar(Jogo.jogador, "passageiro")
	await quadros(15)
	igual([m.tanque, m.reserva], [50, false], "viatura com meio tanque")
	v.combustivel = 0.1
	await quadros(15)
	igual([m.tanque, m.reserva], [10, true], "na reserva")


func teste_lugares_novos_no_guia() -> void:
	await _na_rua(Vector3(-60, 0.15, 11))
	Interface.abrir_proprio("mapa")
	await quadros(4)
	var tela: Control = Interface._painel
	var lugares: Dictionary = Dados.mapa().lugares
	for id: String in lugares:
		conferir(tela.find_child(id, true, false) != null, id + " na lista")
		_clicar_no_mapa((lugares[id].terreno.x[0] + lugares[id].terreno.x[1]) / 2.0, (lugares[id].terreno.z[0] + lugares[id].terreno.z[1]) / 2.0)
		if id != "praca":
			igual(Interface.marca.get("nome", ""), lugares[id].nome, "clicar em " + id)
		Interface.marcar("", null)
	Interface.definir_objetivo("Atender furto em comércio na Avenida Nove de Julho Nova, altura do número 200", Vector3(120, 0, 60))
	for escala: float in Interface.Preferencias.TEXTOS:
		get_window().content_scale_factor = escala
		Interface.abrir_proprio("mapa")
		_clicar_no_mapa(-60.0, -170.0)
		await quadros(4)
		tela = Interface._painel
		var ultimo: Control = tela.find_child(lugares.keys()[-1], true, false)
		var rolagem: Control = ultimo.get_parent().get_parent()
		conferir(rolagem.get_global_rect().grow(1.0).encloses(ultimo.get_global_rect()), "a lista inteira cabe com o texto em %.2f" % escala)
		conferir(get_window().get_visible_rect().encloses(tela._folha.get_global_rect()), "a folha cabe na tela em %.2f" % escala)
		var nomes: Dictionary = tela._rotulos()
		for id: String in nomes:
			for outro: String in nomes:
				if id == outro:
					continue
				var t: Dictionary = lugares[outro].terreno
				conferir(not nomes[id].caixa.intersects(nomes[outro].caixa), "nomes de %s e %s não se cobrem em %.2f" % [id, outro, escala])
				conferir(outro == "praca" or not nomes[id].caixa.intersects(tela._ret(t.x, t.z)), "nome de %s fora de %s em %.2f" % [id, outro, escala])
	get_window().content_scale_factor = 1.0
