extends "res://testes/ocorrencias_viva_comum.gd"
## Rua viva: ocorrência presenciada, denúncia na calçada e a limpeza.

## De onde contar o caso de um lugar do mapa, para ele ficar longe como no jogo.
const LONGE_DO_LUGAR := {"posto": Vector3(-180, 0, 120), "estacionamento": Vector3(-60, 0, 60), "farmacia": Vector3(-60, 0, -60)}


func teste_presenciar() -> void:
	if not await _rua():
		return
	var pos: Vector3 = Mundo.calcada_perto(PONTO + Vector3(6, 0, 0))
	var oc: Dictionary = Ocorrencias.presenciar("roubo_pedestre", pos, "flagrante")
	igual(Ocorrencias.ativa.get("id"), oc.get("id"), "já aceita")
	igual(oc.dados.origem, "flagrante", "origem padrão")
	igual(Ocorrencias.presenciar("briga_bar", pos), {}, "uma por vez")
	await ate(func(): return Ocorrencias.roteiro != null and Ocorrencias.ativa.estado == "no_local", 3.0)
	conferir(Ocorrencias.ativa.dados.get("comunicada", false), "comunicada pelo rádio")
	if await _jogar_cena("presenciada"):
		await _terminar("presenciada")
	var d := {"atraso": 2, "desfecho": 80, "marcas": [], "excessos": 0, "texto_desfecho": "x", "origem": "denuncia"}
	var bom := {"situacao": "ok", "erros": [], "avisos": []}
	var sem: Dictionary = Ocorrencias.avaliar(d, bom)
	d.atraso = 0
	igual(sem.nota, Ocorrencias.avaliar(d, bom).nota, "sem despacho, demora não pesa")
	conferir(not "demora" in sem.explicacao, "nem é citada")
	d.origem = "radio"
	d.atraso = 2
	conferir(Ocorrencias.avaliar(d, bom).nota < sem.nota, "pelo rádio, pesa")


func teste_motivos() -> void:
	conferir(Denuncias.MOTIVOS.size() >= 8, "ao menos 8 motivos")
	for id: String in Denuncias.MOTIVOS:
		var m: Dictionary = Denuncias.MOTIVOS[id]
		if m.has("tipo"):
			conferir(Ocorrencias._script(m.tipo).VARIACOES.has(m.variacao), id + ": variação existe")
		conferir(not m.certas.is_empty() and m.copom != "" and m.atender.size() == 2 and m.orientar.size() == 2, id + ": completo")
		conferir(not m.has("lugar") or m.lugar in Ocorrencias._script(m.tipo).LUGARES[m.variacao], id + ": o caso é naquele lugar")
	for h in 24:
		conferir(Denuncias.ids(h, true).size() >= 2 and Denuncias.ids(h, false).size() >= 2, "%dh: há o que contar" % h)
	var sem := 0
	var seguidas := 0
	var r: Node = Ocorrencias.rua
	for i in 300:
		var crime: bool = Denuncias.MOTIVOS[r._sortear_motivo()].get("crime", false)
		r._crimes_seguidos = r._crimes_seguidos + 1 if crime else 0
		seguidas = maxi(seguidas, r._crimes_seguidos)
		sem += 0 if crime else 1
	r._crimes_seguidos = 0
	conferir(sem >= 100 and seguidas <= 2, "1 em 3 não é crime: %d de 300" % sem)


