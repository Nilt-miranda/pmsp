extends Node
## Uso: ferramentas/jogo.py testar <area>  → roda testes/teste_<area>.gd (métodos teste_*, podem usar await).
## O arquivo de teste estende res://testes/caso.gd. Erro no console durante o teste também reprova;
## se o teste provoca um erro de propósito, ele declara com `espera_erro("trecho do texto")`.


class Vigia extends Logger:
	var erros: Array[String] = []
	var _trava := Mutex.new()

	func _log_error(_funcao: String, arquivo: String, linha: int, codigo: String, razao: String,
			_editor: bool, tipo: int, pilhas: Array[ScriptBacktrace]) -> void:
		if tipo == ERROR_TYPE_WARNING:
			return
		var onde := "%s:%d" % [arquivo, linha]
		for p in pilhas:
			if p.get_frame_count() > 0:
				onde = "%s:%d" % [p.get_frame_file(0), p.get_frame_line(0)]
				break
		_trava.lock()
		erros.append("%s (%s)" % [razao if razao != "" else codigo, onde])
		_trava.unlock()

	func recolher() -> Array[String]:
		_trava.lock()
		var r := erros.duplicate()
		erros.clear()
		_trava.unlock()
		return r


func _ready() -> void:
	var vigia := Vigia.new()
	OS.add_logger(vigia)
	var falhas := 0
	var total := 0
	seed(12345)
	for area in OS.get_cmdline_user_args():
		if area.begins_with("--"):
			continue
		var s: GDScript = load("res://testes/teste_%s.gd" % area)
		if s == null or not s.can_instantiate():
			print("FALHOU carregar teste_%s.gd" % area)
			falhas += 1
			continue
		for m in s.get_script_method_list():
			if not m.name.begins_with("teste_"):
				continue
			total += 1
			vigia.recolher()
			var c: Node = s.new()
			add_child(c)
			await _rodar(c, m.name)
			_somar_erros_do_console(c, vigia.recolher())
			falhas += int(not c.erros.is_empty())
			print(("ok     " if c.erros.is_empty() else "FALHOU ") + area + "." + m.name)
			for e in c.erros:
				print("       - " + e)
			await _limpar(c)
	print("RESULTADO: %d testes, %d falhas" % [total, falhas])
	OS.remove_logger(vigia)
	await Audio.encerrar()
	get_tree().quit(1 if falhas > 0 or total == 0 else 0)


## Um await que nunca volta reprova o teste em vez de prender a fila.
func _rodar(c: Node, metodo: String) -> void:
	var estado := {"fim": false}
	var tarefa := func() -> void:
		await c.call(metodo)
		estado.fim = true
	tarefa.call()
	var limite := Time.get_ticks_msec() + int(c.limite_segundos * 1000.0)
	while not estado.fim:
		if Time.get_ticks_msec() > limite:
			c.erros.append("não terminou em %d s (await preso?)" % int(c.limite_segundos))
			return
		await get_tree().process_frame


func _somar_erros_do_console(c: Node, erros: Array[String]) -> void:
	var contagem := {}
	for e in erros:
		if not c.erros_esperados.any(func(t: String) -> bool: return e.contains(t)):
			contagem[e] = contagem.get(e, 0) + 1
	for e in contagem:
		c.erros.append("console: %s%s" % [e, " ×%d" % contagem[e] if contagem[e] > 1 else ""])


## Cada teste começa sem partida, sem pausa e sem respostas sobrando do anterior.
func _limpar(c: Node) -> void:
	get_tree().paused = false
	Relogio.correndo = false
	Relogio.acelerador = 1.0
	Interface.respostas_teste.clear()
	Interface.responder_teste = Callable()
	Copom.automatico = false
	Carreira.automatico = false
	Interface.fechar_painel()
	Jogo.estado = Jogo.Estado.MENU
	Jogo.jogador = null
	c.queue_free()
	await get_tree().process_frame
	Jogo.principal = null
