extends RefCounted
## Escolhe a fala certa e troca os marcadores. Evita repetir o que acabou de ser dito.

const ARQUIVO := "res://abordagem/dados/falas.json"
const MEMORIA := 24

var rng: RandomNumberGenerator
var _recentes: Array[String] = []


func _init(gerador: RandomNumberGenerator) -> void:
	rng = gerador


## chave: "documento", "liberar"... Tom ignorado quando a fala é uma lista única.
func pm(chave: String, tom: String, dados: Dictionary) -> String:
	var g: Variant = Dados.ler(ARQUIVO).pm.get(chave, [])
	var lista: Array = g if g is Array else g.get(tom, g.get("firme", []))
	return _montar(lista, dados)


## Junta as falas do temperamento com as que servem para todos.
func npc(chave: String, temperamento: String, dados: Dictionary) -> String:
	var g: Dictionary = Dados.ler(ARQUIVO).npc.get(chave, {})
	var lista: Array = g.get(temperamento, []).duplicate()
	# A fala própria do temperamento pesa mais que a genérica.
	if lista.is_empty() or rng.randf() < 0.3:
		lista.append_array(g.get("todos", []))
	return _montar(lista, dados)


func postura(chave: String) -> String:
	return _montar(Dados.ler(ARQUIVO).postura.get(chave, []), {})


func _montar(lista: Array, dados: Dictionary) -> String:
	if lista.is_empty():
		return ""
	var novas := lista.filter(func(f: String) -> bool: return not _recentes.has(f))
	var origem: Array = novas if not novas.is_empty() else lista
	var f: String = origem[rng.randi() % origem.size()]
	_recentes.append(f)
	if _recentes.size() > MEMORIA:
		_recentes.pop_front()
	# {fato} traz outros marcadores dentro, por isso duas passadas.
	return f.format(dados).format(dados)


## Marcadores de gênero, hora e nome. `ficha` é a do abordado.
static func marcadores(ficha: Dictionary, rua: String) -> Dictionary:
	var fem: bool = ficha.get("genero", "m") == "f"
	var h := Relogio.hora()
	var s := "Boa noite" if h >= 18 or h < 5 else ("Bom dia" if h < 12 else "Boa tarde")
	return {"sr": "a senhora" if fem else "o senhor", "sr_mai": "A senhora" if fem else "O senhor",
		"voc": "senhora" if fem else "senhor", "voc_mai": "Senhora" if fem else "Senhor",
		"o": "a" if fem else "o", "saudacao": s, "saudacao_min": s.to_lower(),
		"guerra": Jogo.nome_guerra.capitalize(), "nome": ficha.get("nome", ""),
		"rua": rua.get_slice(",", 0).get_slice(" com ", 0)}
