extends "res://testes/caso.gd"
## Um dia inteiro pela API real: acordar, comer, sair, batalhão, farda, armaria, preleção, viatura, ocorrência,
## placa, fim de turno, casa, dormir, salvar e carregar. Usa os mesmos objetos que o jogador usa (tecla E).
## Etapa que falha reprova; o teste segue por um atalho para mostrar também o que vem depois.

## Palavras que encerram um menu; evitadas na escolha normal, usadas quando o menu se repete demais.
const SAIDAS := ["cancelar", "voltar", "sair", "fechar", "nada", "agora não", "deixar"]
const VAGA := 91

var _preferencias: Array = []
var _vistos := {}
var _menus: Array[String] = []


func _init() -> void:
	limite_segundos = 150.0


func teste_ciclo_completo() -> void:
	await iniciar_partida()
	_ligar_respostas()

	# Casa
	etapa("acordar", Mundo.interior_atual == "casa" and Jogo.estado == Jogo.Estado.JOGANDO, "começa em casa")
	await _controle_volta("acordar")
	Vida.fome = 30.0
	preferir(["comer", "pão", "café", "marmita", "lanche", "preparar"])
	if not etapa("comer", await usar("geladeira", func(): return Vida.fome > 30.0), "geladeira mata a fome"):
		Vida.mudar_fome(40.0)
	await _controle_volta("comer")
	await _sair_do_interior("sair de casa")

	# Batalhão
	var inicio: int = Quartel.proximo_turno().inicio
	if Relogio.minutos < inicio - 30:
		Relogio.avancar(inicio - 30 - Relogio.minutos)
	await _entrar("batalhao", "entrar no batalhão")
	preferir(["vestir", "farda", "fardar"])
	if not etapa("farda", await usar("vestiario", func(): return Jogo.jogador.fardado), "vestiário veste a farda"):
		Jogo.jogador.vestir(true)
	await _controle_volta("farda")
	preferir(["pistola", "cautelar", "retirar", "assinar", "conferir"])
	if not etapa("armaria", await usar("armaria", func(): return "pistola" in Combate.armas_cauteladas), "armaria entrega a pistola"):
		Combate.receber_arma("pistola", 15, 30)
	await _controle_volta("armaria")
	preferir(["ouvir", "participar", "pronto", "apresentar", "ciente"])
	etapa("preleção", await usar("prelecao", func(): return not Quartel.equipe.is_empty(), 60.0), "preleção define a equipe")
	await _controle_volta("preleção")
	preferir(["viatura", "assumir", "patrulha", "sair com"])
	if not etapa("sair com viatura", await usar("saida_patio", func(): return Quartel.em_servico and _viatura() != null, 60.0),
			"pátio dá a viatura e inicia o serviço"):
		if not Quartel.em_servico:
			Quartel.iniciar_servico()
	await _controle_volta("sair com viatura")
	if Mundo.em_interior():
		Mundo.sair_interior()
		await quadros(5)
	await _embarcar()

	# Rua. Só o chamado deste teste: um sorteado no salto até o fim do turno impediria, com razão, de encerrar.
	Ocorrencias._proxima = 1 << 40
	await _ocorrencia()
	await _placa()

	# Fim do turno
	var fim: int = int(Quartel.turno_atual.get("fim", Relogio.minutos))
	if Relogio.minutos < fim:
		Relogio.avancar(fim - Relogio.minutos)
	await _controle_volta("avançar até o fim do turno")
	await _levar_viatura_ao_patio()
	await _entrar("batalhao", "voltar ao batalhão")
	preferir(["encerrar", "passar o serviço", "devolver", "entregar", "assinar", "pronto", "confirmar"])
	var livre := func() -> bool: return not Quartel.em_servico
	var encerrou: bool = await usar("armaria", livre, 20.0)
	await _controle_volta("encerrar turno")
	if not etapa("encerrar turno", encerrou, "a armaria encerra o serviço (ocorrência ativa: %s)" % Ocorrencias.ativa.get("tipo", "nenhuma")):
		Quartel.encerrar_servico()
	preferir(["civil", "tirar", "trocar", "guardar"])
	if Jogo.jogador.fardado:
		if not etapa("tirar a farda", await usar("vestiario", func(): return not Jogo.jogador.fardado), "vestiário devolve a roupa civil"):
			Jogo.jogador.vestir(false)
	await _controle_volta("tirar a farda")
	if Mundo.em_interior():
		await _sair_do_interior("sair do batalhão")

	# Casa de novo
	await _entrar("casa", "voltar para casa")
	Vida.energia = 20.0
	preferir(["dormir", "8", "até"])
	var antes: int = Relogio.minutos
	if not etapa("dormir", await usar("cama", func(): return Vida.energia > 60.0 and Relogio.minutos > antes + 180, 60.0),
			"cama recupera energia e passa a noite"):
		await Vida.dormir(8.0)
	await _controle_volta("dormir")
	await _salvar_e_carregar()

	if OS.get_cmdline_user_args().has("--menus"):
		for m in _menus:
			print("       menu: " + m)


