extends "res://testes/caso.gd"
## Abordagem com pessoas e carros falsos: cada desfecho, regras de equilíbrio e centenas de conversas sem travar.

const Conversa := preload("res://abordagem/conversa.gd")
const Fatos := preload("res://abordagem/fatos.gd")
const Falas := preload("res://abordagem/falas.gd")


class PessoaFalsa extends Node3D:
	var ficha := {}
	var estado := "andando"
	var saude := 100.0
	var algemado := false
	var veiculo: Node3D
	var resposta := "obedeceu"
	var luta := "rendido" ## como termina uma agressão: rendido, fugindo, caido
	var falas := 0
	var _tempo := 0.0

	func _physics_process(delta: float) -> void:
		_tempo += delta
		if estado == "fugindo":
			global_position += Vector3(3.0 * delta, 0, 0)
			if _tempo > 4.0:
				estado = "rendido" if resposta != "some" else "parado"
		elif estado == "agredindo" and _tempo > 1.0:
			estado = luta
			_tempo = 0.0

	func mandar_parar(_autor: Node3D) -> String:
		var r: String = ficha.get("reacao_forcada", "")
		if r == "":
			r = "fugiu" if resposta == "some" else resposta
		match r:
			"obedeceu": estado = "abordado"
			"fugiu": fugir_de(_autor)
			"reagiu": agredir(_autor)
		return r

	func ir_para(pos: Vector3, _correndo := false) -> void: global_position = pos
	func olhar_para(_pos: Vector3) -> void: pass
	func animar(_nome: String) -> void: pass
	func falar(_texto: String, _segundos := 3.0) -> void: falas += 1
	func render() -> void: estado = "rendido"
	func soltar() -> void: estado = "parado"
	func algemar() -> void:
		algemado = true
		estado = "algemado"
	func fugir_de(_de: Variant) -> void:
		estado = "fugindo"
		_tempo = 0.0
	func agredir(_quem: Node3D) -> void:
		estado = "agredindo"
		_tempo = 0.0


class CarroFalso extends Node3D:
	var ficha := {}
	var motorista: Node3D
	var tem_condutor := true
	var em_fuga := false
	var ordem := "obedeceu"
	var liberado := false
	var dono_pessoas: Node
	func parado() -> bool: return ordem == "obedeceu" and not em_fuga
	func abordado() -> bool: return false
	func mandar_encostar() -> String:
		em_fuga = ordem == "fugiu"
		return ordem
	func fugir_de(_de: Node3D) -> void: em_fuga = true
	func ficha_condutor() -> Dictionary: return ficha.condutor
	func liberar_abordagem() -> void: liberado = true
	func fazer_descer() -> Node3D:
		if motorista == null:
			var n := PessoaFalsa.new()
			n.ficha = ficha.condutor
			dono_pessoas.add_child(n)
			n.global_position = global_position + Vector3(1.5, 0, 0)
			motorista = n
			tem_condutor = false
		return motorista


## Responde aos menus por id. plano: ids em ordem; acabou o plano, tenta `depois`.
class Robo extends RefCounted:
	var plano: Array = []
	var depois: Array = ["decidir", "liberado"]
	var vistos: Array = []

	func responder(_titulo: String, _texto: String, opcoes: Array) -> int:
		var ids := opcoes.map(func(o: Dictionary) -> String: return str(o.get("id", "")) if o.get("bloqueada", "") == "" else "-")
		vistos.append_array(ids)
		for i in plano.size():
			if ids.has(plano[i]):
				var id: String = plano[i]
				plano.remove_at(i)
				return ids.find(id)
		for id in depois:
			if ids.has(id):
				return ids.find(id)
		return ids.find("Voltar") if ids.has("Voltar") else 0


var _robo: Robo
var _sinais := {"ini": 0, "fim": 0, "detido": 0, "ultimo": {}}


func _montar(ficha: Dictionary = {}, farda := true) -> PessoaFalsa:
	var j: Node3D = load("res://jogador/jogador.tscn").instantiate()
	add_child(j)
	j.set_physics_process(false) # não há chão neste cenário
	j.fardado = farda
	Jogo.jogador = j
	Jogo.estado = Jogo.Estado.JOGANDO
	Relogio.reiniciar(14, 0)
	for a in Vida.atributos:
		Vida.atributos[a] = 50.0
	Vida.estresse = 15.0
	Combate.armas_cauteladas = ["pistola"]
	Abordagem.novo_jogo()
	Abordagem.ritmo = 0.0
	if "automatico" in Copom:
		Copom.automatico = true
	_robo = Robo.new()
	Interface.responder_teste = _robo.responder
	Eventos.abordagem_iniciada.connect(_ini)
	Eventos.abordagem_encerrada.connect(_fim)
	Eventos.npc_detido.connect(_detido)
	return _pessoa(ficha)


