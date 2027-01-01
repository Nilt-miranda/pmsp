extends "res://testes/ocorrencias_comum.gd"
## Casos dos lugares: sorteio na hora e no bairro certos sem tomar o espaço dos outros, gente emprestada sem repetir,
## e o melhor caminho de cada história.

const NOVOS := ["roubo_comercio", "furto_veiculo"]


func teste_sorteio() -> void:
	await _partida()
	_ir(Mundo.calcada_perto(Vector3(-180, 0, 180)))
	Relogio.correndo = false
	var tipos := {}
	var presos := 0
	var total := 0
	for hora: int in 24:
		Relogio.avancar(60)
		for bairro: String in Dados.mapa().bairros:
			for i in 40:
				var tipo: String = Ocorrencias._sortear_tipo(bairro)
				var script: GDScript = Ocorrencias._script(tipo)
				var v: String = Ocorrencias._sortear_variacao(script, bairro, null)
				var ids: Array = Ocorrencias.Lugares.da_variacao(script, v)
				total += 1
				tipos[tipo] = tipos.get(tipo, 0) + 1
				if ids.is_empty():
					continue
				presos += 1
				var id: String = Ocorrencias.Lugares.escolher(script, v, bairro, null)
				conferir(Ocorrencias.Lugares.cabe(id, bairro, true), "%s/%s em %s às %dh" % [tipo, v, id, Relogio.hora()])
	print("       %d sorteios, %d em lugar certo, tipos %s" % [total, presos, tipos])
	conferir(presos > total * 0.04 and presos < total * 0.25, "lugares são tempero: %d de %d" % [presos, total])
	for tipo: String in Ocorrencias.TIPOS:
		conferir(tipos.get(tipo, 0) >= (1 if tipo == "refem" else 30), "%s ainda aparece: %d" % [tipo, tipos.get(tipo, 0)])
	for tipo: String in NOVOS:
		conferir(tipos.get(tipo, 0) < total * 0.08, "%s não domina: %d" % [tipo, tipos.get(tipo, 0)])
	# Com o ponto escolhido por quem chamou, nada muda de endereço.
	for i in 30:
		igual(Ocorrencias._nova("furto_comercio", Mundo.calcada_perto(Vector3(-60, 0, -60)), "").dados.lugar, "", "ponto dado fica onde está")


## Com o jogador já no lugar, quem trabalha ou joga ali entra na história e volta ao posto depois.
func teste_gente_emprestada() -> void:
	await _partida()
	# Nem rádio nem fim de turno no meio do caminho até as 18h.
	Ocorrencias._proxima = 1 << 40
	Ocorrencias.rua._proximo = 1 << 40
	Quartel.turno_atual.fim = Relogio.minutos + 1400
	Relogio.avancar((18 - Relogio.hora()) * 60)
	Relogio.correndo = false
	for caso: Array in [["posto", "furto_comercio", "posto_sem_pagar", "frentista"], ["estacionamento", "furto_veiculo", "longe", "guarita"],
			["quadra", "briga_bar", "quadra", "jogador"]]:
		# A gente do lugar nasce fora da vista, quando o jogador ainda vem chegando.
		_ir(Mundo.calcada_perto(Ocorrencias.Lugares.calcada(caso[0]) + Vector3(-68, 0, 0)))
		conferir(await ate(func(): return Populacao.no_lugar(caso[0]).any(func(n: Node3D) -> bool: return n.ficha.funcao == caso[3]), 12.0),
			"%s: tem %s" % [caso[0], caso[3]])
		_ir(Ocorrencias.Lugares.calcada(caso[0]))
		await quadros(5)
		var antes := _da_funcao(caso[3])
		_ultimo = {}
		_modo = "completo"
		Ocorrencias.presenciar(caso[1], Ocorrencias.Lugares.calcada(caso[0]), caso[2], "denuncia")
		conferir(Ocorrencias.caso_no_lugar(caso[0]), caso[0] + ": o lugar sabe do caso")
		await ate(func(): return Ocorrencias.ativa.get("estado", "") == "no_local", 3.0)
		await quadros(40)
		# Na quadra, quem não é da história vai embora.
		var agora := _da_funcao(caso[3]).size()
		conferir(agora <= antes.size() and (agora == antes.size() or caso[0] == "quadra"), "%s: ninguém em dobro, %d de %d" % [caso[0], agora, antes.size()])
		var da_cena := 0
		for a: Dictionary in Ocorrencias.roteiro.atores.values():
			da_cena += 1 if is_instance_valid(a.no) and antes.has(a.no.get_instance_id()) else 0
		conferir(da_cena >= (2 if caso[3] == "jogador" else 1), "%s: a cena usou quem já estava (%d)" % [caso[0], da_cena])
		if await _jogar_cena(caso[0]):
			await _terminar(caso[0])
		conferir(not Ocorrencias.caso_no_lugar(caso[0]), caso[0] + ": liberado")
		if caso[3] != "jogador":
			await quadros(5)
			conferir(Populacao.no_lugar(caso[0]).any(func(n: Node3D) -> bool: return n.ficha.funcao == caso[3]), caso[0] + ": voltou ao trabalho")