## Registra o resultado; devolve se deu certo.
func etapa(nome: String, certo: bool, o_que: String) -> bool:
	conferir(certo, "%s: %s" % [nome, o_que])
	return certo


# --- Etapas compostas

func _sair_do_interior(nome: String) -> void:
	var porta: Node = null
	for n in _interativos(Jogo.principal.interior):
		var t: String = n.texto_interacao(Jogo.jogador).to_lower()
		if t.begins_with("sair") and not t.contains("viatura"):
			porta = n
			break
	if porta != null:
		porta.interagir(Jogo.jogador)
	var certo := porta != null and await ate(func(): return not Mundo.em_interior(), 10.0)
	etapa(nome, certo, "porta com texto 'Sair' leva à rua (interior %s)" % Mundo.interior_atual)
	if Mundo.em_interior():
		Mundo.sair_interior()
	await quadros(20)
	conferir(Jogo.jogador.global_position.y > -1.0, "%s: caiu do mundo (y=%.1f)" % [nome, Jogo.jogador.global_position.y])
	await _controle_volta(nome)


func _entrar(id: String, nome: String) -> void:
	if Mundo.interior_atual == id:
		return
	await _desembarcar()
	var porta := Dados.vetor(Dados.lugar(id).porta)
	Jogo.jogador.teleportar(Transform3D(Basis.IDENTITY, porta + Dados.vetor(Dados.lugar(id).frente)))
	await quadros(10)
	var alvo := _mais_perto(_interativos(Jogo.principal.exterior), porta + Vector3.UP, 2.5)
	if alvo != null:
		alvo.interagir(Jogo.jogador)
	etapa(nome, alvo != null and await ate(func(): return Mundo.interior_atual == id, 10.0), "a porta de %s abre" % id)
	if Mundo.interior_atual != id:
		Mundo.entrar_interior(id)
	await quadros(10)
	await _controle_volta(nome)


func _embarcar() -> void:
	var v := _viatura()
	if v == null:
		etapa("embarcar", false, "não há viatura no pátio")
		return
	if Jogo.jogador.veiculo == null:
		v.entrar(Jogo.jogador, Quartel.assento_do_jogador())
	etapa("embarcar", await ate(func(): return Jogo.jogador.veiculo == v, 10.0), "jogador.veiculo é a viatura")
	await _controle_volta("embarcar")


## Atalho do teste: a viagem de volta já é coberta por teste_veiculos.
func _levar_viatura_ao_patio() -> void:
	var v := _viatura()
	if v == null:
		return
	var vaga := Dados.vetor(Dados.lugar("batalhao").patio.vagas[0])
	v.teleportar(Transform3D(Basis.IDENTITY, vaga + Vector3.UP * 0.3))
	await quadros(30)


func _desembarcar() -> void:
	var v: Node3D = Jogo.jogador.veiculo
	if is_instance_valid(v):
		v.sair(Jogo.jogador)
		etapa("desembarcar", await ate(func(): return Jogo.jogador.veiculo == null, 10.0), "sai da viatura")


