extends Node
## Uso: ferramentas/jogo.sh testar <area>  → roda testes/teste_<area>.gd (métodos teste_*, podem usar await).
## O arquivo de teste estende res://testes/caso.gd.


func _ready() -> void:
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
			var c: Node = s.new()
			add_child(c)
			await c.call(m.name)
			falhas += int(not c.erros.is_empty())
			print(("ok     " if c.erros.is_empty() else "FALHOU ") + area + "." + m.name)
			for e in c.erros:
				print("       - " + e)
			c.queue_free()
			await get_tree().process_frame
	print("RESULTADO: %d testes, %d falhas" % [total, falhas])
	get_tree().quit(1 if falhas > 0 or total == 0 else 0)