func _pessoa(ficha: Dictionary) -> PessoaFalsa:
	var p := PessoaFalsa.new()
	p.ficha = _ficha(ficha)
	add_child(p)
	p.global_position = Jogo.jogador.global_position + Vector3(2, 0, 0)
	return p


func _ficha(extra: Dictionary) -> Dictionary:
	var f := {"id": 1000, "nome": "Ana Prado", "idade": 31, "genero": "m", "documento": "1", "papel": "civil", "temperamento": "calmo",
		"procurado": false, "motivo_procurado": "", "antecedentes": [], "armado": "", "embriaguez": 0.0, "itens": ["celular"],
		"cooperacao": 90.0, "conhece_jogador": false, "sinais": []}
	f.merge(extra, true)
	return f


func _exit_tree() -> void:
	Interface.responder_teste = Callable()
	Abordagem.ritmo = 1.0
	if "automatico" in Copom:
		Copom.automatico = false
	for par in [[Eventos.abordagem_iniciada, _ini], [Eventos.abordagem_encerrada, _fim], [Eventos.npc_detido, _detido]]:
		if par[0].is_connected(par[1]):
			par[0].disconnect(par[1])
	Combate.devolver_armas()
	Abordagem.novo_jogo()


func _ini(_a: Node3D) -> void: _sinais.ini += 1
func _detido(_n: Node3D) -> void: _sinais.detido += 1
func _fim(_a: Node3D, r: Dictionary) -> void:
	_sinais.fim += 1
	_sinais.ultimo = r


func _tem(r: Dictionary, tipo: String) -> bool:
	return r.get("excessos_lista", []).any(func(e: Dictionary) -> bool: return e.tipo == tipo)


func _livre() -> void:
	conferir(not Abordagem.em_andamento, "encerrou")
	conferir(Jogo.controle_livre(), "jogador destravado")
	igual(_sinais.ini, _sinais.fim, "iniciada e encerrada em par")


# --- Dados ---

func teste_falas() -> void:
	var d: Dictionary = Dados.ler(Falas.ARQUIVO)
	var total := [0]
	var marcas := Falas.marcadores(_ficha({}), "Rua Ipês, nº 10")
	marcas.merge({"fato": "teste", "fato_mai": "Teste"})
	var andar := func(v: Variant, eu: Callable) -> void:
		if v is String:
			total[0] += 1
			conferir(not v.format(marcas).contains("{"), "marcador desconhecido em: " + v)
			conferir(v.length() < 120, "fala longa: " + v)
		else:
			for x in (v.values() if v is Dictionary else v):
				eu.call(x, eu)
	andar.call(d, andar)
	conferir(total[0] >= 150, "ao menos 150 falas, há %d" % total[0])
	for id in Dados.ler(Fatos.ARQUIVO).fatos:
		conferir(not Fatos.fato(id).fala.format(marcas).contains("{"), "marcador no fato " + id)


func teste_aparencia_nunca_e_motivo() -> void:
	var a := Fatos.observar_pessoa(_ficha({"aparencia": {"pele": 0}, "bairro": "centro"}), {}, 1.0)
	var b := Fatos.observar_pessoa(_ficha({"aparencia": {"pele": 6}, "bairro": "vila_operaria"}), {}, 1.0)
	igual(a, b, "aparência e bairro não mudam os motivos")
	igual(a.size(), 0, "quem nada fez não dá motivo")


# --- Desfechos com pessoa ---

func teste_liberado_correto() -> void:
	var p := _montar({"sinais": ["escondeu_objeto", "apertou_passo"], "id": 7, "cooperacao": 100.0})
	_robo.plano = ["calmo", "motivo", "escondeu_objeto"]
	_robo.depois = ["documento", "radio", "decidir", "liberado"]
	var r: Dictionary = await Abordagem.abordar(p)
	igual(r.decisao, "liberado", "decisão")
	conferir(r.correto, "correto: %s" % r.explicacao)
	igual(r.excessos, 0, "excessos %s" % [r.excessos_lista])
	igual(p.estado, "parado", "pessoa solta")
	conferir(p.falas > 2, "a pessoa falou")
	_livre()


