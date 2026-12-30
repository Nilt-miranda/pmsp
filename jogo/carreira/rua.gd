extends Node
## O bairro que lembra: bilhete, carro parado, ligação, recado, oferta de suborno e a conta que chega depois. Filho de Carreira.
## Só drama e consequência: nada aqui ensina nem recompensa crime sem cobrar.

const DADOS := "res://carreira/dados/rua.json"
const DIA := 1440

var proximo_evento := 0
## Evento sorteado que espera o momento certo (chegar em casa, sair de casa, andar na rua). "" = nenhum.
var pendente := ""
## Cresce quando o jogador ignora ou provoca; 0 a 6.
var tensao := 0
var aceites := 0
var recebido := 0.0
var cobranca_em := 0
var protecao_ate := 0
var _carro: Node3D


func textos() -> Dictionary:
	return Dados.ler(DADOS)


func novo_jogo() -> void:
	proximo_evento = 3 * DIA
	pendente = ""
	tensao = 0
	aceites = 0
	recebido = 0.0
	cobranca_em = 0
	protecao_ate = 0
	_carro = null


func exportar() -> Dictionary:
	return {"proximo_evento": proximo_evento, "pendente": pendente, "tensao": tensao, "aceites": aceites,
		"recebido": recebido, "cobranca_em": cobranca_em, "protecao_ate": protecao_ate}


func importar(d: Dictionary) -> void:
	proximo_evento = int(d.get("proximo_evento", 0))
	pendente = d.get("pendente", "")
	tensao = int(d.get("tensao", 0))
	aceites = int(d.get("aceites", 0))
	recebido = float(d.get("recebido", 0.0))
	cobranca_em = int(d.get("cobranca_em", 0))
	protecao_ate = int(d.get("protecao_ate", 0))
	_carro = null


func hora() -> void:
	var e: float = Carreira.nivel_exposicao()
	if pendente != "" or Relogio.minutos < proximo_evento or Relogio.minutos < protecao_ate or e < 35.0:
		return
	if randf() < 0.05 + e / 500.0:
		pendente = sortear(e)
		proximo_evento = Relogio.minutos + randi_range(36, 80) * 60


## Exposição média atrai oferta; alta atrai ameaça, que piora com a tensão.
func sortear(e: float) -> String:
	if e < 45.0 or randf() < 0.35:
		return "suborno"
	var grau := (e - 45.0) / 15.0 + tensao * 0.7 + randf()
	if grau >= 4.0 and tensao >= 4:
		return "vandalismo"
	return "aviso" if grau >= 3.0 else "ligacao" if grau >= 2.0 else "carro" if grau >= 1.0 else "bilhete"


func dia() -> void:
	if tensao > 0 and randf() < 0.25:
		tensao -= 1
	# Dinheiro sem origem aparece: quanto mais envelopes, mais cedo alguém repara.
	if aceites > 0 and randf() < 0.03 * aceites:
		Carreira.disciplina.abrir_apuracao(textos().suborno.motivo, 0.40 + 0.12 * aceites, true)


# ---------- Momento certo ----------

func ao_entrar(id: String, g: int) -> void:
	if id == "casa" and pendente in ["bilhete", "vandalismo"]:
		await _quando_livre(g)
		if Carreira.vale(g) and Mundo.interior_atual == "casa":
			await disparar(g)


func ao_sair(id: String, g: int) -> void:
	if id == "casa" and pendente == "carro":
		_por_carro()
		await _quando_livre(g)
		if Carreira.vale(g) and not Mundo.em_interior():
			await disparar(g)


## Chamado a cada minuto com o jogador livre e de folga.
func tratar(g: int) -> bool:
	if cobranca_em > 0 and Relogio.minutos >= cobranca_em and Relogio.entre(9.0, 22.0):
		await _cobrar(g)
		return true
	var na_rua: bool = not Mundo.em_interior() and Jogo.jogador.veiculo == null
	if (pendente == "ligacao" and Relogio.entre(9.0, 23.0)) or (pendente in ["aviso", "suborno"] and na_rua and Relogio.entre(7.0, 23.0)):
		await disparar(g)
		return true
	return false


func _quando_livre(g: int) -> void:
	await get_tree().create_timer(1.2).timeout
	while Carreira.vale(g) and not Jogo.controle_livre():
		await get_tree().process_frame


func disparar(g: int) -> void:
	var qual := pendente
	pendente = ""
	match qual:
		"suborno":
			await _ofertar(g)
		"vandalismo":
			_vandalismo()
		_:
			await _ameacar(qual, g)


# ---------- Ameaça ----------

func _ameacar(qual: String, g: int) -> void:
	var a: Dictionary = textos().ameacas[qual]
	Audio.tocar("papel" if qual == "bilhete" else "celular_vibra" if qual == "ligacao" else "notificacao_ruim")
	var opcoes: Array = a.opcoes.map(func(o: Dictionary) -> Dictionary: return {"texto": o.texto})
	var i: int = await Interface.escolher(a.titulo, a.textos.pick_random().format({"nome": Jogo.nome_guerra.capitalize()}), opcoes)
	if not Carreira.vale(g):
		return
	# Sem resposta vale como ignorar: a opção de maior tensão sem provocar.
	var o: Dictionary = a.opcoes[i if i >= 0 else 1]
	aplicar(o)
	Carreira.registrar("rua", "%s. %s." % [a.titulo, o.texto])
	Interface.legenda("", o.r, 6.0)
	if is_instance_valid(_carro):
		Veiculos.dispensar(_carro)
		_carro = null
	if o.get("entra", false):
		Mundo.entrar_interior("casa")


