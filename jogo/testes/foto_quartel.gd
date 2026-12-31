extends Node
## Percorre o batalhão numa partida real e grava uma foto por etapa em D:/pmsp/capturas/quartel/.
## jogo.py foto saida.png codigo=res://testes/foto_quartel.gd partida=1

const PASTA := "D:/pmsp/capturas/quartel/"


func preparar(_raiz: Node) -> void:
	DirAccess.make_dir_recursive_absolute(PASTA)
	Relogio.correndo = false
	Mundo.sair_interior()
	Relogio.avancar(400 - Relogio.minutos)
	Mundo.entrar_interior("batalhao")
	await _foto("chegada", 60)
	await _menu("escala")
	await _menu("vestiario")
	await _menu("armaria", 0)
	await _menu("prelecao", 0)
	await _menu("saida_patio")
	await _foto("patio", 90)
	if Quartel.viatura:
		Quartel.viatura.entrar(Jogo.jogador, Quartel.assento_do_jogador())
		await _foto("embarcado", 60)
		Quartel.fazer(Quartel.patrulha.menu)
		await _foto("equipe", 30)
		Interface._escolha.responder(6)
		await _foto("volta", 30)
	await _painel("calendario", Quartel.Calendario.new())
	await _painel("caderneta", Quartel.batalhao.criar_caderneta())
	Relogio.avancar(300)
	Quartel.encerrar_servico()
	await _painel("resumo", Quartel.batalhao.Estilo.texto(Quartel.batalhao.texto_do_resumo(Quartel.ultimo_resumo), "", true))


## Usa um ponto, fotografa o que abriu e, se pedido, aceita a opção.
func _menu(ponto: String, aceitar: int = -1) -> void:
	for f: Node in Jogo.principal.interior.get_child(-1).get_node("Pontos/" + ponto).get_children():
		if f.is_in_group("interativo"):
			Jogo.jogador.global_position = f.global_position + Vector3(0, 0.1, 0.8)
			f.interagir(Jogo.jogador)
			break
	await _foto(ponto, 70)
	for i in 3:
		if not Quartel._ocupado:
			break
		if Interface._escolha.ativa:
			var ultima: int = Interface._escolha._linhas.get_child_count() - 1
			Interface._escolha.responder(aceitar if aceitar >= 0 else ultima)
		await get_tree().create_timer(1.0).timeout


func _foto(nome: String, quadros: int) -> void:
	for i in quadros:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(PASTA + nome + ".png")


func _painel(nome: String, conteudo: Control) -> void:
	var f: Control = Interface.folha(nome, "", 940.0, 860.0)
	f.corpo.add_child(conteudo)
	Interface.abrir_painel(f)
	await _foto(nome, 30)
	Interface.fechar_painel()
	await get_tree().process_frame
