extends RefCounted
## Base dos roteiros de ocorrência. Um roteiro monta a cena, diz que opções cada pessoa oferece (opcoes)
## e o que acontece em cada escolha (escolheu). Guarda em oc.dados só o que precisa sobreviver a um save.
##
## Todo roteiro define: const VARIACOES {nome: peso}, const DESPACHOS {nome: fala do COPOM},
## montar(), opcoes(quem) -> Array, escolheu(quem, o). Opcionais: ao_chegar, minuto, ao_abordado, ao_escapar...
## Todo auxiliar é inofensivo depois de `acabou`; assim um await que volta tarde não faz estrago.

const Interativo := preload("res://comum/componentes/interativo.gd")
const NOMES_M := ["Anderson", "Cláudio", "Edson", "Fábio", "Gilberto", "Hélio", "Igor", "Jonas", "Leandro", "Márcio",
	"Nelson", "Otávio", "Paulo", "Rafael", "Sérgio", "Tiago", "Vagner", "Wesley", "Danilo", "Renato"]
const NOMES_F := ["Adriana", "Beatriz", "Cristina", "Denise", "Eliane", "Fernanda", "Gisele", "Helena", "Ivone",
	"Juliana", "Lúcia", "Márcia", "Neide", "Patrícia", "Rosana", "Simone", "Tânia", "Vera", "Aline", "Sônia"]
const SOBRENOMES := ["Almeida", "Barbosa", "Campos", "Dias", "Esteves", "Ferreira", "Gomes", "Lima", "Moraes",
	"Nogueira", "Oliveira", "Pereira", "Ramos", "Santana", "Teixeira", "Vieira", "Tanaka", "Rossi", "Nakamura", "Haddad"]
## Opções que fecham a ocorrência, da mais simples à mais pesada.
const ENCERRAM := ["fim", "encerrar", "nada", "liberar", "fugiu", "termo", "conduzir", "prender"]
const VOZ_ATE := 18.0 ## daqui para longe a pessoa não mostra legenda sozinha (populacao/npc.gd)
const FORCAS := ["nenhuma", "algemas", "fisica", "disparo"]

var dono: Node
var oc: Dictionary
var d: Dictionary
var rng := RandomNumberGenerator.new()
## id -> {id, nome, rotulo, ficha, no, alca, pos, papel, fala, feitos, situacao, coisa, bo}
## situacao: normal, contido, detido, fugindo, reagindo, ferido, morto, fora
var atores := {}
var carros: Array[Node3D] = []
## Anotações da cena que não vão para o save (a cena recomeça da chegada ao carregar).
var nota := {}
## 0 no prazo, 1 atrasado, 2 muito atrasado.
var atraso := 0
var apoio := false
var ocupado := false
var acabou := false
## Só para testes: Callable(titulo, opcoes) -> int responde no lugar da tela.
var piloto := Callable()

## O que procurar na rua, quando a vítima já descreveu o autor. Repetido no objetivo enquanto a busca valer.
var pista := ""

var _eixo := Vector3.RIGHT
var _objetivo_novo := false


func preparar(o_dono: Node, o_oc: Dictionary) -> void:
	dono = o_dono
	oc = o_oc
	d = oc.dados
	rng.seed = int(d.semente)
	atraso = int(d.atraso)
	d.marcas = []
	d.caderneta = []
	d.excessos = 0
	d.detidos = []
	d.erase("forca_legitima")
	d.fatos = {"forca": "nenhuma", "objetos": [], "iscas": [], "envolvidos": [], "natureza": oc.natureza,
		"alternativas": [], "chegada": "andamento", "providencia": "orientado", "historico": "", "exagero": ""}
	# A calçada corre no sentido em que dá para andar 4 m e continuar nela.
	var ao_longo_x: float = Mundo.calcada_perto(oc.pos + Vector3.RIGHT * 4.0).distance_to(oc.pos)
	var ao_longo_z: float = Mundo.calcada_perto(oc.pos + Vector3.BACK * 4.0).distance_to(oc.pos)
	_eixo = Vector3.RIGHT if ao_longo_x >= ao_longo_z else Vector3.BACK


# --- O que cada roteiro redefine ---

func montar() -> void:
	pass


func opcoes(_quem: String) -> Array:
	return []


func escolheu(_quem: String, _o: String) -> void:
	pass