func _ocorrencia() -> void:
	var fim := {}
	var ouvir := func(oc: Dictionary, r: Dictionary) -> void:
		fim["oc"] = oc
		fim["r"] = r
	Eventos.ocorrencia_encerrada.connect(ouvir)
	preferir(["conversar", "ouvir", "explicar", "pedir", "orientar", "encerrar"])
	Copom.automatico = true
	Ocorrencias.mostrar_nota = false
	var pos := Mundo.calcada_perto(Dados.vetor(Dados.lugar("praca").porta))
	var oc: Dictionary = Ocorrencias.criar("perturbacao", pos, "festa")
	if etapa("receber ocorrência", not oc.is_empty(), "Ocorrencias.criar devolve a ocorrência"):
		var aceita := await ate(func(): return not Ocorrencias.ativa.is_empty(), 60.0)
		if etapa("aceitar ocorrência", aceita, "o COPOM despacha e ela fica ativa"):
			await _desembarcar()
			_ir(oc.pos)
			etapa("chegar ao local", await ate(func(): return Ocorrencias.roteiro != null, 30.0), "a cena começa quando o jogador chega")
			await _conversar_ate_o_fim()
			etapa("concluir a cena", Ocorrencias.roteiro == null, "a conversa pela tecla E resolve a perturbação de sossego")
			# O boletim abre sozinho; aqui ele é assinado conforme os fatos.
			await ate(func(): return Ocorrencias.ativa.get("dados", {}).get("fase", "") == "bo", 10.0)
			if fim.is_empty():
				Ocorrencias.assinar_bo()
			etapa("concluir ocorrência", await ate(func(): return not fim.is_empty(), 20.0), "o BO assinado encerra a ocorrência")
	Ocorrencias.mostrar_nota = true
	Eventos.ocorrencia_encerrada.disconnect(ouvir)
	Copom.automatico = false
	if not fim.is_empty():
		conferir(fim.r.has("exito") and fim.r.has("nota"), "resultado da ocorrência segue o contrato: %s" % [fim.r])
		igual(Ocorrencias.ativa, {}, "sem ocorrência ativa depois de encerrar")
	await _controle_volta("ocorrência")


## Fala com cada pessoa da cena, como o jogador faria, até a situação se resolver.
func _conversar_ate_o_fim() -> void:
	for passo in 60:
		if Ocorrencias.roteiro == null:
			return
		var alcas: Array = Ocorrencias.interativos_da_cena().filter(func(n: Node) -> bool: return n.pode_interagir(Jogo.jogador))
		if alcas.is_empty():
			await quadros(30)
			continue
		var alvo: Node3D = alcas[passo % alcas.size()]
		_ir(alvo.global_position + Vector3(1.0, 0, 0))
		await quadros(2)
		if not is_instance_valid(alvo):
			continue
		alvo.interagir(Jogo.jogador)
		await ate(func(): return Ocorrencias.roteiro == null or not Ocorrencias.roteiro.ocupado, 40.0)
		await quadros(2)


func _ir(pos: Vector3) -> void:
	Jogo.jogador.teleportar(Transform3D(Basis.IDENTITY, Vector3(pos.x, Mundo.altura_piso(pos) + 0.1, pos.z)))


func _placa() -> void:
	var roubada := ""
	for p in Veiculos.registro:
		if Veiculos.registro[p].situacao in ["roubado", "furtado"]:
			roubada = p
			break
	if not etapa("roubados do dia", roubada != "", "existe veículo roubado no registro"):
		return
	# Pelo rádio de verdade: chamada e placa no alfabeto fonético, a opção 0 é sempre a certa.
	Interface.respostas_teste = [0, 0] as Array[int]
	var r: Dictionary = await Copom.consultar_placa(roubada)
	Interface.respostas_teste.clear()
	etapa("consultar placa", r.get("situacao", "") in ["roubado", "furtado"], "COPOM informa que %s é produto de crime: %s" % [roubada, r])
	await _controle_volta("consultar placa")


func _salvar_e_carregar() -> void:
	Vida.dinheiro = 321.0
	Relogio.correndo = false
	var antes := Salvamento.capturar()
	var nome := "salvar e carregar"
	etapa(nome, Salvamento.salvar(VAGA), "gravou")
	Vida.dinheiro = 1.0
	Relogio.avancar(200)
	etapa(nome, await Jogo.carregar_jogo(VAGA), "leu")
	Relogio.correndo = false
	var depois := Salvamento.capturar()
	DirAccess.remove_absolute(Salvamento.caminho(VAGA))
	igual(Vida.dinheiro, 321.0, "dinheiro depois de carregar")
	conferir(absi(Relogio.minutos - int(antes.sistemas.Relogio.minutos)) <= 1, "relógio depois de carregar")
	igual(Mundo.interior_atual, "casa", "lugar depois de carregar")
	for s in ["Vida", "Carreira", "Quartel", "Combate", "Veiculos", "Copom", "Ocorrencias", "Operacoes"]:
		for chave in antes.sistemas[s]:
			var a: Variant = antes.sistemas[s][chave]
			var d: Variant = depois.sistemas[s].get(chave)
			etapa("estado salvo", _parecido(a, d), "%s.%s volta igual ao carregar: %s" % [s, chave, _diferenca(a, d)])
	await _controle_volta(nome)


# --- Ferramentas

