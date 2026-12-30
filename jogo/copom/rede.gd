extends Node
## Conversa das outras viaturas na rede: esparsa, sem repetir até acabar o repertório,
## e com as ocorrências que outras equipes atendem de verdade quando houver.

const Fonetico := preload("res://copom/fonetico.gd")
const ARQUIVO := "res://copom/dados/rede.json"

var _falta := 45.0
var _saco: Array = []
var _falando := false
var _citadas := {}


func _process(delta: float) -> void:
	if _falando or not _pode_falar():
		return
	_falta -= delta
	if _falta <= 0.0:
		var noite := Relogio.entre(23.0, 6.0)
		_falta = randf_range(130.0, 260.0) if noite else randf_range(75.0, 170.0)
		conversar()


func _pode_falar() -> bool:
	return Jogo.estado == Jogo.Estado.JOGANDO and Quartel.em_servico and not Copom.em_conversa() \
		and not Abordagem.em_andamento and Relogio.acelerador <= 1.0


## Toca uma conversa inteira, com pausas; cala se o jogador precisar da rede.
func conversar() -> void:
	var falas := sortear()
	_falando = true
	Audio.tocar("radio_chiado", null, -12.0)
	for f in falas:
		if not _pode_falar():
			break
		Copom.transmitir(f[0], f[1])
		await get_tree().create_timer(1.6 + str(f[1]).length() / 24.0, false).timeout
	_falando = false


## [[quem, texto], ...] já preenchido.
func sortear() -> Array:
	var d: Dictionary = Dados.ler(ARQUIVO)
	var ctx := _contexto(d)
	var modelo: Array = []
	var novas: Array = Copom.efetivo.fundo().filter(func(o: Dictionary) -> bool: return not _citadas.has(_chave(o)))
	if not novas.is_empty() and randf() < 0.5:
		var oc: Dictionary = novas.pick_random()
		_citadas[_chave(oc)] = true
		if _citadas.size() > 40:
			_citadas.erase(_citadas.keys()[0])
		var natureza := str(oc.get("natureza", "averiguação"))
		ctx.natureza = natureza.substr(0, 1).to_upper() + natureza.substr(1)
		ctx.endereco = oc.get("endereco", ctx.rua)
		modelo = d.real.pick_random()
	else:
		if _saco.is_empty():
			_saco = d.conversas.duplicate()
			_saco.shuffle()
		modelo = _saco.pop_back()
	return modelo.map(func(f: Array) -> Array: return [str(f[0]).format(ctx), str(f[1]).format(ctx)])


func _chave(oc: Dictionary) -> String:
	return "%s %s" % [oc.get("endereco", ""), oc.get("inicio", 0)]


func _contexto(d: Dictionary) -> Dictionary:
	var postos: Array = Copom.efetivo.viaturas()
	postos.shuffle()
	var ruas: Array = Dados.mapa().ruas.norte_sul + Dados.mapa().ruas.leste_oeste
	var letras := "ABCDEFGHJKLMNPQRSTUVWXYZ"
	var placa := ""
	for tipo in "LLLNLNN":
		placa += letras[randi() % letras.length()] if tipo == "L" else str(randi() % 10)
	return {"v1": Copom.curto(postos[0].prefixo), "v2": Copom.curto(postos[1].prefixo), "hora": Relogio.texto_hora(),
		"rua": ruas.pick_random().nome, "endereco": "", "natureza": d.naturezas.pick_random(), "placa": Fonetico.falar(placa),
		"modelo": ["Hatch", "Sedan", "Picape", "Van", "Motocicleta"].pick_random(), "cor": ["prata", "branco", "preto", "cinza", "vermelho"].pick_random()}