func aplicar(o: Dictionary) -> void:
	tensao = clampi(tensao + int(o.tensao), 0, 6)
	Vida.mudar_estresse(float(o.estresse))
	if o.has("disciplina"):
		Vida.mudar_atributo("disciplina", float(o.disciplina))
	Carreira.mudar_exposicao_geral(float(o.exposicao))
	if int(o.tensao) <= -3:
		protecao_ate = Relogio.minutos + 7 * DIA


func pedir_protecao() -> void:
	protecao_ate = Relogio.minutos + 7 * DIA
	tensao = maxi(0, tensao - 3)
	pendente = ""
	Carreira.mudar_exposicao_geral(-10.0)
	Carreira.registrar("rua", "Pediu proteção ao comando.")
	Interface.legenda("Ten Castilho", textos().protecao, 6.0)


func _vandalismo() -> void:
	var v: Dictionary = textos().vandalismo
	Audio.tocar("vidro_quebrando")
	Vida.mudar_estresse(float(v.estresse))
	var pagou: bool = Vida.pagar(float(v.conserto), "Vidro da janela")
	tensao = 2
	Interface.legenda("", v.texto, 6.0)
	Interface.notificar("Conserto da janela: %s." % Carreira.reais(v.conserto) if pagou else "Sem dinheiro para o vidro. Um papelão resolve por enquanto.", "ruim")
	Carreira.registrar("rua", "Quebraram a janela da sua casa.")


## O carro encosta do outro lado da rua, na mão certa.
func _por_carro() -> void:
	var porta := Dados.vetor(Dados.lugar("casa").porta)
	var onde := Vector3(porta.x + 9.0, 0.3, 123.6)
	if Veiculos.lugar_livre(onde, 3.0):
		_carro = Veiculos.criar("sedan", Transform3D(Basis.looking_at(Vector3.RIGHT), onde), {"cor": "preto", "situacao": "regular"})


# ---------- Suborno ----------

func valor_oferta() -> float:
	return snappedf(700.0 + Carreira.nivel_exposicao() * 22.0 + aceites * 500.0, 50.0)


func _ofertar(g: int) -> void:
	var t: Dictionary = textos().suborno
	var valor := valor_oferta()
	var opcoes: Array = t.opcoes.map(func(o: Dictionary) -> Dictionary:
		return {"texto": o.texto, "dica": o.dica.format({"saldo": Carreira.reais(Vida.dinheiro)})})
	var i: int = await Interface.escolher(t.titulo, t.oferta.pick_random().format({"valor": Carreira.reais(valor)}), opcoes)
	if not Carreira.vale(g):
		return
	var id: String = t.opcoes[i].id if i >= 0 else "recusar"
	responder_oferta(id, valor)
	Interface.legenda("", t[id], 6.0)


func responder_oferta(id: String, valor: float) -> void:
	match id:
		"recusar":
			tensao = mini(tensao + 1, 6)
			Carreira.mudar_exposicao_geral(3.0)
			Vida.mudar_estresse(4.0)
		"denunciar":
			tensao = mini(tensao + 1, 6)
			Carreira.mudar_exposicao_geral(7.0)
			Carreira.pontuar(18, "Denunciou tentativa de suborno")
			Vida.mudar_atributo("disciplina", 2.0)
			Vida.mudar_estresse(5.0)
		"aceitar":
			aceites += 1
			recebido += valor
			Vida.receber(valor, "Envelope pardo")
			Vida.mudar_atributo("disciplina", -4.0)
			Vida.mudar_estresse(6.0)
			cobranca_em = Relogio.minutos + randi_range(2, 5) * DIA


func _cobrar(g: int) -> void:
	var c: Dictionary = textos().suborno.cobranca
	var ruas: Array = Dados.mapa().ruas.leste_oeste
	var rua: String = ruas.pick_random().nome
	Audio.tocar("celular_toque")
	var i: int = await Interface.escolher(c.titulo, c.textos.pick_random().format({"rua": rua}),
		c.opcoes.map(func(o: Dictionary) -> Dictionary: return {"texto": o.texto, "dica": o.dica}))
	if not Carreira.vale(g):
		return
	var id: String = c.opcoes[i].id if i >= 0 else "ceder"
	responder_cobranca(id)
	Interface.legenda("", c[id].format({"rua": rua}), 7.0)


func responder_cobranca(id: String) -> void:
	cobranca_em = 0
	match id:
		"ceder":
			aceites += 1
			cobranca_em = Relogio.minutos + randi_range(3, 7) * DIA
			for b: String in Carreira.reputacao:
				Carreira.mudar_reputacao(b, -6.0)
			Vida.mudar_estresse(14.0)
			Vida.mudar_atributo("controle_emocional", -1.0)
			Carreira.registrar("rua", "Virou o rosto quando mandaram.")
		"romper":
			tensao = mini(tensao + 3, 6)
			Carreira.mudar_exposicao_geral(10.0)
			Carreira.disciplina.abrir_apuracao(textos().suborno.motivo, 0.5 + 0.1 * aceites, true)
			aceites = 0
		"confessar":
			confessar()


## Entregar-se: perde o dinheiro e fica detido, mas não é expulso e a cobrança acaba.
func confessar() -> void:
	var devolver := minf(recebido, Vida.dinheiro)
	if devolver > 0.0:
		Vida.pagar(devolver, "Dinheiro entregue à Corregedoria")
	aceites = 0
	recebido = 0.0
	cobranca_em = 0
	tensao = mini(tensao + 1, 6)
	protecao_ate = Relogio.minutos + 7 * DIA
	Vida.mudar_estresse(-10.0)
	Carreira.pontuar(-80, textos().suborno.motivo_confissao)
	Carreira.disciplina.abrir_apuracao(textos().suborno.motivo_confissao, 0.9, true, true)