func teste_denuncias() -> void:
	if not await _rua():
		return
	for id: String in Denuncias.MOTIVOS:
		var m: Dictionary = Denuncias.MOTIVOS[id]
		for escolha: String in ["atender", "copom", "orientar"]:
			var quem := id + "/" + escolha
			_zerar()
			_escolha = escolha
			_ir(Mundo.calcada_perto(LONGE_DO_LUGAR.get(m.get("lugar", ""), PONTO)))
			await quadros(3)
			if not Ocorrencias.rua.forcar("denuncia", {"motivo": id}):
				erros.append(quem + ": não começou")
				continue
			var ev: Dictionary = Ocorrencias.rua.atual()
			igual(_comecos, ["denuncia"], quem + ": sinal")
			conferir(ev.npc.chamando(), quem + ": acenando")
			_ir(ev.npc.global_position + Vector3(1, 0, 0))
			Ocorrencias.rua._alca.interagir(Jogo.jogador)
			await ate(func(): return not _fins.is_empty(), 3.0)
			var como := "ocorrencia" if escolha == "atender" and m.has("tipo") else "copom" if escolha == "copom" else "resolvido"
			igual(_fins, [["denuncia", como]], quem + ": fim")
			igual(Ocorrencias.ativa.get("tipo", ""), m.tipo if como == "ocorrencia" else "", quem + ": ocorrência")
			_limpo(quem)
			if not Ocorrencias.ativa.is_empty():
				conferir(Ocorrencias.ativa.pos.distance_to(ev.pos) > 90.0, "%s: o caso é a %.0f m" % [quem, Ocorrencias.ativa.pos.distance_to(ev.pos)])
				Ocorrencias.encerrar({"exito": true, "nota": 80})


## Denúncia atendida do aceno ao BO.
func teste_denuncia_ate_o_bo() -> void:
	if not await _rua():
		return
	for id: String in ["roubo", "carro_largado", "barulho"]:
		_zerar()
		_escolha = "atender"
		_ir(Mundo.calcada_perto(PONTO))
		await quadros(3)
		conferir(Ocorrencias.rua.forcar("denuncia", {"motivo": id}), id + ": começou")
		Ocorrencias.rua.conversar()
		await ate(func(): return not Ocorrencias.ativa.is_empty(), 3.0)
		if Ocorrencias.ativa.is_empty():
			erros.append(id + ": não virou ocorrência")
			continue
		_ir(Ocorrencias.ativa.pos + Vector3(2, 0, 0))
		conferir(await ate(func(): return Ocorrencias.ativa.get("estado") == "no_local", 3.0), id + ": chegou")
		if await _jogar_cena(id):
			await _terminar(id)


func teste_denuncia_ignorada() -> void:
	if not await _rua():
		return
	_escolha = ""
	conferir(Ocorrencias.rua.forcar("denuncia"), "começou")
	conferir(not Ocorrencias.rua.forcar("denuncia"), "uma por vez")
	_ir(Mundo.calcada_perto(PONTO + Vector3(0, 0, 160)))
	conferir(await ate(func(): return not _fins.is_empty(), 3.0), "acabou sozinha")
	igual(_fins, [["denuncia", "ignorado"]], "foi embora sem parar")
	_limpo("longe")
	_zerar()
	_ir(Mundo.calcada_perto(PONTO))
	await quadros(3)
	conferir(Ocorrencias.rua.forcar("denuncia"), "começou de novo")
	Relogio.avancar(41)
	await quadros(3)
	igual(_fins, [["denuncia", "ignorado"]], "o prazo venceu")
	_limpo("prazo")
	# O chamado do rádio passa na frente de quem ainda só acena.
	_zerar()
	conferir(Ocorrencias.rua.forcar("denuncia"), "mais uma")
	Ocorrencias.criar("perturbacao", Mundo.calcada_perto(Vector3(60, 0, 120)))
	await quadros(3)
	igual(_fins, [["denuncia", "cancelado"]], "cede ao rádio")
	igual(Ocorrencias.ativa.get("tipo"), "perturbacao", "chamado aceito")
	Ocorrencias.encerrar({"exito": true, "nota": 80})


func teste_limpeza() -> void:
	if not await _rua():
		return
	_escolha = ""
	for caso: String in ["servico", "novo", "save", "interior"]:
		if not Quartel.em_servico:
			await _rua()
		_zerar()
		conferir(Ocorrencias.rua.forcar("denuncia"), caso + ": começou")
		match caso:
			"servico":
				Quartel.encerrar_servico()
			"novo":
				Ocorrencias.novo_jogo()
			"save":
				var d: Dictionary = JSON.parse_string(JSON.stringify(Ocorrencias.exportar()))
				conferir(not "denuncia" in JSON.stringify(d), "o acontecimento não vai para o save")
				Ocorrencias.importar(d)
			"interior":
				Mundo.entrar_interior("padaria")
				await quadros(30)
		await quadros(5)
		_limpo(caso)
		Mundo.sair_interior()
		await quadros(10)