func ao_chegar() -> void:
	pass


## Chamado a cada minuto de jogo depois da chegada, fora de conversa.
func minuto(_desde_chegada: int) -> void:
	pass


## r = retorno de Abordagem.abordar. A detenção já foi registrada quando isto é chamado.
func ao_abordado(quem: String, r: Dictionary) -> void:
	if papel(quem) != "suspeito" and r.get("decisao", "") == "liberado":
		marcar("tecnica", -4, "Abordou %s sem necessidade" % nome(quem))


func ao_escapar(_quem: String) -> void:
	pass


## Redefina quando a detenção (por conversa ou contenção) muda a cena.
func depois_de_deter(_quem: String) -> void:
	pass


## Pessoa da cena morta. Quem pune é o combate; aqui é o rumo da história.
func ao_morrer(quem: String) -> void:
	concluir(35 if d.get("forca_legitima", false) else 0,
		"%s morreu na ocorrência. O local fica preservado para a perícia." % nome(quem), "preservado")


## Motivo legítimo para abordar esta pessoa: {"motivo", "fundada", "autor", "infracao"}.
func motivo_abordagem(_quem: String) -> Dictionary:
	return {"motivo": oc.natureza, "fundada": false, "autor": false, "infracao": ""}


# --- Flagrante: a mesma cena, antes de ser do jogador (rua.gd) ---

## Pessoas no lugar e ninguém fazendo nada ainda. Redefina para pôr cada um onde estava antes do fato.
func antes_do_flagrante() -> void:
	for id: String in atores:
		atores[id].alca.ativo = false
		animar(id, "parado")


## O fato acontece à vista do jogador. Redefina e chame super().
func comecar_flagrante() -> void:
	for id: String in atores:
		atores[id].alca.ativo = true


## Ninguém interveio a tempo: o autor vai embora, uma vez só.
func fim_do_flagrante() -> void:
	if not acabou and not nota.has("ninguem_veio"):
		nota.ninguem_veio = true
		autor_vai_embora()


func autor_vai_embora() -> void:
	pass


## Corre sem aviso nem objetivo: o jogador ainda pode nem ter visto.
func correr_daqui(quem: String, de: Vector3) -> void:
	if existe(quem) and atores[quem].situacao == "normal" and valido(atores[quem].no):
		atores[quem].situacao = "fugindo"
		atores[quem].alca.texto = "Segurar " + atores[quem].nome
		atores[quem].no.fugir_de(de)


# --- Montagem da cena ---

## Ponto da calçada a `ao_longo` metros do centro da ocorrência.
func ponto(ao_longo: float, para_o_lado := 0.0) -> Vector3:
	var p: Vector3 = Mundo.calcada_perto(oc.pos + _eixo * ao_longo)
	return p + _eixo.cross(Vector3.UP) * para_o_lado


## Vaga na beira da rua, com o carro alinhado à via.
func vaga(ao_longo: float) -> Transform3D:
	var c := ponto(ao_longo)
	var lado := _eixo.cross(Vector3.UP)
	if _distancia_da_via(c + lado) > _distancia_da_via(c - lado):
		lado = -lado
	# Mão direita: com a rua à esquerda de quem dirige, o carro aponta para UP × lado.
	return Transform3D(Basis.looking_at(lado.cross(Vector3.UP)), Vector3(c.x, 0.05, c.z) + lado * 2.8)


## Ponto com nome do lugar do caso (Mundo.pontos_do_lugar), a `afastado` metros dele, no piso.
func no_lugar(qual: String, afastado := Vector3.ZERO) -> Vector3:
	var p: Vector3 = Mundo.pontos_do_lugar(d.lugar).get(qual, oc.pos) + afastado
	return Vector3(p.x, Mundo.altura_piso(p), p.z)


## Vagas livres de dentro do lugar do caso, da mais perto para a mais longe da entrada.
func vagas_livres() -> Array[Transform3D]:
	var l := Mundo.vagas_do_lugar(d.lugar).filter(func(t: Transform3D) -> bool: return Veiculos.lugar_livre(t.origin, 2.0))
	l.sort_custom(func(a: Transform3D, b: Transform3D) -> bool: return a.origin.distance_to(oc.pos) < b.origin.distance_to(oc.pos))
	return l


