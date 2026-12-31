extends RefCounted
## Lista de teclas, lida do InputMap (muda sozinha se o projeto mudar).

const Estilo := preload("res://interface/estilo.gd")
const GRUPOS := {
	"A pé": [["mover_frente mover_esquerda mover_tras mover_direita", "Andar"], ["correr", "Segurar: correr. Toque: andar ou trotar"], ["pular", "Pular"], ["agachar", "Agachar e levantar"],
		["interagir", "Usar, entrar, pegar"], ["alternar_camera", "Câmera de fora ou dos olhos"]],
	"Serviço": [["radio", "Rádio"], ["abordar", "Abordar"], ["equipe", "Falar com a equipe"], ["arma_1", "Pistola"], ["arma_2", "Fuzil"],
		["guardar_arma", "Guardar a arma"], ["recarregar", "Recarregar"], ["mirar", "Mirar"], ["atirar", "Atirar"]],
	"Viatura": [["sirene", "Sirene e giroflex"], ["farol", "Farol"], ["buzina", "Buzina"]],
	"Papéis": [["celular", "Celular"], ["mapa", "Guia de ruas. Clique nele para marcar o caminho"], ["ficha", "Pasta funcional"], ["pausar", "Pausa"]]}


static func montar(corpo: VBoxContainer) -> void:
	for grupo: String in GRUPOS:
		var m := MarginContainer.new()
		m.add_theme_constant_override("margin_top", 0 if corpo.get_child_count() == 0 else 18)
		m.add_child(Estilo.texto(grupo, "Subtitulo"))
		corpo.add_child(m)
		for par: Array in GRUPOS[grupo]:
			var nomes := PackedStringArray()
			for acao: String in par[0].split(" "):
				if InputMap.has_action(acao):
					nomes.append(nome_da_tecla(acao))
			if nomes.is_empty():
				continue
			var p := Estilo.moldura("Campo")
			var f := Estilo.fileira(12)
			f.add_child(Estilo.texto(par[1], "", true))
			var t := Estilo.texto(" ".join(nomes), "Mono")
			t.custom_minimum_size.x = 130
			f.add_child(t)
			p.add_child(f)
			corpo.add_child(p)


static func nome_da_tecla(acao: String) -> String:
	for e in InputMap.action_get_events(acao):
		if e is InputEventMouseButton:
			return "Mouse esq." if e.button_index == MOUSE_BUTTON_LEFT else "Mouse dir."
		if e is InputEventKey:
			var c: Key = DisplayServer.keyboard_get_keycode_from_physical(e.physical_keycode)
			var n := OS.get_keycode_string(c if c != KEY_NONE else e.physical_keycode)
			return {"Escape": "Esc", "Space": "Espaço"}.get(n, n)
	return ""