## Igualdade com folga de 0,3 nos números: carro assenta na suspensão, relógio anda um quadro.
func _parecido(a: Variant, d: Variant) -> bool:
	if a is Dictionary and d is Dictionary:
		return a.size() == d.size() and a.keys().all(func(k: Variant) -> bool: return d.has(k) and _parecido(a[k], d[k]))
	if a is Array and d is Array:
		return a.size() == d.size() and range(a.size()).all(func(i: int) -> bool: return _parecido(a[i], d[i]))
	if a is float and d is float:
		return absf(a - d) <= 0.3 or (absf(a) <= PI + 0.01 and absf(angle_difference(a, d)) <= 0.01) # giro: PI = -PI
	return typeof(a) == typeof(d) and a == d


func _diferenca(a: Variant, d: Variant) -> String:
	if a is Dictionary and d is Dictionary:
		for k in a:
			if not d.has(k) or not _parecido(a[k], d[k]):
				return "%s.%s" % [k, _diferenca(a[k], d.get(k))]
	if a is Array and d is Array and a.size() == d.size():
		for i in a.size():
			if not _parecido(a[i], d[i]):
				return "[%d]%s" % [i, _diferenca(a[i], d[i])]
	return " era %s, veio %s" % [str(a).left(80), str(d).left(80)]


## Vai até o ponto do interior, aperta E e espera a condição.
func usar(ponto: String, condicao: Callable, segundos: float = 30.0) -> bool:
	var alvo := _interativo_perto(ponto)
	if alvo == null:
		return false
	var p: Vector3 = Jogo.principal.interior.find_child(ponto, true, false).global_position
	Jogo.jogador.teleportar(Transform3D(Basis.IDENTITY, p + Vector3.UP * 0.05))
	await quadros(3)
	if not alvo.pode_interagir(Jogo.jogador):
		return false
	alvo.interagir(Jogo.jogador)
	return await ate(condicao, segundos)


func _interativo_perto(ponto: String) -> Node:
	var marca: Node3D = Jogo.principal.interior.find_child(ponto, true, false)
	return null if marca == null else _mais_perto(_interativos(Jogo.principal), marca.global_position, 2.0)


func _interativos(raiz: Node) -> Array:
	return get_tree().get_nodes_in_group("interativo").filter(func(n: Node) -> bool:
		return n is Node3D and raiz.is_ancestor_of(n) and not n.is_queued_for_deletion())


func _mais_perto(lista: Array, pos: Vector3, raio: float) -> Node:
	var melhor: Node = null
	for n in lista:
		var d: float = n.global_position.distance_to(pos)
		if d <= raio:
			raio = d
			melhor = n
	return melhor


func _viatura() -> Node3D:
	return Quartel.viatura


## Trava esquecida ou painel aberto deixa o jogador preso: é sempre defeito.
func _controle_volta(nome: String) -> void:
	if not await ate(func(): return Jogo.controle_livre(), 40.0):
		erros.append("%s: controle não voltou ao jogador (travas %s, painel %s, estado %d)" % [
			nome, Jogo._travas.keys(), Interface.painel_aberto(), Jogo.estado])
		Interface.fechar_painel()
		Jogo._travas.clear()


func preferir(palavras: Array) -> void:
	_preferencias = palavras
	_vistos.clear()


func _ligar_respostas() -> void:
	Interface.responder_teste = _responder


## Escolhe pela palavra preferida da etapa, na ordem da lista; sem ela, a primeira opção que não feche o menu.
func _responder(titulo: String, texto: String, opcoes: Array) -> int:
	var assinatura := titulo + "|" + texto
	_vistos[assinatura] = _vistos.get(assinatura, 0) + 1
	var abertas := range(opcoes.size()).filter(func(i: int) -> bool: return opcoes[i].get("bloqueada", "") == "")
	var i := _achar(opcoes, abertas, SAIDAS) if _vistos[assinatura] > 6 else _achar(opcoes, abertas, _preferencias)
	if i < 0:
		for j in abertas:
			if _achar(opcoes, [j], SAIDAS) < 0:
				i = j
				break
	if i < 0 and not abertas.is_empty():
		i = abertas.back()
	_menus.append("%s → %s" % [titulo, opcoes[i].texto if i >= 0 else "(nada)"])
	return i


func _achar(opcoes: Array, indices: Array, palavras: Array) -> int:
	for p in palavras:
		for i in indices:
			if String(opcoes[i].texto).to_lower().contains(p):
				return i
	return -1