func _distancia_da_via(p: Vector3) -> float:
	var melhor := INF
	if _eixo == Vector3.BACK:
		for r in Dados.mapa().ruas.norte_sul:
			melhor = minf(melhor, absf(p.x - r.x))
	else:
		for r in Dados.mapa().ruas.leste_oeste:
			melhor = minf(melhor, absf(p.z - r.z))
	return melhor


func pessoa(id: String, o_papel: String, onde: Vector3, dados := {}) -> Dictionary:
	var daqui := _do_lugar(dados.get("funcao", ""), onde)
	if daqui != null:
		return _emprestar(id, o_papel, daqui, dados)
	var f: Dictionary = Populacao.nova_ficha(o_papel)
	f.genero = dados.get("genero", "m" if rng.randf() < 0.5 else "f")
	var lista: Array = NOMES_M if f.genero == "m" else NOMES_F
	f.nome = "%s %s" % [lista[rng.randi() % lista.size()], SOBRENOMES[rng.randi() % SOBRENOMES.size()]]
	f.idade = rng.randi_range(22, 60)
	f.temperamento = "calmo"
	f.procurado = false
	f.armado = ""
	for k in ["nome", "idade", "temperamento", "cooperacao", "armado", "itens", "embriaguez", "procurado", "motivo_procurado",
			"antecedentes", "reacao_forcada", "funcao"]:
		if dados.has(k):
			f[k] = dados[k]
	var no: Node3D = Populacao.criar(f, onde, "ocorrencia")
	var a := _novo_ator(id, onde, dados)
	a.ficha = f
	a.nome = f.nome
	a.no = no
	a.papel = o_papel
	a.bo = dados.get("bo", [])
	if no and dados.has("animar"):
		no.animar(dados.animar)
	_pendurar(a)
	return a


## Quem já trabalha ou joga ali (ficha.funcao) entra na história em vez de aparecer um segundo igual.
func _do_lugar(funcao: String, onde: Vector3) -> Node3D:
	if funcao == "":
		return null
	for n: Node3D in Populacao.no_lugar(d.lugar):
		if n.ficha.get("funcao", "") == funcao and n.dono != "ocorrencia" and n.global_position.distance_to(onde) < 40.0 \
				and not n.estado in ["caido", "morto", "fugindo", "agredindo"]:
			return n
	return null


func _emprestar(id: String, o_papel: String, no: Node3D, dados: Dictionary) -> Dictionary:
	for k in ["temperamento", "cooperacao", "embriaguez", "itens"]:
		if dados.has(k):
			no.ficha[k] = dados[k]
	no.dono = "ocorrencia"
	no.parar()
	var a := _novo_ator(id, no.global_position, dados)
	a.ficha = no.ficha
	a.nome = no.ficha.nome
	a.no = no
	a.papel = o_papel
	a.bo = dados.get("bo", [])
	if dados.has("animar"):
		no.animar(dados.animar)
	_pendurar(a)
	return a


## Coisa com que se interage (portão, carro, chão). Se `em` for dado, a alça acompanha esse nó.
func coisa(id: String, rotulo: String, onde: Vector3, em: Node3D = null) -> Dictionary:
	var a := _novo_ator(id, onde, {"rotulo": rotulo})
	a.coisa = true
	a.no = em
	_pendurar(a)
	return a


func _novo_ator(id: String, onde: Vector3, dados: Dictionary) -> Dictionary:
	var a := {"id": id, "nome": "", "rotulo": dados.get("rotulo", ""), "ficha": {}, "no": null, "alca": null, "pos": onde,
		"papel": "", "procurado_na_rua": dados.get("procurado_na_rua", false), "fala": dados.get("fala", ""), "feitos": {}, "situacao": "normal", "coisa": false, "bo": []}
	atores[id] = a
	return a


func _pendurar(a: Dictionary) -> void:
	var alca := Interativo.new()
	alca.raio = 1.1 if not a.coisa else 1.8
	alca.texto = a.rotulo if a.coisa else "Falar com " + (a.rotulo if a.rotulo != "" else a.nome)
	alca.acionado.connect(_acionado.bind(a.id))
	if a.no:
		a.no.add_child(alca)
		alca.position = Vector3.UP
	else:
		Jogo.principal.pessoas.add_child(alca)
		alca.global_position = a.pos + Vector3.UP
	a.alca = alca


func _acionado(_jogador: Node3D, quem: String) -> void:
	conversar(quem)


