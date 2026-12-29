extends Node
## Salvar/carregar. Todo sistema com estado implementa exportar()->Dictionary e importar(Dictionary).

const VERSAO := 1
const PASTA := "user://saves/"
## Ordem importa: relógio antes de quem consulta a hora.
const SISTEMAS := ["Relogio", "Jogo", "Mundo", "Vida", "Carreira", "Quartel", "Veiculos", "Populacao",
	"Copom", "Combate", "Abordagem", "Ocorrencias", "Operacoes", "Interface", "Audio"]


func caminho(vaga: int) -> String:
	return PASTA + "vaga_%d.json" % vaga


func existe(vaga: int) -> bool:
	return FileAccess.file_exists(caminho(vaga))


## Resumo para a tela de carregar: {} se vazio.
func resumo(vaga: int) -> Dictionary:
	if not existe(vaga):
		return {}
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(caminho(vaga)))
	return d.get("resumo", {}) if d is Dictionary else {}


func salvar(vaga: int = 0) -> bool:
	DirAccess.make_dir_recursive_absolute(PASTA)
	var d := {"versao": VERSAO, "sistemas": {}, "resumo": {
		"nome": Jogo.nome_guerra, "data": Relogio.texto_data(), "hora": Relogio.texto_hora(),
		"dia": Relogio.dia() + 1, "real": Time.get_datetime_string_from_system(false, true)}}
	for nome in SISTEMAS:
		var s := get_node_or_null("/root/" + nome)
		if s and s.has_method("exportar"):
			d.sistemas[nome] = s.exportar()
	# Grava em temporário e troca, para queda de energia não corromper o save.
	var tmp := caminho(vaga) + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_error("Salvamento: não abriu " + tmp)
		return false
	f.store_string(JSON.stringify(d))
	f.close()
	return DirAccess.rename_absolute(tmp, caminho(vaga)) == OK


func carregar(vaga: int = 0) -> bool:
	if not existe(vaga):
		return false
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(caminho(vaga)))
	if not d is Dictionary or int(d.get("versao", 0)) != VERSAO:
		push_error("Salvamento: save inválido na vaga %d" % vaga)
		return false
	for nome in SISTEMAS:
		var s := get_node_or_null("/root/" + nome)
		if s and s.has_method("importar"):
			s.importar(d.sistemas.get(nome, {}))
	return true