func teste_sem_motivo_pesa() -> void:
	var p := _montar()
	_robo.plano = ["calado", "busca", "decidir", "mandado_embora"]
	var r: Dictionary = await Abordagem.abordar(p)
	for t in ["sem_motivo", "sem_verbalizar", "busca_sem_suspeita"]:
		conferir(_tem(r, t), "faltou o excesso " + t)
	conferir(not r.correto, "não pode ser correto")
	conferir(r.excessos is int and r.excessos == r.excessos_lista.size(), "contagem")
	_livre()


func teste_procurado_detido() -> void:
	var p := _montar({"procurado": true, "motivo_procurado": "roubo", "cooperacao": 100.0})
	_robo.plano = ["firme", "posicionar", "documento", "motivo", "denuncia", "radio"]
	_robo.depois = ["decidir", "detido", "documento", "radio"]
	p.luta = "rendido"
	var r: Dictionary = await Abordagem.abordar(p, {"motivo": "homem rondando a loja", "ocorrencia": {"id": 1}})
	igual(r.decisao, "detido", "decisão")
	conferir(p.algemado, "algemado")
	igual(_sinais.detido, 1, "npc_detido uma vez")
	igual(r.condutor, p, "resultado aponta o preso")
	_livre()


func teste_omissao_e_exagero() -> void:
	var p := _montar({"itens": ["porcoes_venda"]})
	_robo.plano = ["firme", "busca", "decidir", "liberado"]
	_robo.depois = ["busca", "decidir", "liberado"]
	p.luta = "rendido"
	var r: Dictionary = await Abordagem.abordar(p, {"motivo": "venda de droga na esquina"})
	if r.decisao == "liberado":
		igual(r.avaliacao, "omissa", "liberar com droga para venda")
		conferir(not r.correto, "omissão não é correta")
	var q := _pessoa({"id": 2})
	_robo.plano = ["firme", "decidir", "detido"]
	r = await Abordagem.abordar(q)
	igual(r.avaliacao, "exagerada", "deter quem nada fez")
	conferir(_tem(r, "detencao_indevida") and _tem(r, "forca_demais"), "excessos da prisão ilegal")
	q = _pessoa({"id": 3})
	_robo.plano = ["firme", "decidir", "autuado"]
	r = await Abordagem.abordar(q)
	igual(r.decisao, "autuado", "autuado")
	conferir(_tem(r, "autuacao_indevida"), "autuação sem infração")
	_livre()


func teste_fuga_alcancada_e_perdida() -> void:
	var p := _montar({"procurado": true})
	p.resposta = "fugiu"
	_robo.plano = ["firme"]
	_robo.depois = ["decidir", "detido"]
	var longe := func() -> void:
		for i in 400:
			await get_tree().physics_frame
			if is_instance_valid(p) and p.estado == "rendido":
				Jogo.jogador.global_position = p.global_position
				return
	longe.call()
	var r: Dictionary = await Abordagem.abordar(p)
	igual(r.decisao, "detido", "alcançado e detido")
	_livre()
	var q := _pessoa({"id": 5})
	q.resposta = "some"
	_robo.plano = ["firme"]
	r = await Abordagem.abordar(q)
	igual(r.decisao, "fugiu", "perdido de vista")
	_livre()


func teste_luta() -> void:
	var p := _montar({"temperamento": "agressivo"})
	p.resposta = "reagiu"
	_robo.plano = ["duro"]
	_robo.depois = ["decidir", "detido"]
	var r: Dictionary = await Abordagem.abordar(p, {"motivo": "briga"})
	igual(r.decisao, "detido", "dominado e detido")
	conferir(r.provas.has("resistência"), "resistência registrada")
	var q := _pessoa({"id": 6})
	q.resposta = "reagiu"
	q.luta = "caido"
	_robo.plano = ["duro"]
	r = await Abordagem.abordar(q)
	igual(r.decisao, "luta", "terminou em confronto")
	_livre()