func carro(tipo: String, onde: Transform3D, ficha: Dictionary) -> Node3D:
	var v: Node3D = Veiculos.criar(tipo, onde, ficha)
	if v:
		carros.append(v)
	return v


# --- Conversa ---

## Opção de menu; {} (descartada) quando a condição falha ou já foi usada.
func op(quem: String, id: String, texto: String, cond := true, dica := "", repete := false) -> Dictionary:
	if not cond or (not repete and feito(quem, id)):
		return {}
	return {"id": id, "texto": texto, "dica": dica}


## Marca a opção como arriscada: a dica avisa antes e o próximo passo nunca a sugere.
func risco(o: Dictionary, dica: String, quando := true) -> Dictionary:
	if quando and not o.is_empty():
		o.dica = "Risco: " + dica
		o.risco = true
	return o


func opcoes_de(quem: String) -> Array:
	if acabou or not existe(quem):
		return []
	var l: Array = []
	match atores[quem].situacao:
		"fugindo":
			l = [op(quem, "_segurar", "Segurar pelo braço", true, "", true)]
		"reagindo":
			l = [op(quem, "_segurar", "Partir para a contenção", true, "", true)]
		"contido":
			l = [op(quem, "_algemar", "Algemar e dar voz de prisão", true, "", true)]
		"normal", "ferido":
			l = opcoes(quem)
	return l.filter(func(o: Dictionary) -> bool: return not o.is_empty())


func conversar(quem: String) -> void:
	if ocupado or acabou or not existe(quem) or Abordagem.em_andamento:
		return
	ocupado = true
	var fez := false
	var a: Dictionary = atores[quem]
	if a.no and not a.coisa and Jogo.jogador:
		a.no.olhar_para(Jogo.jogador.global_position)
	while not acabou and existe(quem):
		var lista := opcoes_de(quem)
		if lista.is_empty():
			if a.fala != "":
				Interface.legenda(titulo(quem), a.fala)
			break
		var i := 0
		var direto: bool = a.coisa and lista.size() == 1
		if not direto:
			i = await perguntar(titulo(quem), a.fala, lista, 0.0, true)
		if i < 0 or i >= lista.size() or not existe(quem):
			break
		var antes: String = a.situacao
		a.feitos[lista[i].id] = true
		fez = true
		_objetivo_novo = false
		await _executar(quem, lista[i].id)
		if direto or a.situacao != antes:
			break
	ocupado = false
	if fez and not _objetivo_novo:
		indicar()


## Escreve no objetivo o próximo passo.
func indicar() -> void:
	if acabou:
		return
	var p := proximo_passo()
	if not p.is_empty():
		objetivo(p[0], p[1])


## [texto, lugar ou null], ou [] quando não há o que sugerir. Primeiro o que falta fazer, depois a busca, por fim encerrar.
## Não aponta quem está sendo procurado: achar a pessoa certa é do jogador.
func proximo_passo() -> Array:
	var falta: Array = []
	var fecho: Array = []
	var buscando := false
	for id: String in atores:
		if not existe(id) or detido(id):
			continue
		var a: Dictionary = atores[id]
		match a.situacao:
			"fugindo":
				return ["%s está fugindo. Corra e segure." % a.nome, null]
			"reagindo":
				return ["%s partiu para cima. Contenha." % a.nome, null]
			"contido":
				return ["Algeme %s." % a.nome, onde_esta(id)]
		if a.procurado_na_rua and a.feitos.is_empty():
			buscando = true
			continue
		for o: Dictionary in opcoes_de(id):
			if o.id == "abordar":
				continue
			var peso := ENCERRAM.find(o.id)
			if peso >= 0:
				peso += 100 if o.get("risco", false) else 0
				if fecho.is_empty() or peso < fecho[0]:
					fecho = [peso, id, o.texto]
			elif not o.get("risco", false):
				peso = _urgencia(id)
				if falta.is_empty() or peso < falta[0]:
					falta = [peso, id, o.texto]
	if not falta.is_empty():
		return ["Próximo passo: %s." % _passo(falta[1], falta[2]), onde_esta(falta[1])]
	if buscando and pista != "":
		return [pista + ("" if fecho.is_empty() else " Se não achar, volte e encerre."), ponto(0.0)]
	if not fecho.is_empty():
		return ["Já dá para decidir: %s." % _passo(fecho[1], fecho[2]), onde_esta(fecho[1])]
	return []


