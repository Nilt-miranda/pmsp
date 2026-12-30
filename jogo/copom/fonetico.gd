extends RefCounted
## Alfabeto fonético das placas e transcrições parecidas para o jogador distinguir.

const ARQUIVO := "res://copom/dados/fonetico.json"


## "ABC1D23" -> "Alfa Bravo Charlie uno Delta dois três". Ignora hífen e espaço.
static func falar(placa: String) -> String:
	return _dizer(placa, "letras")


## `quantas` transcrições erradas da placa: [{"texto": String, "placa": String}].
## placa == a original quando o erro é só de alfabeto (o COPOM entende, mas corrige).
static func erradas(placa: String, quantas: int, nivel: int) -> Array:
	var vistas := {falar(placa): true}
	var saida := []
	if nivel == 0:
		var civil := _dizer(placa, "civis")
		vistas[civil] = true
		saida.append({"texto": civil, "placa": placa})
	for tentativa in 60:
		if saida.size() >= quantas:
			break
		# Novato: a errada difere em até dois pontos. Veterano: em um só.
		var outra := placa.to_upper()
		for i in (2 if nivel == 0 else 1):
			outra = _trocar(outra)
		var texto := falar(outra)
		if not vistas.has(texto):
			vistas[texto] = true
			saida.append({"texto": texto, "placa": outra})
	return saida


static func _dizer(placa: String, alfabeto: String) -> String:
	var t: Dictionary = Dados.ler(ARQUIVO)
	var partes := PackedStringArray()
	for c in placa.to_upper():
		if _letra(c):
			partes.append(t[alfabeto][c])
		elif c >= "0" and c <= "9":
			partes.append(t.numeros[int(c)])
	return " ".join(partes)


## Troca um caractere por outro parecido, ou inverte dois vizinhos do mesmo tipo.
static func _trocar(placa: String) -> String:
	if placa == "":
		return placa
	var t: Dictionary = Dados.ler(ARQUIVO)
	var i := randi() % placa.length()
	var c := placa[i]
	if i + 1 < placa.length() and randf() < 0.4 and placa[i + 1] != c and _letra(c) == _letra(placa[i + 1]):
		return placa.substr(0, i) + placa[i + 1] + c + placa.substr(i + 2)
	var opcoes: String = t.parecidas.get(c, "") if _letra(c) else t.numeros_parecidos.get(c, "")
	if opcoes == "":
		return placa
	return placa.substr(0, i) + opcoes[randi() % opcoes.length()] + placa.substr(i + 1)


static func _letra(c: String) -> bool:
	return c >= "A" and c <= "Z"