func teste_arma_na_mao() -> void:
	var p := _montar({"armado": "revolver"})
	p.resposta = "reagiu"
	_robo.plano = ["firme", "sacar"]
	_robo.depois = ["decidir", "detido"]
	var r: Dictionary = await Abordagem.abordar(p)
	igual(r.decisao, "detido", "armado rendido vai preso")
	conferir(_robo.vistos.has("recuar"), "ofereceu recuar")
	conferir(not p.ficha.get("arma_na_mao", false), "arma não ficou marcada")
	igual(Combate.arma_atual, "pistola", "sacou")
	_livre()


func teste_jogador_cai() -> void:
	var p := _montar({"temperamento": "agressivo"})
	p.resposta = "reagiu"
	p.luta = "agredindo"
	_robo.plano = ["duro"]
	get_tree().create_timer(0.5).timeout.connect(func() -> void: Eventos.jogador_caiu.emit("luta"))
	var r: Dictionary = await Abordagem.abordar(p)
	igual(r.decisao, "luta", "jogador caído encerra")
	_livre()


func teste_reabordagem() -> void:
	var p := _montar()
	_robo.plano = ["calmo", "decidir", "liberado"]
	await Abordagem.abordar(p)
	_robo.plano = ["calmo", "decidir", "liberado"]
	var r: Dictionary = await Abordagem.abordar(p)
	conferir(_tem(r, "reabordagem"), "parar de novo pesa")
	var d := Abordagem.exportar()
	Abordagem.novo_jogo()
	Abordagem.importar(JSON.parse_string(JSON.stringify(d)))
	conferir(Abordagem.e_reabordagem("1000", 0), "lembrança sobrevive ao save")
	Relogio.avancar(400)
	conferir(not Abordagem.e_reabordagem("1000", 0), "lembrança expira")


func teste_a_paisana() -> void:
	var p := _montar({}, false)
	for saida in ["observar", "190"]:
		_robo.plano = [saida]
		var r: Dictionary = await Abordagem.abordar(p)
		conferir(r.get("cancelada", false), saida + " não é abordagem")
	igual(_sinais.ini, 0, "sem sinal de abordagem")
	_robo.plano = ["anonimo", "firme", "decidir", "liberado"]
	var r2: Dictionary = await Abordagem.abordar(p)
	conferir(r2.a_paisana and _tem(r2, "nao_identificou"), "não se identificou")
	_livre()


func teste_partida_acaba_no_meio() -> void:
	var p := _montar()
	Interface.responder_teste = func(_t: String, _x: String, _o: Array) -> int:
		Jogo.estado = Jogo.Estado.FIM
		return 0
	await Abordagem.abordar(p)
	conferir(not Abordagem.em_andamento, "saiu limpo no fim de jogo")
	Jogo.estado = Jogo.Estado.JOGANDO
	Interface.responder_teste = func(_t: String, _x: String, _o: Array) -> int:
		if is_instance_valid(p):
			p.free()
		return 0
	await Abordagem.abordar(p)
	conferir(not Abordagem.em_andamento, "saiu limpo com o alvo removido")
	var q := _pessoa({"id": 9})
	Interface.responder_teste = func(_t: String, _x: String, _o: Array) -> int:
		Abordagem.novo_jogo()
		return 0
	await Abordagem.abordar(q)
	conferir(not Abordagem.em_andamento, "saiu limpo com partida nova")


# --- Veículo ---

func _carro(ficha: Dictionary, condutor: Dictionary = {}) -> CarroFalso:
	var c := CarroFalso.new()
	c.ficha = {"placa": "BRA2E19", "modelo": "sedan", "cor": "prata", "ano": 2019, "situacao": "regular", "sinais": [], "itens": [],
		"condutor": _ficha(condutor.merged({"cnh": true}))}
	c.ficha.merge(ficha, true)
	c.dono_pessoas = self
	add_child(c)
	c.global_position = Jogo.jogador.global_position + Vector3(2.5, 0, 0)
	Veiculos.registro[c.ficha.placa] = c.ficha
	return c


func teste_veiculo_regular() -> void:
	_montar()
	var c := _carro({"sinais": ["farol_apagado"]})
	_robo.plano = ["calmo", "motivo", "farol_apagado", "papeis", "documento", "papeis", "doc_carro", "decidir", "liberado"]
	var r: Dictionary = await Abordagem.abordar(c)
	igual(r.decisao, "liberado", "decisão")
	conferir(r.correto, "correto: %s %s" % [r.explicacao, r.excessos_lista])
	conferir(c.liberado, "carro voltou a circular")
	igual(r.veiculo.placa, "BRA2E19", "placa no resultado")
	_livre()


