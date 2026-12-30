extends RefCounted
## Colegas: quem trabalha em cada turno, o que dizem e como a relação anda.
## A relação em si mora em Carreira ("colega_<id>"); aqui ficam favores, empréstimos e memória de falas.

const ESPERA_CONVERSA := 40 ## minutos de jogo entre duas conversas com a mesma pessoa
const EMPRESTIMO := 40
const RELACAO_RUIM := -25.0
const RELACAO_BOA := 40.0
const TEMPERAMENTO_NPC := {"calmo": "calmo", "certinho": "calmo", "brincalhao": "calmo", "ranzinza": "calmo",
	"nervoso": "nervoso"}

var ultima_conversa := {} ## id -> minuto
var ultimo_favor := -99999
var devendo := {} ## id -> quantos turnos a pessoa deve ao jogador
var emprestimos: Array = [] ## [{"id", "valor", "volta": minuto}]
var _recentes: Array = []


func zerar() -> void:
	ultima_conversa = {}
	ultimo_favor = -99999
	devendo = {}
	emprestimos = []
	_recentes = []


static func todos() -> Array:
	return Dados.ler("res://quartel/dados/colegas.json").colegas


static func colega(id: String) -> Dictionary:
	for c: Dictionary in todos():
		if c.id == id:
			return c
	return {}


static func chamado(id: String) -> String:
	var c := colega(id)
	return "%s %s" % [c.grad, c.guerra] if not c.is_empty() else id


static func relacao(id: String) -> float:
	return Carreira.relacao("colega_" + id)


static func mudar(id: String, delta: float) -> void:
	Carreira.mudar_relacao("colega_" + id, delta)


## Início do turno que a pessoa está cumprindo neste minuto, ou -1 se está de folga.
static func turno_de(c: Dictionary, minuto: int) -> int:
	var h: Array = Quartel.ESCALAS[c.escala]
	var ciclo: int = (h[0] + h[1]) * 60
	var desde: int = minuto - (7 + int(c.desloc)) * 60
	var no_ciclo := posmod(desde, ciclo)
	return minuto - no_ciclo if no_ciclo < h[0] * 60 else -1


## Lugares da viatura que sobram para os colegas, conforme a função do jogador.
static func vagas(funcao_jogador: String) -> Array:
	match funcao_jogador:
		"P3":
			return ["encarregado", "motorista", "P2"]
		"P2":
			return ["encarregado", "motorista", "P3"]
		"motorista":
			return ["encarregado", "P2"]
		"rocam":
			return ["parceiro"]
		_:
			return ["motorista", "P2"]


## Equipe do turno. O mesmo turno devolve sempre a mesma gente.
static func montar_equipe(turno: Dictionary, funcao_jogador: String) -> Array:
	var ordem := todos().filter(func(c): return c.id != turno.get("colega", ""))
	ordem.sort_custom(func(a, b): return hash("%s%d" % [a.id, turno.inicio]) < hash("%s%d" % [b.id, turno.inicio]))
	var de_servico := ordem.filter(func(c): return turno_de(c, turno.inicio) >= 0)
	# Quem está de folga só entra (em permuta) quando falta gente.
	var fila: Array = de_servico + ordem.filter(func(c): return turno_de(c, turno.inicio) < 0)
	var r := []
	for f: String in vagas(funcao_jogador):
		var escolhido := {}
		for c: Dictionary in fila:
			if (f == "motorista" and not c.motorista) or (f == "encarregado" and c.grad == "Sd"):
				continue
			if escolhido.is_empty() or (f == "encarregado" and _antiguidade(c) > _antiguidade(escolhido) \
					and de_servico.has(c)):
				escolhido = c
		fila.erase(escolhido)
		r.append({"id": escolhido.id, "nome": chamado(escolhido.id), "posto_grad": escolhido.grad, "funcao": f,
			"temperamento": escolhido.temperamento, "permuta": not de_servico.has(escolhido)})
	return r


static func _antiguidade(c: Dictionary) -> int:
	return ["Sd", "Cb", "3º Sgt"].find(c.grad)


