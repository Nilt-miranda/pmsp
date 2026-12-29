extends Node
## Lê e guarda em memória os JSON de dados (res://**/dados/*.json e res://dados/*.json).

var _cache := {}


func ler(caminho: String) -> Variant:
	if _cache.has(caminho):
		return _cache[caminho]
	if not FileAccess.file_exists(caminho):
		push_error("Dados: arquivo inexistente: " + caminho)
		return {}
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(caminho))
	if v == null:
		push_error("Dados: JSON inválido: " + caminho)
		return {}
	_cache[caminho] = v
	return v


func mapa() -> Dictionary:
	return ler("res://dados/mapa.json")


func lugar(id: String) -> Dictionary:
	return mapa().lugares.get(id, {})


static func vetor(lista: Array) -> Vector3:
	return Vector3(lista[0], lista[1], lista[2])