func teste_veiculo_licenciamento() -> void:
	_montar()
	var c := _carro({"situacao": "licenciamento_vencido", "sinais": ["farol_apagado"]})
	_robo.plano = ["firme", "motivo", "farol_apagado", "papeis", "doc_carro"]
	_robo.depois = ["decidir", "autuado", "papeis", "doc_carro"]
	var r: Dictionary = await Abordagem.abordar(c)
	igual(r.decisao, "autuado", "autuado")
	conferir(r.medidas.has("recolhido"), "carro recolhido")
	conferir(not c.liberado, "carro recolhido não sai rodando")
	_livre()


func teste_veiculo_foge() -> void:
	_montar()
	var c := _carro({"situacao": "roubado"})
	c.ordem = "fugiu"
	var r: Dictionary = await Abordagem.abordar(c)
	igual(r.decisao, "fugiu", "fugiu")
	_livre()


func teste_blitz() -> void:
	_montar()
	var c := _carro({}, {"embriaguez": 0.8})
	_robo.plano = ["calmo", "motivo", "fiscalizacao", "papeis", "documento"]
	_robo.depois = ["papeis", "documento", "decidir", "liberado"]
	var r: Dictionary = await Abordagem.abordar(c, {"blitz": true, "motivo": "Amostragem"})
	conferir(not _tem(r, "sem_motivo"), "blitz justifica a parada")
	conferir(r.observado.has("halito"), "hálito observado")
	conferir(not c.liberado, "quem libera o carro é a blitz")
	_livre()


func teste_carro_estacionado_roubado() -> void:
	_montar()
	var c := _carro({"situacao": "roubado"})
	c.ficha.erase("condutor")
	c.tem_condutor = false
	_robo.plano = ["placa", "recolher"]
	var r: Dictionary = await Abordagem.abordar(c)
	igual(r.decisao, "autuado", "recolhido")
	conferir(r.correto, "correto")
	_livre()


# --- Equilíbrio ---

const TEMPERAMENTOS := ["calmo", "nervoso", "folgado", "agressivo", "assustado"]
const COOP := {"calmo": 76.0, "nervoso": 58.0, "folgado": 38.0, "agressivo": 24.0, "assustado": 66.0}


## Uma conversa só com as regras, por um policial que segue roteiro com o tom dado.
func _simular(rng: RandomNumberGenerator, temperamento: String, tom: String, culpado: bool, estresse := 0.0) -> Dictionary:
	var f := _ficha({"id": rng.randi(), "temperamento": temperamento, "cooperacao": clampf(COOP[temperamento] + rng.randf_range(-14, 14), 0, 100),
		"procurado": culpado and rng.randf() < 0.5, "itens": ["porcoes_venda"] if culpado else ["celular"]})
	var fatos: Array[Dictionary] = [Fatos.fato("escondeu_objeto")]
	var amb := {"comunicacao": 1.0, "controle": 1.0, "percepcao": 1.0, "descontrole": estresse, "colegas": 1}
	var c := Conversa.new(f, amb, fatos, rng)
	var eventos: Array = []
	var fila := ["verbalizar", "justificar", "posicionar", "documento", "pergunta", "radio", "busca"]
	var guarda := 0
	while not fila.is_empty() and guarda < 60:
		guarda += 1
		var a: String = fila[0]
		var r := {}
		if a == "radio":
			r = c.resultado_consulta({"encontrado": c.identificacao != "nome_falso", "procurado": f.procurado, "antecedentes": []})
			r.cedeu = true
		else:
			r = c.agir(a, {"verbalizar": tom, "justificar": "escondeu_objeto", "pergunta": "fato"}.get(a, ""))
		if r.evento != "":
			eventos.append(r.evento)
			c.conter({"fuga": "fuga", "luta": "luta", "saque": "arma"}[r.evento])
		if r.get("cedeu", true):
			fila.pop_front()
			if a == "busca":
				c.revistar()
	var res := c.encerrar(c.cabivel())
	res.eventos = eventos
	res.terminou = guarda < 60
	return res