## Ficha para Populacao.criar.
static func ficha_corpo(id: String) -> Dictionary:
	var c := colega(id)
	var f: Dictionary = Populacao.nova_ficha("policial")
	f.merge({"id": absi(hash("colega_" + id)), "colega": id, "nome": c.nome, "nome_guerra": chamado(id), "idade": int(c.idade),
		"genero": c.genero, "papel": "policial", "temperamento": TEMPERAMENTO_NPC[c.temperamento], "procurado": false,
		"motivo_procurado": "", "antecedentes": [], "itens": [], "embriaguez": 0.0, "conhece_jogador": true}, true)
	return f


## Uma fala para a situação, no jeito da pessoa, sem repetir as últimas.
func fala(situacao: String, id: String, troca: Dictionary = {}) -> String:
	var c := colega(id)
	var proprias := []
	var gerais := []
	for f: Dictionary in Dados.ler("res://quartel/dados/falas.json").falas:
		if f.s != situacao or _recentes.has(f.x):
			continue
		if f.has("q"):
			if f.q.has(id):
				proprias.append(f.x)
		elif f.has("t"):
			if f.t.has(c.temperamento):
				proprias.append(f.x)
		else:
			gerais.append(f.x)
	var lista: Array = proprias if not proprias.is_empty() and (gerais.is_empty() or randf() < 0.7) else gerais
	if lista.is_empty():
		if _recentes.is_empty():
			return ""
		# Esgotou o repertório dessa situação: esquece a metade mais antiga e tenta de novo.
		_recentes = _recentes.slice(_recentes.size() / 2 + 1)
		return fala(situacao, id, troca)
	var x: String = lista.pick_random()
	_recentes.append(x)
	if _recentes.size() > 60:
		_recentes.pop_front()
	return x.format(troca)


func pode_conversar(id: String) -> bool:
	return Relogio.minutos - int(ultima_conversa.get(id, -99999)) >= ESPERA_CONVERSA


## Conversa completa com escolha do jogador. lugar: "viatura" ou "rancho".
func conversar(id: String, lugar: String) -> void:
	var quem := chamado(id)
	if not pode_conversar(id):
		Interface.legenda(quem, fala("ocupado", id))
		return
	ultima_conversa[id] = Relogio.minutos
	if relacao(id) <= RELACAO_RUIM and randf() < 0.6:
		await _acertar_os_ponteiros(id, quem)
		return
	if relacao(id) >= 5.0 and Relogio.minutos - ultimo_favor > 3 * Relogio.MINUTOS_DIA and randf() < 0.35:
		if await _favor(id, quem):
			return
	var c := colega(id)
	var opcoes: Array = Dados.ler("res://quartel/dados/falas.json").conversas.filter(func(v):
		return v.s.has(lugar) and (not v.has("t") or v.t.has(c.temperamento)) and not _recentes.has(v.x))
	if opcoes.is_empty():
		Interface.legenda(quem, fala(lugar, id))
		mudar(id, 1.0)
		return
	var v: Dictionary = opcoes.pick_random()
	_recentes.append(v.x)
	var i: int = await Interface.escolher(quem, v.x, v.o.map(func(o): return {"texto": o.x}))
	if i < 0 or i >= v.o.size() or Jogo.estado != Jogo.Estado.JOGANDO:
		return
	var o: Dictionary = v.o[i]
	mudar(id, float(o.d.get(c.temperamento, o.d.padrao)))
	if o.has("estresse"):
		Vida.mudar_estresse(o.estresse)
	if o.has("disciplina"):
		Vida.mudar_atributo("disciplina", o.disciplina)
	Vida.mudar_atributo("comunicacao", 0.1)
	Interface.legenda(quem, o.r)


## Relação ruim: dá para consertar, mas custa engolir o orgulho.
func _acertar_os_ponteiros(id: String, quem: String) -> void:
	var i: int = await Interface.escolher(quem, fala("atrito", id), [
		{"texto": "Você tem razão. Errei contigo."}, {"texto": "Vamos só trabalhar direito hoje."}, {"texto": "Problema seu."}])
	if Jogo.estado != Jogo.Estado.JOGANDO:
		return
	match i:
		0:
			mudar(id, 9.0)
			Vida.mudar_atributo("controle_emocional", 0.3)
			Interface.legenda(quem, "Tá certo. Vamos ver como fica daqui para frente.")
		1:
			mudar(id, 3.0)
			Interface.legenda(quem, "Isso eu topo.")
		2:
			mudar(id, -6.0)
			Vida.mudar_estresse(3.0)
			Interface.legenda(quem, "Era o que eu imaginava.")