func _passo(quem: String, texto: String) -> String:
	var t := texto.trim_suffix(".")
	return t if atores[quem].coisa else "%s. %s" % [titulo(quem), t]


## O lugar e o carro vêm primeiro (sinalizar, placa), depois a vítima, os outros e, por último, o suspeito.
func _urgencia(quem: String) -> int:
	if atores[quem].coisa:
		return 0
	return {"vitima": 1, "suspeito": 3}.get(papel(quem), 2)


## Onde a pessoa ou a coisa está agora.
func onde_esta(quem: String) -> Vector3:
	var a: Dictionary = atores[quem]
	return a.no.global_position if valido(a.no) else a.pos


func _executar(quem: String, o: String) -> void:
	match o:
		"_segurar":
			fatos_forca("fisica")
			if await _dominar(quem):
				atores[quem].situacao = "contido"
				if atores[quem].no:
					atores[quem].no.parar()
			else:
				escapou(quem)
		"_algemar":
			deter(quem)
			await depois_de_deter(quem)
		_:
			await escolheu(quem, o)


func perguntar(o_titulo: String, texto: String, ops: Array, segundos := 0.0, cancelavel := false) -> int:
	if acabou:
		return -1
	var r := -1
	if piloto.is_valid():
		await dono.get_tree().process_frame
		if not acabou:
			r = piloto.call(o_titulo, ops)
	else:
		r = await Interface.escolher(o_titulo, texto, ops, segundos, cancelavel)
	return -1 if acabou else r


func falar(quem: String, texto: String) -> void:
	if acabou or not atores.has(quem):
		return
	var a: Dictionary = atores[quem]
	a.fala = texto
	anotar("%s: “%s”" % [titulo(quem), texto])
	var segundos := clampf(texto.length() / 16.0, 3.0, 9.0)
	if a.coisa or not valido(a.no) or a.no.estado in ["caido", "morto"] or Jogo.jogador == null \
			or Jogo.jogador.global_position.distance_to(a.no.global_position) >= VOZ_ATE:
		Interface.legenda(titulo(quem), texto, segundos)
		return
	# De perto, a legenda sai pela própria pessoa, uma vez só, com nome e papel: "Tânia Teixeira, solicitante".
	var antes: Variant = a.no.ficha.get("rotulo")
	a.no.ficha.rotulo = titulo(quem)
	a.no.falar(texto, segundos)
	if antes == null:
		a.no.ficha.erase("rotulo")
	else:
		a.no.ficha.rotulo = antes


func animar(quem: String, anim: String) -> void:
	if existe(quem) and valido(atores[quem].no):
		atores[quem].no.animar(anim)


func andar_ate(quem: String, onde: Vector3, correndo := false) -> void:
	if existe(quem) and valido(atores[quem].no):
		atores[quem].no.ir_para(onde, correndo)


func objetivo(texto: String, onde: Variant = null) -> void:
	if not acabou:
		_objetivo_novo = true
		Interface.definir_objetivo(texto, onde)


func aviso(texto: String, tipo := "info") -> void:
	if not acabou:
		Interface.notificar(texto, tipo)


# --- Consultas ---

func existe(quem: String) -> bool:
	if not atores.has(quem):
		return false
	var a: Dictionary = atores[quem]
	return not a.situacao in ["fora", "morto"] and (a.no == null or valido(a.no))


## Ainda faz parte da história, mesmo que o corpo já tenha sido removido da rua.
func _presente(quem: String) -> bool:
	return atores.has(quem) and not atores[quem].situacao in ["fora", "morto"]


func valido(no: Variant) -> bool:
	return is_instance_valid(no)


func feito(quem: String, o: String) -> bool:
	return atores.has(quem) and atores[quem].feitos.has(o)


func nome(quem: String) -> String:
	return atores[quem].nome if atores.has(quem) else ""


func titulo(quem: String) -> String:
	var a: Dictionary = atores[quem]
	if a.coisa:
		return a.rotulo
	return a.nome if a.rotulo == "" else "%s, %s" % [a.nome, a.rotulo]


func papel(quem: String) -> String:
	return atores[quem].papel if atores.has(quem) else ""


func detido(quem: String) -> bool:
	return atores.has(quem) and atores[quem].situacao == "detido"