func teste_equilibrio() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var n := 400
	var tab := {}
	for culpado in [false, true]:
		for t in TEMPERAMENTOS:
			for tom in ["calmo", "firme", "duro"]:
				var s := {"passos": 0.0, "fuga": 0.0, "luta": 0.0, "saque": 0.0, "queixa": 0.0, "excesso": 0.0, "correto": 0.0}
				for i in n:
					var r := _simular(rng, t, tom, culpado)
					conferir(r.terminou, "conversa travou: %s %s" % [t, tom])
					s.passos += r.passos
					for e in r.eventos:
						s[e] += 1.0
					s.queixa += float(r.reclamacao)
					s.excesso += float(r.excessos > 0)
					s.correto += float(r.correto)
				for k in s:
					s[k] = snappedf(s[k] / n, 0.01)
				tab["%s/%s/%s" % ["culpado" if culpado else "inocente", t, tom]] = s
				print("  %-30s %s" % ["%s/%s/%s" % ["culpado" if culpado else "inocente", t, tom], s])
	conferir(tab["inocente/folgado/calmo"].passos > tab["inocente/folgado/firme"].passos + 0.5, "calmo com folgado demora mais que firme")
	conferir(tab["inocente/folgado/duro"].passos < tab["inocente/folgado/calmo"].passos, "duro encurta com folgado")
	for t in TEMPERAMENTOS:
		var calmo: Dictionary = tab["inocente/%s/calmo" % t]
		var duro: Dictionary = tab["inocente/%s/duro" % t]
		conferir(duro.queixa > calmo.queixa + 0.05, "duro gera mais queixa: " + t)
		conferir(duro.excesso > calmo.excesso, "duro gera mais excesso: " + t)
		conferir(calmo.fuga + calmo.luta < 0.08, "inocente bem tratado quase nunca reage: %s %s" % [t, calmo])
		conferir(calmo.correto > 0.9, "roteiro correto é avaliado correto: " + t)
	var foge := 0.0
	for t in TEMPERAMENTOS:
		foge += tab["culpado/%s/firme" % t].fuga / TEMPERAMENTOS.size()
	conferir(foge > 0.08 and foge < 0.5, "culpado às vezes foge, não sempre: %.2f" % foge)


func teste_estresse_escapa_o_tom() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var tenso := 0
	var normal := 0
	for i in 300:
		tenso += int(_simular(rng, "folgado", "firme", false, 0.35).excessos > 0)
		normal += int(_simular(rng, "folgado", "firme", false, 0.0).excessos > 0)
	conferir(tenso > normal, "estresse leva a mais excesso (%d x %d)" % [tenso, normal])


## Centenas de abordagens completas, com menus sorteados: nada pode prender o jogo.
func teste_centenas_sem_travar() -> void:
	_montar().queue_free()
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	Interface.responder_teste = func(_t: String, _x: String, o: Array) -> int:
		if rng.randf() < 0.03:
			return -1
		var livres := range(o.size()).filter(func(i: int) -> bool: return o[i].get("bloqueada", "") == "")
		return livres[rng.randi() % livres.size()]
	var conta := {}
	for i in 300:
		Vida.estresse = rng.randf_range(0, 100)
		Vida.saude = 100.0
		Jogo.jogador.fardado = rng.randf() < 0.9
		var f := {"id": 5000 + i, "temperamento": TEMPERAMENTOS[i % 5], "cooperacao": rng.randf_range(10, 95),
			"procurado": rng.randf() < 0.3, "armado": ["", "", "", "faca", "revolver"][rng.randi() % 5], "genero": ["m", "f"][rng.randi() % 2],
			"documento": ["", "1"][rng.randi() % 2], "embriaguez": maxf(0.0, rng.randf_range(-1, 1)), "sinais": ["mao_cintura"] if rng.randf() < 0.5 else []}
		var alvo: Node3D
		if i % 3 == 0:
			alvo = _carro({"situacao": ["regular", "roubado", "licenciamento_vencido"][rng.randi() % 3], "adulterado": rng.randf() < 0.3,
				"itens": ["objeto_furtado"] if rng.randf() < 0.3 else []}, f)
		else:
			alvo = _pessoa(f)
			alvo.resposta = ["obedeceu", "obedeceu", "obedeceu", "ignorou", "fugiu", "reagiu", "some"][rng.randi() % 7]
			alvo.luta = ["rendido", "caido", "fugindo"][rng.randi() % 3]
		var r: Dictionary = await Abordagem.abordar(alvo, {"blitz": true} if i % 6 == 0 else {})
		conferir(r.decisao in ["liberado", "detido", "autuado", "fugiu", "luta"], "decisão fora do contrato: " + str(r.decisao))
		conferir(not Abordagem.em_andamento and Jogo.controle_livre(), "preso na abordagem %d" % i)
		var chave: String = "cancelada" if r.get("cancelada", false) else str(r.decisao)
		conta[chave] = conta.get(chave, 0) + 1
		if is_instance_valid(alvo):
			if alvo is CarroFalso and is_instance_valid(alvo.motorista):
				alvo.motorista.queue_free()
			alvo.queue_free()
	print("  desfechos: ", conta)
	for d in ["liberado", "detido", "autuado", "fugiu", "luta"]:
		conferir(conta.get(d, 0) > 0, "nunca aconteceu: " + d)
	igual(_sinais.ini, _sinais.fim, "sinais em par")