func _favor(id: String, quem: String) -> bool:
	var lista: Array = Dados.ler("res://quartel/dados/falas.json").favores.duplicate()
	lista.shuffle()
	for f: Dictionary in lista:
		var turno := {}
		if f.tipo == "turno":
			turno = _turno_para_cobrir(id)
			if turno.is_empty():
				continue
		elif f.tipo == "dinheiro" and emprestimos.any(func(e): return e.id == id):
			continue
		ultimo_favor = Relogio.minutos
		var quando: String = Quartel.escala.texto_turno(turno) if not turno.is_empty() else ""
		var custo: int = {"dinheiro": EMPRESTIMO, "cafe": 6, "turno": 0}[f.tipo]
		var sem_saldo := "Você não tem esse dinheiro." if Vida.dinheiro < custo else ""
		var i: int = await Interface.escolher(quem, f.x.format({"quando": quando}),
			[{"texto": f.sim, "bloqueada": sem_saldo}, {"texto": f.nao}])
		if Jogo.estado != Jogo.Estado.JOGANDO:
			return true
		if i != 0 or (custo > 0 and not Vida.pagar(custo, "Favor para " + quem)):
			mudar(id, -1.0)
			Interface.legenda(quem, f.rn)
			return true
		match f.tipo:
			"dinheiro":
				emprestimos.append({"id": id, "valor": custo, "volta": Relogio.minutos + randi_range(6, 10) * Relogio.MINUTOS_DIA})
				mudar(id, 8.0)
			"cafe":
				mudar(id, 4.0)
			"turno":
				if Quartel.escala.acrescentar(turno.inicio, turno.fim, "patrulha", "cobertura"):
					Quartel.escala.extras.back().colega = id
					devendo[id] = int(devendo.get(id, 0)) + 1
					mudar(id, 10.0)
		Interface.legenda(quem, f.rs)
		return true
	return false


## Um turno de 12 h da pessoa, entre 2 e 9 dias, em que o jogador está livre com folga de descanso.
func _turno_para_cobrir(id: String) -> Dictionary:
	var c := colega(id)
	if Quartel.ESCALAS[c.escala][0] != 12:
		return {}
	var h := Relogio.minutos + 2 * Relogio.MINUTOS_DIA
	while h < Relogio.minutos + 9 * Relogio.MINUTOS_DIA:
		var i := turno_de(c, h)
		if i > Relogio.minutos + Relogio.MINUTOS_DIA and Quartel.escala.esta_livre(i - 8 * 60, i + 20 * 60):
			return {"inicio": i, "fim": i + 720}
		h += 6 * 60
	return {}


## Quem toparia cobrir este turno do jogador: deve favor ou gosta muito dele, e está de folga.
func quem_cobre(turno: Dictionary) -> Array:
	return todos().filter(func(c):
		return turno_de(c, turno.inicio) < 0 and turno_de(c, turno.fim - 1) < 0 \
			and (int(devendo.get(c.id, 0)) > 0 or relacao(c.id) >= 55.0)).map(func(c): return c.id)


func cobrar_cobertura(id: String) -> void:
	if int(devendo.get(id, 0)) > 0:
		devendo[id] -= 1
	else:
		mudar(id, -10.0)


func dia_passou() -> void:
	for e: Dictionary in emprestimos.duplicate():
		if Relogio.minutos >= e.volta:
			emprestimos.erase(e)
			Vida.receber(e.valor, "%s devolveu o empréstimo" % chamado(e.id))
			Interface.notificar("%s devolveu seus R$ %d." % [chamado(e.id), e.valor], "bom")
			mudar(e.id, 2.0)


## Colega de melhor relação numa equipe, ou "".
static func mais_proximo(equipe: Array) -> String:
	var melhor := ""
	for m: Dictionary in equipe:
		if melhor == "" or relacao(m.id) > relacao(melhor):
			melhor = m.id
	return melhor


func exportar() -> Dictionary:
	return {"ultima_conversa": ultima_conversa, "ultimo_favor": ultimo_favor, "devendo": devendo,
		"emprestimos": emprestimos, "recentes": _recentes}


func importar(d: Dictionary) -> void:
	zerar()
	if d.is_empty():
		return
	ultima_conversa = d.ultima_conversa
	ultimo_favor = d.ultimo_favor
	devendo = d.devendo
	emprestimos = d.emprestimos
	_recentes = d.recentes
