extends "res://testes/caso.gd"
## Base dos testes de ocorrência: joga cada tipo e variação do despacho ao encerramento, por mais de um caminho.
## O "jogador" usa os mesmos interativos e menus da partida; `modo` decide o que ele escolhe.

const Bo := preload("res://ocorrencias/bo.gd")
const FINAIS := ["fim", "encerrar", "nada", "liberar", "orientar", "termo", "conduzir", "fugiu"]
const RUINS := ["ordem", "gritar", "revistar", "culpar", "correr", "conversem", "mandar", "deixar", "embora", "capacete", "revirar",
	"ameacar", "advertir", "manter", "registrar", "segurar", "abordar", "folego_"]

var _rng := RandomNumberGenerator.new()
var _modo := "completo"
var _ultimo := {} ## {"oc", "r"}
var _trilha: Array[String] = []


func _init() -> void:
	limite_segundos = 160.0
	_rng.seed = 77


func _enter_tree() -> void:
	Eventos.ocorrencia_encerrada.connect(_ouvir)
	Interface.responder_teste = _responder
	Ocorrencias.mostrar_nota = false
	Copom.automatico = true


func _exit_tree() -> void:
	Eventos.ocorrencia_encerrada.disconnect(_ouvir)
	Interface.responder_teste = Callable()
	Ocorrencias.mostrar_nota = true
	Copom.automatico = false
	Combate.set("luta_automatica", -1.0)
	Quartel.novo_jogo()


func _ouvir(oc: Dictionary, r: Dictionary) -> void:
	_ultimo = {"oc": oc, "r": r}


# --- Preparação ---

func _partida() -> void:
	await iniciar_partida()
	Mundo.sair_interior()
	Relogio.avancar(120)
	if not Quartel.em_servico:
		Quartel.iniciar_servico()
	Combate.set("luta_automatica", 0.85)
	Vida.energia = 100.0
	await quadros(5)


func _responder(_titulo: String, _texto: String, ops: Array) -> int:
	return _escolher(ops)


func _escolher(ops: Array) -> int:
	var i := 0
	var negociando := ops.any(func(o: Dictionary) -> bool: return o.get("id", "") == "soltar")
	if _modo == "completo" and negociando:
		# Bom negociador: arma guardada, nome, cuidado, escuta; só então pede que solte.
		var ids: Array = ops.map(func(o: Dictionary) -> String: return o.id)
		var ordem := ["abaixar", "nome", "ferido"].filter(func(x: String) -> bool: return x in ids)
		i = ids.find(ordem[0] if not ordem.is_empty() else "ouvir" if _trilha.count("ouvir") < 5 else "soltar")
	elif _modo == "completo":
		var bons: Array[int] = []
		var finais: Array[int] = []
		for k in ops.size():
			var id: String = ops[k].get("id", "")
			if ops[k].get("bloqueada", "") != "" or id in RUINS:
				continue
			(finais if id in FINAIS or id == "prender" else bons).append(k)
		i = bons[0] if not bons.is_empty() else finais[0] if not finais.is_empty() else -1
	else:
		var livres := range(ops.size()).filter(func(k: int) -> bool: return ops[k].get("bloqueada", "") == "")
		i = livres[_rng.randi() % livres.size()] if not livres.is_empty() else -1
	_trilha.append(str(ops[i].get("id", ops[i].texto)) if i >= 0 else "-")
	return i


func _ir(pos: Vector3) -> void:
	Jogo.jogador.teleportar(Transform3D(Basis.IDENTITY, pos + Vector3.UP * 0.1))