# --- Com pessoas e carros de verdade ---

func _na_rua() -> void:
	await iniciar_partida()
	Mundo.sair_interior()
	Jogo.jogador.teleportar(Transform3D(Basis.IDENTITY, Mundo.calcada_perto(Vector3(-60, 0, 30)) + Vector3.UP * 0.1))
	Jogo.jogador.vestir(true)
	Abordagem.ritmo = 0.2
	if "automatico" in Copom:
		Copom.automatico = true
	_robo = Robo.new()
	Interface.responder_teste = _robo.responder
	Eventos.abordagem_iniciada.connect(_ini)
	Eventos.abordagem_encerrada.connect(_fim)
	Eventos.npc_detido.connect(_detido)
	await quadros(10)


func teste_real_pessoa() -> void:
	await _na_rua()
	for caso in [["liberado", false], ["detido", true]]:
		var p: Node3D = Populacao.criar(_ficha({"id": 77, "reacao_forcada": "obedeceu", "cooperacao": 100.0, "procurado": caso[1],
			"motivo_procurado": "roubo", "sinais": ["escondeu_objeto", "apertou_passo"]}), Jogo.jogador.global_position + Vector3(0, 0, 6), "teste")
		conferir(p != null, "criou pessoa")
		if p == null:
			return
		await quadros(5)
		_robo.plano = ["calmo", "posicionar", "motivo", "escondeu_objeto"]
		_robo.depois = ["documento", "radio", "decidir", caso[0], "largar"]
		var r: Dictionary = await Abordagem.abordar(p, {"motivo": "furto na loja", "ocorrencia": {"id": 1}})
		conferir(r.decisao in [caso[0], "fugiu", "luta"], "desfecho %s" % r.decisao)
		if r.decisao == "detido":
			conferir(p.algemado, "algemado de verdade")
		_livre()
		if is_instance_valid(p):
			p.queue_free()
		await quadros(3)


func teste_real_fuga() -> void:
	await _na_rua()
	var p: Node3D = Populacao.criar(_ficha({"id": 78, "reacao_forcada": "fugiu", "procurado": true}), Jogo.jogador.global_position + Vector3(2, 0, 0), "teste")
	await quadros(5)
	_robo.plano = ["firme"]
	_robo.depois = ["decidir", "detido"]
	var r: Dictionary = await Abordagem.abordar(p, {"motivo": "roubo", "ocorrencia": {"id": 1}})
	igual(r.decisao, "fugiu", "ninguém correu atrás")
	_livre()


func teste_real_veiculo() -> void:
	await _na_rua()
	var j: Vector3 = Jogo.jogador.global_position
	var c: Node3D = Veiculos.criar("sedan", Transform3D(Basis.IDENTITY, j + Vector3(3.5, 0.3, 0)), {"placa": "RIO2A18", "modelo": "sedan", "cor": "prata",
		"ano": 2018, "situacao": "licenciamento_vencido", "resposta": "obedeceu", "condutor": _ficha({"id": 90, "cooperacao": 100.0, "cnh": true})})
	conferir(c != null, "criou o carro")
	if c == null:
		return
	if "tem_condutor" in c:
		c.tem_condutor = true
	await quadros(30)
	_robo.plano = ["calmo", "motivo", "rotina", "papeis", "doc_carro", "descer"]
	_robo.depois = ["decidir", "autuado"]
	var r: Dictionary = await Abordagem.abordar(c)
	conferir(r.decisao in ["autuado", "liberado"], "desfecho %s" % r.decisao)
	conferir(r.desembarcou, "condutor desceu de verdade")
	_livre()