func _da_funcao(funcao: String) -> Array:
	return get_tree().get_nodes_in_group("npc").filter(func(n: Node) -> bool:
		return n.ficha.get("funcao", "") == funcao and not n.is_queued_for_deletion()).map(func(n: Node) -> int: return n.get_instance_id())


## O caminho bom de cada história, passo a passo, e a nota que ele rende.
func teste_melhores_finais() -> void:
	await _partida()
	for c: Array in [
		["furto_comercio", "posto_sem_pagar", "frentista:ouvir frentista:camera carro:placa motorista:conversar motorista:pagar|explicar frentista:encerrar", "acordo"],
		["furto_comercio", "farmacia", "balconista:ouvir balconista:caixa autor:ouvir autor:sacola balconista:acordo balconista:liberar", "restituido"],
		["furto_veiculo", "vidro", "carro:olhar carro:pericia dono:ouvir dono:detalhe guarda:ouvir guarda:camera autor:conversar autor:mochila autor:prender dono:reconhecer", "conduzido"],
		["furto_veiculo", "esqueceu", "dono:ouvir dono:vaga guarda:saiu carro:placa dono:mostrar dono:encerrar", "nada"],
		["roubo_comercio", "saiu", "vitima:acolher vitima:descrever vitima:camera cliente:ouvir autor:conversar autor:sacola autor:prender vitima:reconhecer", "conduzido"],
		["roubo_comercio", "no_caixa", "vitima:situacao vitima:afastar autor:verbalizar autor:saida? autor:prender vitima:reconhecer", "conduzido"],
		["briga_bar", "quadra", "a:separar atendente:viu a:ouvir b:ouvir a:acordo b:acordo a:fim", "acordo"],
		["perturbacao", "quadra", "vizinha:ouvir responsavel:calma|lei responsavel:horario vizinha:retorno responsavel:encerrar", "orientado"],
		["perturbacao", "farmacia", "cliente:acalmar cliente:ouvir balconista:ouvir balconista:ligar cliente:receita cliente:noticia cliente:encerrar", "orientado"]]:
		var quem := "%s/%s" % [c[0], c[1]]
		var deu := false
		# Conversa tem sorte: o caminho bom precisa dar certo em poucas tentativas.
		for tentativa in 12:
			if not await _chegar(c[0], c[1], 0):
				break
			if await _seguir(c[2]):
				igual(Ocorrencias.ativa.get("dados", {}).get("fatos", {}).get("providencia", ""), c[3], quem + ": providência")
				await _terminar(quem)
				conferir(_ultimo.r.nota >= 85, "%s: caminho bom valeu %d. %s" % [quem, _ultimo.r.nota, _ultimo.r.explicacao])
				print("       %s: nota %d na tentativa %d" % [quem, _ultimo.r.nota, tentativa + 1])
				deu = true
				break
			Ocorrencias.abandonar()
			await quadros(3)
		conferir(deu, quem + ": o caminho bom não terminou")


## "ator:opção" em ordem; "opção|reserva" tenta a reserva se a primeira não bastar; "opção?" só se for oferecida; opção que se repete é insistida até 4 vezes.
func _seguir(passos: String) -> bool:
	for passo: String in passos.split(" "):
		var ator := passo.get_slice(":", 0)
		for o: String in passo.get_slice(":", 1).trim_suffix("?").split("|"):
			for vez in 4:
				var rot: RefCounted = Ocorrencias.roteiro
				if rot == null:
					return true
				if not rot.opcoes_de(ator).any(func(x: Dictionary) -> bool: return x.id == o):
					break
				_ir(rot.onde_esta(ator) + Vector3(1.0, 0, 0))
				for id: String in rot.atores:
					if rot.detido(id) and is_instance_valid(rot.atores[id].no):
						igual(rot.atores[id].no.estado, "seguindo", id + ": o detido acompanha a equipe")
						rot.atores[id].no.global_position = Jogo.jogador.global_position + Vector3(0, 0, 1.5)
				rot.atores[ator].feitos[o] = true
				await rot.escolheu(ator, o)
				await quadros(2)
		if Ocorrencias.roteiro != null and not passo.ends_with("?") and not Ocorrencias.roteiro.feito(ator, passo.get_slice(":", 1).get_slice("|", 0)):
			return false
	return Ocorrencias.roteiro == null