func id_do_no(no: Node) -> String:
	for id in atores:
		if valido(atores[id].no) and atores[id].no == no and not atores[id].coisa:
			return id
	return ""


func variacao() -> String:
	return d.variacao


func sortear(lista: Array) -> Variant:
	return lista[rng.randi() % lista.size()]


## Sorteio influenciado por comunicação do policial, estresse e temperamento de quem ouve.
func convence(quem: String, base: float) -> bool:
	if acabou or not atores.has(quem):
		return false
	var f: Dictionary = atores[quem].ficha
	var p := base + (Vida.atributo("comunicacao") - 30.0) * 0.4 + (float(f.get("cooperacao", 60.0)) - 60.0) * 0.3
	p -= maxf(0.0, Vida.estresse - 60.0) * 0.4 + float(f.get("embriaguez", 0.0)) * 15.0
	p += float({"folgado": -12, "agressivo": -18, "nervoso": -5, "assustado": 5}.get(f.get("temperamento", "calmo"), 5))
	return rng.randf() * 100.0 < clampf(p, 5.0, 97.0)


## Quanto a equipe ajuda na contenção, de 0 a 1.
func equipe() -> float:
	var n: float = Quartel.apoio_da_equipe()
	return minf(1.0, n + (0.4 if apoio else 0.0))


# --- Fatos e nota ---

func marcar(item: String, delta: int, texto: String) -> void:
	if acabou:
		return
	for m in d.marcas:
		if m.texto == texto:
			return
	d.marcas.append({"item": item, "delta": delta, "texto": texto})


## O policial anota sozinho o que ouviu; a caderneta aparece ao lado do BO.
func anotar(texto: String) -> void:
	if d.caderneta.any(func(n: Dictionary) -> bool: return n.t == texto):
		return
	d.caderneta.append({"h": Relogio.texto_hora(), "t": texto})
	if d.caderneta.size() > 14:
		d.caderneta.pop_front()


func excesso(texto: String) -> void:
	if acabou:
		return
	d.excessos = int(d.excessos) + 1
	marcar("tecnica", -10, texto)


func fatos_forca(qual: String) -> void:
	if FORCAS.find(qual) > FORCAS.find(d.fatos.forca):
		d.fatos.forca = qual


func arrecadar(objeto: String) -> void:
	if not acabou and not d.fatos.objetos.has(objeto):
		d.fatos.objetos.append(objeto)


# --- Ações com pessoas ---

## Abordagem completa. O desfecho chega em ao_abordado, pelo sinal, igual ao da tecla F.
func abordar(quem: String) -> void:
	if acabou or not existe(quem) or not valido(atores[quem].no):
		return
	await Abordagem.abordar(atores[quem].no, contexto(quem))


func contexto(quem: String) -> Dictionary:
	var c := motivo_abordagem(quem)
	c.ocorrencia = oc
	c.papel = papel(quem)
	return c


func receber_abordagem(quem: String, r: Dictionary) -> void:
	if acabou or not existe(quem) or detido(quem):
		return
	d.excessos = int(d.excessos) + int(r.get("excessos", 0))
	for e in r.get("excessos_lista", []):
		marcar("tecnica", -8, str(e.get("texto", "Excesso na abordagem")))
	match r.get("avaliacao", ""):
		"correta":
			marcar("tecnica", 10, "Abordagem bem conduzida")
		"omissa":
			marcar("tecnica", -8, "A abordagem deixou passar coisa importante")
	for x in r.get("achados", []):
		var item: String = x.get("nome", "") if x is Dictionary else str(x)
		if item != "" and (not x is Dictionary or x.get("ilicito", true)):
			arrecadar(item)
	match r.get("decisao", ""):
		"detido":
			deter(quem)
		"fugiu":
			escapou(quem)
			return
		"luta":
			fatos_forca("fisica")
			atores[quem].situacao = "contido"
	_objetivo_novo = false
	ao_abordado(quem, r)
	if not ocupado and not _objetivo_novo:
		indicar()


