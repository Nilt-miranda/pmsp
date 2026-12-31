extends "res://testes/caso.gd"
## Apoio dos testes do quartel. Os pontos do interior são usados como o jogador usa (interagir).

const DIA := 1440
var _faltas := []
var _menus := []
var _respostas := {} ## título (ou começo) -> texto da opção


func _init() -> void:
	limite_segundos = 280.0


func _enter_tree() -> void:
	Eventos.falta_no_servico.connect(_ouvir_falta)
	Carreira.novo_jogo()
	Quartel.novo_jogo()


func _exit_tree() -> void:
	Eventos.falta_no_servico.disconnect(_ouvir_falta)
	Interface.responder_teste = Callable()


func _ouvir_falta(t: Dictionary) -> void:
	_faltas.append(t.inicio)


## Gravidade das comunicações abertas contra o jogador (a sanção só sai depois da ouvida).
func _comunicacoes() -> Array:
	return Carreira.disciplina.processos.map(func(p: Dictionary) -> String: return p.gravidade)


func _ate_minuto(m: int) -> void:
	if m > Relogio.minutos:
		# Salto de dias sem dormir: com o controle preso o jogador não apaga de cansaço no caminho.
		Jogo.travar("teste_quartel")
		Relogio.avancar(m - Relogio.minutos)
		Jogo.destravar("teste_quartel")


func _menu(respostas: Dictionary) -> void:
	_respostas = respostas
	Interface.responder_teste = func(titulo: String, texto: String, opcoes: Array) -> int:
		_menus.append(titulo + "\n" + texto)
		for t: String in _respostas:
			if titulo.begins_with(t):
				for i in opcoes.size():
					if String(opcoes[i].texto).begins_with(_respostas[t]):
						if opcoes[i].get("bloqueada", "") != "":
							erros.append("opção bloqueada: %s (%s)" % [opcoes[i].texto, opcoes[i].bloqueada])
						return i
				erros.append("menu '%s' sem a opção '%s': %s" % [titulo, _respostas[t], opcoes])
		return opcoes.size() - 1


func usar(ponto: String) -> void:
	var marca: Node3D = Jogo.principal.interior.get_child(-1).get_node("Pontos/" + ponto)
	var p: Node = null
	for f: Node in marca.get_children():
		if f.is_in_group("interativo"):
			p = f
	conferir(p != null, "ponto ligado: " + ponto)
	if p == null:
		return
	conferir(p.pode_interagir(Jogo.jogador), "dá para usar " + ponto)
	p.interagir(Jogo.jogador)
	conferir(await ate(func(): return not Quartel._ocupado, 30.0), "ação de %s termina" % ponto)
	await quadros(2)


func _assumir() -> void:
	_menu({"Armaria": "Cautelar a pistola", "Preleção": "Pronto"})
	Mundo.entrar_interior("batalhao")
	await quadros(5)
	await usar("vestiario")
	conferir(Jogo.jogador.fardado, "fardado")
	await usar("armaria")
	conferir("pistola" in Combate.armas_cauteladas, "armado")
	await usar("prelecao")
	conferir(Quartel.preparo.get("prelecao", false), "ouviu a preleção")
	await usar("saida_patio")
	conferir(Quartel.em_servico, "em serviço")
	conferir(is_instance_valid(Quartel.viatura), "com viatura")