## Aceita e chega com o atraso pedido (0, 1 ou 2).
func _chegar(tipo: String, variacao: String, atraso: int, perto := Vector3.INF) -> bool:
	_ultimo = {}
	_trilha.clear()
	Jogo.estado = Jogo.Estado.JOGANDO
	Relogio.correndo = false
	Quartel.turno_atual.fim = Relogio.minutos + 720
	Vida.saude = 100.0
	Vida.estresse = 15.0
	var pos: Vector3 = Mundo.calcada_perto(Vector3(-60, 0, -60) if tipo != "briga_bar" else Vector3(60, 0, 120))
	var oc: Dictionary = Ocorrencias.criar(tipo, perto if perto.is_finite() else pos, variacao)
	await quadros(2)
	if not Ocorrencias.ativa.get("id", -1) == oc.id:
		erros.append("%s/%s: não ficou ativa" % [tipo, variacao])
		return false
	pos = oc.pos # o caso do posto, da farmácia etc. é sempre lá
	oc.prazo = Relogio.minutos - [-5, 10, 60][atraso]
	# Com refém, a equipe para longe; nas outras, já desce perto.
	_ir(Mundo.calcada_perto(pos + (Vector3(3, 0, 3) if tipo != "refem" else Vector3(-20, 0, 0))))
	var chegou := await ate(func(): return Ocorrencias.roteiro != null and Ocorrencias.ativa.get("estado", "") == "no_local", 3.0)
	conferir(chegou, "%s/%s: não chegou" % [tipo, variacao])
	return chegou


## Joga até a cena acabar. Devolve se acabou.
func _jogar_cena(quem: String) -> bool:
	for passo in 90:
		var rot: RefCounted = Ocorrencias.roteiro
		if rot == null:
			return true
		if Jogo.jogador == null or Jogo.estado != Jogo.Estado.JOGANDO:
			return false
		var autor: Variant = rot.atores.get("autor", {}).get("no")
		if is_instance_valid(autor) and Combate.has_method("em_cena_refem") and Combate.em_cena_refem(autor):
			_ir(autor.global_position + Vector3(9, 0, 0))
			await Combate.negociar()
			await quadros(80)
			continue
		var alcas: Array = Ocorrencias.interativos_da_cena()
		var uteis: Array = []
		for id in rot.atores:
			var ops: Array = rot.opcoes_de(id)
			if _modo == "completo":
				ops = ops.filter(func(o: Dictionary) -> bool: return not o.id in RUINS)
			if not ops.is_empty() and alcas.has(rot.atores[id].alca):
				var so_final: bool = ops.all(func(o: Dictionary) -> bool: return o.id in FINAIS or o.id == "prender")
				uteis.append([1 if so_final and _modo == "completo" else 0, id])
		if uteis.is_empty():
			# Alguém fugindo ou reagindo: o tempo resolve.
			await quadros(30)
			Relogio.avancar(1)
			continue
		var passo_dito: Array = rot.proximo_passo()
		conferir(not passo_dito.is_empty() and passo_dito[0] != "", quem + ": ficou sem próximo passo")
		uteis.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
		var id: String = uteis[0][1] if _modo == "completo" else uteis[_rng.randi() % uteis.size()][1]
		var a: Dictionary = rot.atores[id]
		_ir((a.no.global_position if is_instance_valid(a.no) else a.pos) + Vector3(1.0, 0, 0))
		_trilha.append(id + ">")
		a.alca.interagir(Jogo.jogador)
		await ate(func(): return Ocorrencias.roteiro == null or not rot.ocupado, 40.0)
		await quadros(2)
	erros.append("%s: cena não terminou (%s) %s" % [quem, _modo, " ".join(_trilha.slice(-24))])
	Ocorrencias.abandonar()
	return false


func _terminar(quem: String) -> void:
	if Ocorrencias.conducao != null:
		Ocorrencias.conducao.entregar()
	igual(Ocorrencias.ativa.get("dados", {}).get("fase", ""), "bo", quem + ": fase depois da cena")
	Ocorrencias.assinar_bo(_pela_caderneta(quem))
	await quadros(2)
	conferir(Ocorrencias.ativa.is_empty(), quem + ": continua ativa")
	var r: Dictionary = _ultimo.get("r", {})
	conferir(r.has("nota") and r.get("explicacao", "") != "" and r.get("bo", "") == "ok", "%s: resultado estranho %s" % [quem, r])
	conferir(_da_ocorrencia() == 0, "%s: sobraram %d pessoas da cena" % [quem, _da_ocorrencia()])


## Preenche o BO como o jogador: só lê a caderneta e marca a opção que está escrita lá.
func _pela_caderneta(quem: String) -> Dictionary:
	var oc: Dictionary = Ocorrencias.ativa
	var r := ler_caderneta(Bo.montar(oc, Ocorrencias._disparos()), Bo.caderneta(oc, Ocorrencias._disparos()), quem)
	conferir(not r.is_empty(), quem + ": BO sem campos")
	return r