## Voz de prisão a quem já está à frente, sem a abordagem completa. Devolve true se ficou detido.
func voz_de_prisao(quem: String) -> bool:
	if acabou or not existe(quem):
		return false
	var a: Dictionary = atores[quem]
	if not convence(quem, 72.0 + equipe() * 20.0):
		falar(quem, sortear(["Preso? Eu não vou a lugar nenhum!", "Tira a mão de mim!", "Você não vai me levar, não."]))
		var i := await perguntar(titulo(quem), a.fala, [
			{"id": "explicar", "texto": "Falar baixo, explicar a prisão e os direitos", "dica": "Demora mais e costuma evitar a força."},
			{"id": "segurar", "texto": "Segurar e algemar já", "dica": "Pode virar luta."},
			{"id": "cercar", "texto": "Recuar um passo e esperar a equipe cercar", "dica": "Depende da equipe."}], 15.0)
		if acabou or not existe(quem):
			return false
		var cedeu := false
		if i == 0:
			cedeu = convence(quem, 75.0)
			if cedeu:
				marcar("comunicacao", 10, "Convenceu o detido a se entregar na conversa")
		elif i == 2:
			cedeu = rng.randf() < 0.45 + equipe() * 0.5
			if cedeu:
				marcar("tecnica", 6, "Usou a equipe para evitar luta")
		if not cedeu:
			fatos_forca("fisica")
			if not await _dominar(quem):
				escapou(quem)
				return false
	if acabou or not existe(quem):
		return false
	deter(quem)
	return true


func _dominar(quem: String) -> bool:
	if not valido(atores[quem].no):
		return rng.randf() < 0.5 + equipe() * 0.4
	var r: String = await Combate.lutar(atores[quem].no)
	return not acabou and r == "venceu" and existe(quem)


## Homem com faca ouve a ordem: larga, corre, parte para cima ou continua parado. `chance`: de não ficar parado.
func testar_rendicao(quem: String, rendeu: bool, chance: float) -> void:
	if not existe(quem):
		return
	if rendeu:
		nota.largou = true
		falar(quem, "Larguei! Larguei a faca! Não atira!")
		if valido(atores[quem].no):
			atores[quem].no.render()
		objetivo("Ele se rendeu. Algeme e depois cuide da vítima.", onde_esta(quem))
	elif rng.randf() < chance:
		if atores[quem].ficha.temperamento == "agressivo" and valido(atores[quem].no):
			falar(quem, "Vem, então!")
			reagir(quem)
		else:
			falar(quem, "Não vão me pegar, não!")
			fugir(quem)
	else:
		falar(quem, "Fica longe! Não sei o que eu faço, hein!")


func deter(quem: String) -> void:
	if acabou or not existe(quem) or detido(quem):
		return
	var a: Dictionary = atores[quem]
	a.situacao = "detido"
	if valido(a.no):
		if not a.no.algemado:
			a.no.algemar()
		# Vem junto enquanto o policial volta à vítima: preso longe dali, ficaria para trás e se perderia.
		if Jogo.jogador:
			a.no.seguir(Jogo.jogador)
	fatos_forca("algemas")
	d.detidos.append({"id": quem, "nome": a.nome, "ficha": a.ficha, "estado": "comigo"})
	a.alca.ativo = false


func fugir(quem: String) -> void:
	if acabou or not existe(quem):
		return
	var a: Dictionary = atores[quem]
	a.situacao = "fugindo"
	a.alca.texto = "Segurar " + a.nome
	aviso("%s está fugindo." % a.nome, "ruim")
	if valido(a.no):
		a.no.fugir_de(Jogo.jogador.global_position)
	if not ocupado:
		indicar()


func reagir(quem: String) -> void:
	if acabou or not existe(quem):
		return
	atores[quem].situacao = "reagindo"
	atores[quem].alca.texto = "Conter " + nome(quem)
	if valido(atores[quem].no):
		atores[quem].no.agredir(Jogo.jogador)
	if not ocupado:
		indicar()


## A pessoa some da história sem ter sido detida.
func escapou(quem: String) -> void:
	if acabou or not _presente(quem):
		return
	sair(quem)
	ao_escapar(quem)


## A pessoa vai embora e volta a ser um pedestre qualquer.
func sair(quem: String) -> void:
	if not _presente(quem):
		return
	var a: Dictionary = atores[quem]
	a.situacao = "fora"
	if valido(a.alca):
		a.alca.queue_free()
	if valido(a.no) and not a.coisa:
		_largar(a.no)