func ler_caderneta(campos: Array, notas: Array, quem: String) -> Dictionary:
	var r := {}
	for c in campos:
		var minhas := notas.filter(func(n: Dictionary) -> bool: return n.campo == c.id)
		igual(minhas.size(), 1, "%s: anotações para %s" % [quem, c.id])
		if minhas.size() != 1:
			continue
		var t: String = minhas[0].t.to_lower()
		var achadas: Array = []
		for i in c.opcoes.size():
			var o: String = c.opcoes[i].trim_suffix(".").to_lower()
			if c.tipo == "varios":
				if t.contains(o):
					achadas.append(i)
			elif t.trim_suffix(".") == o or t.begins_with(o + ","):
				achadas.append(i)
		if c.tipo == "varios":
			r[c.id] = achadas
		else:
			igual(achadas.size(), 1, "%s: %s tem uma resposta só em '%s' %s" % [quem, c.id, t, c.opcoes])
			r[c.id] = achadas[0] if not achadas.is_empty() else -1
	var v := Bo.avaliar(campos, r)
	igual(v.situacao, "ok", "%s: BO preenchido pela caderneta, erros %s" % [quem, v.erros])
	return r


## Sai do hospital e volta ao serviço.
func _recuperar() -> void:
	conferir(await ate(func(): return not Combate._caindo and Jogo.controle_livre(), 60.0), "voltou do hospital")
	conferir(_da_ocorrencia() == 0, "cena limpa depois do hospital")
	Quartel.novo_jogo()
	Mundo.sair_interior()
	Quartel.iniciar_servico()
	await quadros(5)


func _da_ocorrencia() -> int:
	return get_tree().get_nodes_in_group("npc").filter(func(n: Node) -> bool:
		return n.dono == "ocorrencia" and not n.is_queued_for_deletion()).size()


## Sem `so`, as variações que nascem em qualquer calçada; as presas a um lugar ficam em teste_ocorrencias_lugares.gd.
## `perto`: de onde procurar o lugar, quando a variação serve a mais de um.
func _varrer(tipos: Array, so := [], perto := Vector3.INF) -> void:
	await _partida()
	for tipo: String in tipos:
		var script: GDScript = load("res://ocorrencias/roteiros/%s.gd" % tipo)
		for v: String in script.VARIACOES:
			if not v in so and (not so.is_empty() or not Ocorrencias.Lugares.da_variacao(script, v).is_empty()):
				continue
			var notas: Array[int] = []
			var feridos := 0
			for atraso in 3:
				for modo in ["completo", "aleatorio", "aleatorio"]:
					_modo = modo
					var quem := "%s/%s atraso %d %s" % [tipo, v, atraso, modo]
					if not await _chegar(tipo, v, atraso, perto):
						Ocorrencias.abandonar()
						continue
					var acabou := await _jogar_cena(quem)
					if _ultimo.get("r", {}).get("bo", "") == "sem_bo" and acabou:
						# O jogador apanhou feio: outra equipe assume, sem punição por abandono.
						conferir(modo != "completo", quem + ": ferido mesmo atendendo bem")
						igual(_ultimo.r.resumo, Ocorrencias.SOCORRIDO, quem + ": motivo do encerramento")
						igual(_ultimo.r.abandonada, false, quem + ": ferido não é abandono")
						feridos += 1
						await _recuperar()
					elif acabou:
						await _terminar(quem)
						notas.append(int(_ultimo.r.nota) if not _ultimo.is_empty() else -1)
						if modo == "completo" and not _ultimo.is_empty():
							conferir(_ultimo.r.nota >= 50, "%s: bom atendimento valeu só %d. %s | %s" % [quem, _ultimo.r.nota,
								_ultimo.r.explicacao, " ".join(_trilha)])
					elif Jogo.estado != Jogo.Estado.JOGANDO:
						erros.append(quem + ": a partida acabou no meio")
						return
			print("       %s/%s notas (completo, livre, livre) x 3 atrasos: %s%s" % [tipo, v, notas,
				" | hospital: %d" % feridos if feridos > 0 else ""])