## Fora da história ninguém continua atacando nem parado de mãos na cabeça.
func _largar(no: Node3D) -> void:
	if no.estado == "agredindo":
		no.fugir_de(Jogo.jogador.global_position if Jogo.jogador else no.global_position)
	elif no.estado == "rendido" and not no.algemado:
		no.soltar()
	Populacao.liberar(no)


func socorrer(quem: String) -> void:
	if acabou or nota.has("samu"):
		return
	nota.samu = Relogio.minutos + rng.randi_range(7, 14)
	d.fatos.socorro = true
	marcar("tecnica", 12, "Acionou o socorro")
	Copom.transmitir("Viatura", "COPOM, solicito SAMU em %s. Uma vítima consciente." % oc.endereco)
	falar(quem, "Obrigado. Tá doendo, mas dá para esperar.")


# --- Andamento (chamados por ocorrencias.gd) ---

func bater(desde_chegada: int) -> void:
	if acabou:
		return
	if nota.has("samu") and Relogio.minutos >= nota.samu and not nota.has("samu_chegou"):
		nota.samu_chegou = true
		aviso("O SAMU chegou e assumiu o atendimento.", "bom")
	if not ocupado and not Abordagem.em_andamento:
		minuto(desde_chegada)


## Quem fugiu e abriu distância sumiu de vez; quem reagiu e caiu pode ser algemado.
func vigiar() -> void:
	if acabou or ocupado or Jogo.jogador == null or Abordagem.em_andamento:
		return
	for id in atores.keys():
		var a: Dictionary = atores[id]
		if not a.situacao in ["fugindo", "reagindo"]:
			continue
		if not valido(a.no) or a.no.global_position.distance_to(Jogo.jogador.global_position) > 70.0:
			escapou(id)
			return
		if a.situacao == "reagindo" and a.no.estado == "fugindo":
			a.situacao = "fugindo"
			a.alca.texto = "Segurar " + a.nome
		elif a.no.estado in ["rendido", "caido"] or a.situacao == "reagindo" and a.no.estado != "agredindo":
			# Caiu, se rendeu ou desistiu da briga.
			a.situacao = "contido"
			a.alca.texto = "Algemar " + a.nome
			indicar()


func pessoa_ferida(no: Node, autor: Node, ctx: Dictionary) -> void:
	var id := id_do_no(no)
	if id == "" or acabou or autor == null or autor != Jogo.jogador:
		return
	fatos_forca("disparo" if str(ctx.get("tipo", "")) in ["tiro", "bala", "pistola", "fuzil"] else "fisica")
	if ctx.has("legitimo"):
		d.forca_legitima = ctx.legitimo
		if not ctx.legitimo:
			excesso("Usou força sem necessidade contra " + nome(id))


func pessoa_morta(no: Node, autor: Node, ctx: Dictionary) -> void:
	pessoa_ferida(no, autor, ctx)
	var id := id_do_no(no)
	if id != "" and not acabou:
		atores[id].situacao = "morto"
		ao_morrer(id)


## Fecha a cena. `providencia`: ver Bo.PROVIDENCIAS. Com detidos, vale sempre "conduzido".
## extra: natureza, alternativas, chegada, historico, exagero, iscas (tudo vai para o BO).
func concluir(valor: int, texto: String, providencia: String, extra := {}) -> void:
	if acabou:
		return
	d.desfecho = clampi(valor, 0, 100)
	d.texto_desfecho = texto
	d.fatos.merge(extra, true)
	d.fatos.providencia = providencia if d.detidos.is_empty() else "conduzido"
	if d.fatos.historico == "":
		d.fatos.historico = texto
	d.fatos.envolvidos = []
	for id in atores:
		var a: Dictionary = atores[id]
		if not a.bo.is_empty() and d.fatos.envolvidos.size() < 4:
			d.fatos.envolvidos.append({"nome": a.nome, "papeis": a.bo})
	acabou = true
	dono.cena_concluida()


## Remove a cena. Devolve os nós dos detidos (id -> nó), que passam para a condução.
func limpar(manter_detidos: bool) -> Dictionary:
	acabou = true
	var presos := {}
	for id in atores:
		var a: Dictionary = atores[id]
		if valido(a.alca):
			a.alca.queue_free()
		if a.coisa or not valido(a.no):
			continue
		if manter_detidos and a.situacao == "detido":
			presos[id] = a.no
		elif a.situacao != "fora":
			_largar(a.no)
			a.situacao = "fora"
	return presos
