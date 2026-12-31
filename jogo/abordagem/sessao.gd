extends RefCounted
## Uma abordagem do começo ao fim: menus, falas, corpo do NPC, rádio, perseguição e arma na mão.
## Depois de todo await: `if not vale(): return`.

const Fatos := preload("res://abordagem/fatos.gd")
const Falas := preload("res://abordagem/falas.gd")
const Conversa := preload("res://abordagem/conversa.gd")

const FORA_DE_ACAO := ["caido", "morto"]
## Passou disto, o abordado vai embora e a abordagem fecha sozinha. Só serve de trava de segurança.
const LIMITE_MENUS := 150
const DISTANCIA_CONVERSA := 2.6
const SOLTA := "Voltar"
const LONGE_DEMAIS := 60.0
## Metros que o carro precisa andar para a fuga ser fuga, e quanto tempo ele tem para conseguir.
const ARRANCOU := 12.0
const ESPERA_FUGA := 20.0

var morta := false
var anunciada := false ## Eventos.abordagem_iniciada já saiu

var _dono: Node ## o autoload Abordagem
var _alvo: Node3D
var _contexto: Dictionary
var _pessoa: Node3D ## null enquanto o condutor for só o boneco do trânsito
var _veiculo: Node3D
var _ficha := {}
var _ficha_carro := {}
var _conversa: Conversa
var _falas: Falas
var _rng := RandomNumberGenerator.new()
var _marcas := {}
var _blitz := false
var _paisana := ""
var _parou := false
var _desembarcou := false
var _placa_vista := false
var _sinais_vistos := false
var _apoio := false
var _jogador_caiu := false
var _ultima_fala := ""
var _ultima_nota := ""
var _tensa := false


func _init(alvo: Node3D, contexto: Dictionary, dono: Node) -> void:
	_alvo = alvo
	_contexto = contexto
	_dono = dono
	_blitz = contexto.get("blitz", false)
	_rng.randomize()
	_falas = Falas.new(_rng)
	if alvo.has_method("mandar_encostar"):
		_veiculo = alvo
		_ficha_carro = alvo.ficha
	else:
		_pessoa = alvo
		_ficha = alvo.ficha


## A partida é a mesma, o alvo existe e o jogador também.
func vale() -> bool:
	return not morta and Jogo.estado in [Jogo.Estado.JOGANDO, Jogo.Estado.PAUSADO] and is_instance_valid(Jogo.jogador) \
		and is_instance_valid(_alvo) and (_pessoa == null or is_instance_valid(_pessoa))


func conduzir() -> Dictionary:
	var vetado := _impedimento()
	if vetado != "":
		Interface.notificar(vetado)
		return _desistir()
	Jogo.travar("abordagem")
	if not Jogo.jogador.fardado:
		await _a_paisana()
		if not vale() or _paisana == "":
			return _desistir()
	anunciada = true
	Eventos.abordagem_iniciada.emit(_alvo)
	Eventos.jogador_caiu.connect(_ao_cair)
	var decisao := ""
	if _veiculo:
		decisao = await _veiculo_todo()
	else:
		decisao = await _pessoa_toda()
	Eventos.jogador_caiu.disconnect(_ao_cair)
	return _fechar(decisao)


func _impedimento() -> String:
	if _pessoa:
		if _pessoa.estado in FORA_DE_ACAO:
			return "Não dá para abordar quem está no chão."
		if _ficha.get("papel", "") == "policial":
			return "É colega de farda."
		if is_instance_valid(Jogo.jogador.veiculo):
			return "Desça do veículo para abordar."
		if _pessoa.algemado:
			return "Já está algemado."
	elif Jogo.jogador.veiculo == _veiculo:
		return "É o veículo em que você está."
	return ""


func _desistir() -> Dictionary:
	return {"decisao": "liberado", "correto": true, "excessos": 0, "achados": [], "cancelada": true}


func _ao_cair(_motivo: String) -> void:
	_jogador_caiu = true


# --- À paisana ---

## Define _paisana: "" = não abordou, "identificado" ou "anonimo".
func _a_paisana() -> void:
	var vistos := _observar()
	while vale():
		var texto := "Você está sem farda e sem equipe. Quem vê não sabe que é polícia."
		if not vistos.is_empty():
			texto += "\nDaqui dá para ver: " + "; ".join(vistos.map(func(f: Dictionary) -> String: return f.texto.to_lower())) + "."
		var o := await _perguntar("De folga", texto, [
			{"id": "observar", "texto": "Só observar", "dica": "De longe, sem se expor."},
			{"id": "190", "texto": "Ligar para o 190", "dica": "Passa a descrição e espera a viatura."},
			{"id": "identificar", "texto": "Mostrar a funcional e abordar", "dica": "Você fica conhecido por aqui."},
			{"id": "anonimo", "texto": "Mandar parar sem dizer quem é", "dica": "Pode parecer assalto."}])
		if not vale():
			return
		match o:
			"observar":
				await _esperar(2.5)
				if vale():
					Vida.praticar("percepcao", 0.6)
					Interface.notificar("Você guardou o que viu." if not vistos.is_empty() else "Nada fora do comum.")
				return
			"190":
				var motivo := "; ".join(vistos.map(func(f: Dictionary) -> String: return f.texto)) if not vistos.is_empty() else "Pessoa em atitude suspeita"
				_dizer(_falas.pm("ligar_190", "", _marcadores()))
				if Copom.has_method("ligar_190"):
					Copom.call("ligar_190", motivo, _alvo.global_position)
				else:
					Copom.pedir_apoio(motivo, 1)
				return
			"identificar":
				_paisana = "identificado"
				return
			"anonimo":
				_paisana = "anonimo"
				return
			_:
				return


func _observar() -> Array[Dictionary]:
	if _veiculo:
		return Fatos.observar_veiculo(_ficha_carro, _contexto, Vida.fator_percepcao(), _dono.consulta_da_placa(str(_ficha_carro.get("placa", ""))))
	return Fatos.observar_pessoa(_ficha, _contexto, Vida.fator_percepcao())


# --- Montagem ---

func _preparar_conversa() -> void:
	var bairro: String = Mundo.bairro_em(Jogo.jogador.global_position)
	var fatos := _observar()
	var chave := str(_ficha_carro.get("placa", "")) if _veiculo else str(_ficha.get("id", 0))
	var ocorrencia: bool = not _contexto.get("ocorrencia", {}).is_empty()
	var amb := {
		"reputacao": float(Carreira.reputacao.get(bairro, 0.0)), "percepcao": Vida.fator_percepcao(),
		"comunicacao": Vida.fator_comunicacao(), "controle": Vida.fator_controle(), "descontrole": Vida.chance_descontrole(),
		"colegas": Populacao.perto(Jogo.jogador.global_position, 14.0, "policial").size(),
		"noite": Relogio.entre(20.0, 5.0), "blitz": _blitz, "fundada": _contexto.get("fundada", false),
		"autor": _contexto.get("autor", false), "infracao": _contexto.get("infracao", ""), "paisana": _paisana,
		"reabordagem": not _blitz and not ocorrencia and _dono.e_reabordagem(chave, fatos.size())}
	_conversa = Conversa.new(_ficha, amb, fatos, _rng, _ficha_carro)
	_dono.lembrar(chave, fatos.size())
	if _veiculo and _ficha_carro.get("tentou_fugir", false):
		_conversa.desistir_da_fuga()
	_marcas = _marcadores()
	_rotular()


func _marcadores() -> Dictionary:
	return Falas.marcadores(_ficha, Mundo.endereco_em(Jogo.jogador.global_position))


# --- Pessoa ---

func _pessoa_toda() -> String:
	_preparar_conversa()
	if _paisana != "":
		_dizer(_falas.pm("identificar_paisana" if _paisana == "identificado" else "sem_identificar", "", _marcas))
		await _esperar(1.2)
		if not vale():
			return "interrompida"
		_ele_diz("paisana" if _paisana == "identificado" else "assalto")
		await _esperar(1.0)
	var r := await _fazer_parar()
	if r != "":
		return r
	return await _laco()


## Ordem de parada até obedecer, correr ou ir embora. Devolve "" quando a conversa pode seguir.
func _fazer_parar() -> String:
	var tentativas := 0
	while vale():
		var perto: float = _pessoa.global_position.distance_to(Jogo.jogador.global_position)
		if perto > 28.0:
			Interface.notificar("Foi embora.")
			return "liberado"
		var ops: Array = [
			{"id": "calmo", "texto": "Cumprimentar e pedir para parar", "dica": "Abre conversa. Leva mais tempo."},
			{"id": "firme", "texto": "Dar ordem de parada", "dica": "Clara e sem grito."},
			{"id": "duro", "texto": "Gritar a ordem", "dica": "Encurta. Pode assustar quem não deve nada."}]
		if tentativas == 0:
			ops.append({"id": "calado", "texto": "Chegar sem dizer nada", "dica": "Ninguém sabe o que você quer."})
		ops.append({"id": "desistir", "texto": "Deixar ir", "dica": "Encerra sem abordar."})
		var o := await _perguntar(_titulo(), _descricao_inicial() if tentativas == 0 else "Fez que não ouviu e continuou.", ops)
		if not vale():
			return "interrompida"
		if o == "desistir" or o == "":
			return "liberado"
		if o == "calado":
			_conversa.tom = "firme"
		else:
			var a := _conversa.agir("verbalizar", o)
			_mostrar_pm(a)
			_verbalizou_combate()
		var resposta: String = _pessoa.mandar_parar(Jogo.jogador)
		await _esperar(0.9)
		if not vale():
			return "interrompida"
		# Quem insiste três vezes consegue atenção de quem só estava se fazendo de surdo.
		if resposta == "ignorou" and tentativas >= 2:
			_pessoa.ficha["reacao_forcada"] = "obedeceu"
			resposta = _pessoa.mandar_parar(Jogo.jogador)
			_pessoa.ficha["reacao_forcada"] = ""
		match resposta:
			"obedeceu":
				_parou = true
				_ele_diz("parou")
				await _aproximar()
				return "" if vale() else "interrompida"
			"fugiu":
				return await _apos_reacao("fuga", true)
			"reagiu":
				return await _apos_reacao("saque" if _ficha.get("armado", "") != "" else "luta", true)
		tentativas += 1
		_conversa.paciencia = maxf(0.0, _conversa.paciencia - 6.0)
		_ele_diz("ignorou")
		await _esperar(0.8)
	return "interrompida"


## Quem parou longe vem até perto, para a conversa caber no olho.
func _aproximar() -> void:
	var eu: Vector3 = Jogo.jogador.global_position
	var d: float = _pessoa.global_position.distance_to(eu)
	if d > DISTANCIA_CONVERSA + 0.8:
		var ponto: Vector3 = eu + (_pessoa.global_position - eu).normalized() * 1.9
		_pessoa.ir_para(ponto)
		var limite := 7.0
		while vale() and limite > 0.0 and _pessoa.global_position.distance_to(Jogo.jogador.global_position) > DISTANCIA_CONVERSA:
			limite -= await _quadro()
		if not vale():
			return
		# ir_para desfaz a ordem de parada; repete sem novo sorteio.
		_pessoa.ficha["reacao_forcada"] = "obedeceu"
		_pessoa.mandar_parar(Jogo.jogador)
		_pessoa.ficha["reacao_forcada"] = ""
	_pessoa.olhar_para(Jogo.jogador.global_position)
	_olhar_para_ele()


## O corpo do abordado é a informação: o jogador precisa estar olhando para ele quando o menu abre.
func _olhar_para_ele() -> void:
	var foco: Node3D = _pessoa if _pessoa and not _conversa.no_carro else _alvo
	var ponto: Vector3 = foco.global_position + Vector3.UP * 1.4
	var m: Dictionary = Jogo.jogador.mira()
	var plano := Vector3(1, 0, 1)
	if (m.direcao * plano).angle_to((ponto - m.origem) * plano) > 0.2:
		Jogo.jogador.virar_para(ponto)


func _titulo() -> String:
	if _conversa and _conversa.identificacao in ["documento", "nome"]:
		return str(_ficha.get("nome", ""))
	var idade := int(round(float(_ficha.get("idade", 30)) / 5.0) * 5)
	return "%s, uns %d anos" % ["Mulher" if _ficha.get("genero", "m") == "f" else "Homem", idade]


## Enquanto não se identificar, a legenda da fala não entrega o nome.
func _rotular() -> void:
	if _conversa.identificacao in ["documento", "nome"]:
		_ficha.erase("rotulo")
	else:
		_ficha["rotulo"] = "Mulher" if _ficha.get("genero", "m") == "f" else "Homem"


func _descricao_inicial() -> String:
	if _conversa.fatos.is_empty():
		return "Você não viu nada que chamasse a atenção."
	return "\n".join(_conversa.fatos.map(func(f: Dictionary) -> String: return f.texto + "."))


# --- Veículo ---

func _veiculo_todo() -> String:
	var seguiu := await _parar_veiculo()
	if seguiu != "":
		return seguiu
	if not await _chegar_a_janela():
		return "interrompida" if not vale() else "liberado"
	var condutor: Variant = _contexto.get("condutor", _veiculo.get("motorista"))
	if is_instance_valid(condutor) and condutor != Jogo.jogador:
		_pessoa = condutor
		_ficha = condutor.ficha
	elif _veiculo.get("tem_condutor") or _ficha_carro.has("condutor"):
		_ficha = _veiculo.ficha_condutor() if _veiculo.has_method("ficha_condutor") else _ficha_carro.condutor
	else:
		return await _estacionado()
	_preparar_conversa()
	_parou = true
	_olhar_para_ele()
	var o := await _perguntar(_titulo_carro(), _descricao_inicial(), [
		{"id": "calmo", "texto": "Cumprimentar e se apresentar", "dica": "Abre conversa. Leva mais tempo."},
		{"id": "firme", "texto": "Falar direto o que precisa", "dica": "Claro e sem grito."},
		{"id": "duro", "texto": "Chegar gritando", "dica": "Encurta. Pode assustar quem não deve nada."},
		{"id": "calado", "texto": "Parar na janela sem dizer nada", "dica": "Começa mal: ninguém sabe o que você quer."}])
	if not vale():
		return "interrompida"
	if o in ["calmo", "firme", "duro"]:
		var fim := await _mostrar(_conversa.agir("verbalizar", o))
		if fim != "":
			return fim
	return await _laco()


## "" = parou; "fugiu" / "liberado" / "interrompida" encerram.
func _parar_veiculo() -> String:
	if _blitz and _veiculo.parado() and not _veiculo.get("em_fuga"):
		return ""
	if _parou_de_vez() and (not _veiculo.has_method("abordado") or _veiculo.abordado() or not _veiculo.get("tem_condutor")):
		return ""
	var recado := ""
	for tentativa in 3:
		_dizer(_falas.pm("encostar", "", _marcadores()))
		var fugia: bool = _veiculo.get("em_fuga") == true
		var ordem: Variant = _veiculo.mandar_encostar()
		var r: String = ordem if ordem is String else "obedeceu"
		if r == "fugiu":
			return await _confirmar_fuga()
		if r == "ignorou":
			recado = "O motorista ignorou a ordem."
			await _esperar(2.0)
			if not vale():
				return "interrompida"
			continue
		if fugia:
			_ficha_carro["tentou_fugir"] = true
		var espera := 25.0
		Jogo.destravar("abordagem") # quem segue atrás do carro precisa dirigir
		while vale() and espera > 0.0 and not _parou_de_vez() and not _veiculo.get("em_fuga"):
			espera -= await _quadro()
		if not vale():
			return "interrompida"
		Jogo.travar("abordagem")
		if _veiculo.get("em_fuga"):
			return await _confirmar_fuga()
		if _parou_de_vez():
			return ""
		if _veiculo.global_position.distance_to(Jogo.jogador.global_position) > LONGE_DEMAIS:
			Interface.notificar("O carro seguiu e você o perdeu de vista.")
			return "liberado"
		recado = "O motorista não achou onde encostar e seguiu."
	Interface.notificar(recado)
	return "liberado"


## Parado no semáforo ou na fila não conta: quem ainda está dirigindo vai andar de novo.
func _parou_de_vez() -> bool:
	if not _veiculo.parado() or _veiculo.get("em_fuga"):
		return false
	var ia: Variant = _veiculo.get("ia")
	return not is_instance_valid(ia) or ia.modo == ""


## O motorista resolveu fugir, mas só é fuga quando o carro sai do lugar: preso no trânsito, ele desiste e se entrega.
## "" = parou e se entregou; "fugiu" = foi embora de verdade.
func _confirmar_fuga() -> String:
	var origem: Vector3 = _veiculo.global_position
	var espera := ESPERA_FUGA
	var avisou := false
	Jogo.destravar("abordagem")
	while vale() and _veiculo.get("em_fuga"):
		if _veiculo.global_position.distance_to(origem) > ARRANCOU or _veiculo.velocidade_kmh() > 25.0:
			Jogo.travar("abordagem")
			return _carro_fugiu()
		espera -= await _quadro()
		if not avisou and espera < ESPERA_FUGA - 1.0 and vale() and _veiculo.get("em_fuga") and _veiculo.velocidade_kmh() < 9.0:
			avisou = true
			Interface.notificar("O motorista quer fugir, mas está preso no trânsito. Fique perto do carro.", "ruim")
		if espera <= 0.0 and vale() and _veiculo.get("em_fuga"):
			_veiculo.parar_ia()
			_veiculo.entregar_se()
			_veiculo.fuga_encerrada.emit("desistiu")
	# A ordem de parar já foi dada: espera o carro acabar de frear.
	var freada := 4.0
	while vale() and freada > 0.0 and not _parou_de_vez():
		freada -= await _quadro()
	if not vale():
		return "interrompida"
	Jogo.travar("abordagem")
	if not _parou_de_vez():
		Interface.notificar("Você perdeu o carro de vista.", "ruim")
		return "fugiu"
	_ficha_carro["tentou_fugir"] = true
	Interface.notificar("Sem saída, o motorista se entregou.", "bom")
	return ""


func _prefixo() -> String:
	return Copom.vtr() if Copom.has_method("vtr") and Quartel.em_servico else Jogo.nome_guerra.capitalize()


## Só chega aqui com o carro indo embora. Quem já foi anunciado em fuga não é anunciado de novo.
func _carro_fugiu() -> String:
	_ficha_carro["tentou_fugir"] = true
	if _dono.acompanhar_fuga(_veiculo, not _blitz):
		Copom.transmitir(_prefixo(), "Copom, veículo placa %s não obedeceu à parada e segue em fuga. QTH %s." % [
			_ficha_carro.get("placa", ""), Mundo.endereco_em(_veiculo.global_position)])
		Interface.notificar("O carro fugiu. Vá atrás: ele para se ficar sem saída.", "ruim")
	else:
		Interface.notificar("O carro ainda está em fuga.", "ruim")
	return "fugiu"


## Jogador na viatura precisa encostar atrás, descer e ir até a janela.
func _chegar_a_janela() -> bool:
	if _perto_da_janela():
		return vale()
	Jogo.destravar("abordagem")
	Interface.notificar("O carro parou. Vá até a janela do motorista.")
	var espera := 75.0
	while vale() and espera > 0.0 and not _perto_da_janela():
		espera -= await _quadro()
	if not vale():
		return false
	Jogo.travar("abordagem")
	if espera <= 0.0:
		Interface.notificar("Você demorou e o motorista foi embora.")
	return espera > 0.0


func _perto_da_janela() -> bool:
	return vale() and not is_instance_valid(Jogo.jogador.veiculo) \
		and Jogo.jogador.global_position.distance_to(_veiculo.global_position) < 4.6


func _titulo_carro() -> String:
	return "%s %s, placa %s" % [str(_ficha_carro.get("modelo", "veículo")).capitalize(), _ficha_carro.get("cor", ""), _ficha_carro.get("placa", "")]


## Carro parado sem ninguém dentro: dá para consultar, conferir e registrar.
func _estacionado() -> String:
	_ficha = Populacao.nova_ficha("civil")
	_preparar_conversa()
	_conversa.motivo_dito = "estacionado" # não há a quem explicar
	_ultima_nota = "Ninguém dentro nem por perto."
	for i in LIMITE_MENUS:
		var roubado := _conversa.cabivel() == "detido"
		var o := await _perguntar(_titulo_carro(), _descricao_inicial() + "\n" + _ultima_nota, [
			{"id": "placa", "texto": "Consultar a placa no rádio", "dica": "Mostra se há queixa de roubo ou furto.", "bloqueada": "Já consultada." if _placa_vista else ""},
			{"id": "sinais", "texto": "Conferir placa, lacre e chassi", "dica": "Número mexido é crime.", "bloqueada": "Já conferiu." if _sinais_vistos else ""},
			{"id": "recolher", "texto": "Registrar o achado e chamar o guincho", "dica": "Para carro com queixa ou identificação mexida.", "bloqueada": "" if roubado else "Nada consta contra o carro."},
			{"id": "sair", "texto": "Seguir a ronda", "dica": "Deixa o carro onde está."}])
		if not vale():
			return "interrompida"
		match o:
			"placa":
				await _consultar_placa()
			"sinais":
				_sinais_vistos = true
				_ultima_nota = _conversa.conferir_sinais()
			"recolher":
				Copom.transmitir(_prefixo(), "Copom, veículo placa %s, produto de crime, localizado sem ocupante. QTH %s." % [
					_ficha_carro.get("placa", ""), Mundo.endereco_em(_veiculo.global_position)])
				return "recolhido"
			_:
				return "liberado"
		if not vale():
			return "interrompida"
	return "liberado"


# --- Laço da conversa ---

func _laco() -> String:
	for i in LIMITE_MENUS:
		if not vale():
			return "interrompida"
		var o := await _perguntar(_titulo(), _texto_do_momento(), _opcoes(), _tempo_para_pensar())
		if not vale():
			return "interrompida"
		var fim := await _executar(o)
		if fim != "":
			return fim
	return "liberado"


func _texto_do_momento() -> String:
	_olhar_para_ele()
	_rotular()
	var p := _conversa.postura()
	if _pessoa:
		_pessoa.animar(p.anim)
		_pessoa.olhar_para(Jogo.jogador.global_position)
		_recuar_se_acuado(p.chave)
	var linhas: Array[String] = []
	if _ultima_fala != "":
		linhas.append("“%s”" % _ultima_fala)
	if _ultima_nota != "":
		linhas.append(_ultima_nota)
	linhas.append(_falas.postura(p.chave))
	_ultima_nota = ""
	return "\n".join(linhas)


## Quem procura uma saída vai abrindo distância aos poucos. É aviso para quem estiver olhando.
func _recuar_se_acuado(postura: String) -> void:
	if postura == "pronto_para_correr" and not _conversa.posicionado and not _conversa.no_carro and not _tensa:
		_tensa = true
		Vida.mudar_estresse(2.0)
		if _apoio:
			return
		Interface.notificar("Fique atento às mãos e aos pés.", "ruim")


## Com a pessoa no limite, hesitar também é uma escolha.
func _tempo_para_pensar() -> float:
	if _conversa.contido or _conversa.tensao < 76.0:
		return 0.0
	return 20.0 * Vida.fator_paciencia()


func _opcoes() -> Array:
	var c := _conversa
	var ops: Array = [{"id": "tom", "texto": "Mudar o jeito de falar" if c.verbalizou else "Se apresentar", "dica": "Agora: %s. Calma baixa a tensão, dureza assusta." % c.tom}]
	if not _veiculo:
		ops.append({"id": "documento", "texto": "Pedir documento", "dica": "Com o nome, dá para consultar no rádio.", "bloqueada": "" if c.identificacao == "" else "Já se identificou."})
	else:
		ops.append({"id": "papeis", "texto": "Documentos e placa", "dica": "Comece por aqui: queixa do carro e da pessoa."})
		ops.append({"id": "olhar_carro", "texto": "Olhar o carro", "dica": "Chassi, lacre e busca lá dentro."})
	ops.append({"id": "perguntar", "texto": "Perguntar", "dica": "Resposta que não bate aumenta a suspeita."})
	ops.append({"id": "motivo", "texto": "Explicar o motivo da abordagem", "dica": "Acalma a pessoa e evita reclamação.", "bloqueada": "" if c.motivo_dito in ["", "rotina"] else "Já explicou."})
	if c.no_carro:
		ops.append({"id": "descer", "texto": "Mandar descer", "dica": "Para poder revistar. Quem deve pode reagir."})
	else:
		ops.append({"id": "posicionar", "texto": "Mandar virar, mãos na cabeça", "dica": "Mais seguro. Constrange quem não deve nada.",
			"bloqueada": "" if not c.posicionado else "Já está em posição."})
		ops.append({"id": "busca", "texto": "Busca pessoal", "dica": _dica_busca(), "bloqueada": "" if not c.revistado else "Já revistou."})
	if not _veiculo:
		ops.append({"id": "radio", "texto": "Consultar o nome no rádio", "dica": "Mostra se é procurado pela Justiça.", "bloqueada": _veto_consulta()})
	ops.append({"id": "apoio", "texto": "Pedir apoio", "dica": "Chama outra viatura até aqui.", "bloqueada": "" if not _apoio else "Apoio já pedido."})
	ops.append({"id": "decidir", "texto": "Encerrar a abordagem", "dica": _dica_provas()})
	return ops


func _dica_busca() -> String:
	if not _conversa.suspeita_fundada():
		return "Ainda sem fundada suspeita: revistar agora é excesso."
	return "Feita por policial feminina. Demora mais." if _ficha.get("genero", "m") == "f" else "Mostra se há arma, droga ou objeto de crime."


func _veto_consulta() -> String:
	if _conversa.consultado:
		return "Já consultado."
	return "" if _conversa.identificacao != "" else "Precisa de nome ou documento."


func _dica_provas() -> String:
	var p: Array = _conversa.provas.crime + _conversa.provas.infracao
	return "Até agora: %s." % ", ".join(p) if not p.is_empty() else "Nada contra a pessoa até agora."


## Executa a escolha. Devolve "" para continuar conversando ou a decisão que encerra.
func _executar(o: String) -> String:
	match o:
		"":
			# Tempo esgotado diante de alguém no limite.
			_ultima_nota = "Você hesitou."
			_conversa.tensao = minf(100.0, _conversa.tensao + 3.0)
			return await _mostrar(_conversa.agir("hesitar"))
		"tom":
			var t := await _perguntar("Jeito de falar", "", [
				{"id": "calmo", "texto": "Com calma", "dica": "Acalma. Folgado aproveita."},
				{"id": "firme", "texto": "Firme", "dica": "Claro e sem grito."},
				{"id": "duro", "texto": "Duro", "dica": "Encurta a conversa. Pode virar excesso."},
				{"id": SOLTA, "texto": SOLTA}])
			if t in ["calmo", "firme", "duro"] and vale():
				return await _mostrar(_conversa.agir("tom" if _conversa.verbalizou else "verbalizar", t))
		"documento", "posicionar", "doc_carro":
			return await _mostrar(_conversa.agir(o))
		"papeis":
			return await _papeis()
		"olhar_carro":
			return await _olhar_carro()
		"perguntar":
			return await _menu_perguntas()
		"motivo":
			return await _menu_motivo()
		"descer":
			return await _descer()
		"busca":
			return await _busca()
		"radio":
			return await _consultar_pessoa()
		"apoio":
			_apoio = true
			# O rádio abre as próprias perguntas: espera terminar antes de voltar ao menu.
			await Copom.pedir_apoio("Apoio em abordagem", 3 if _conversa.tensao > 70.0 else 2)
			_ultima_nota = "Apoio pedido."
		"decidir":
			return await _decidir()
	return ""


func _papeis() -> String:
	var c := _conversa
	var o := await _perguntar("Documentos e placa", "", [
		{"id": "documento", "texto": "Habilitação do condutor", "dica": "Dá o nome para consultar. Sem habilitação é infração.", "bloqueada": "" if c.identificacao == "" else "Já conferida."},
		{"id": "doc_carro", "texto": "Documento do carro", "dica": "Mostra se o licenciamento está em dia."},
		{"id": "placa", "texto": "Consultar a placa no rádio", "dica": "Mostra se há queixa de roubo ou furto.", "bloqueada": "" if not _placa_vista else "Já consultada."},
		{"id": "radio", "texto": "Consultar o condutor no rádio", "dica": "Mostra se é procurado pela Justiça.", "bloqueada": _veto_consulta()},
		{"id": SOLTA, "texto": SOLTA}])
	if not vale():
		return "interrompida"
	match o:
		"documento", "doc_carro":
			return await _mostrar(c.agir(o))
		"placa":
			return await _consultar_placa()
		"radio":
			return await _consultar_pessoa()
	return ""


func _olhar_carro() -> String:
	var c := _conversa
	var o := await _perguntar("Olhar o carro", "", [
		{"id": "sinais", "texto": "Conferir placa, lacre e chassi", "dica": "Número mexido é crime.", "bloqueada": "" if not _sinais_vistos else "Já conferiu."},
		{"id": "busca_carro", "texto": "Busca no veículo", "dica": _dica_busca() if not c.suspeita_fundada() else "Porta-malas e bancos.",
			"bloqueada": "" if not c.carro_revistado else "Já revistou."},
		{"id": SOLTA, "texto": SOLTA}])
	if not vale():
		return "interrompida"
	match o:
		"sinais":
			_ultima_nota = c.conferir_sinais()
			_sinais_vistos = c.tem_fato("adulteracao") or not _ficha_carro.get("adulterado", false)
		"busca_carro":
			var fim := await _mostrar_pedido(c.agir("busca_carro"))
			if fim != "" or not _cedeu:
				return fim
			await _esperar(2.0)
			if not vale():
				return "interrompida"
			_contar_achados(c.revistar_carro(), "No carro, nada fora do lugar.")
	return ""


func _menu_perguntas() -> String:
	var ops: Array = [
		{"id": "destino", "texto": "De onde vem e para onde vai", "dica": "Quem esconde algo costuma se enrolar."},
		{"id": "ilicito", "texto": "Se tem algo ilegal", "dica": "Tratada com calma, a pessoa pode contar."},
		{"id": "passagem", "texto": "Se tem pendência na Justiça", "dica": "Passagem antiga não é motivo para revistar."}]
	var f := _fato_principal()
	if not f.is_empty():
		ops.append({"id": "fato", "texto": "Sobre o que você viu", "dica": f.texto})
	ops.append({"id": SOLTA, "texto": SOLTA})
	var o := await _perguntar("Perguntar", "", ops)
	if not vale():
		return "interrompida"
	if o == SOLTA or o == "":
		return ""
	if not f.is_empty():
		_marcar_fato(f)
	return await _mostrar(_conversa.agir("pergunta", o))


func _fato_principal() -> Dictionary:
	var melhor := {}
	for f in _conversa.fatos:
		if melhor.is_empty() or f.peso > melhor.peso:
			melhor = f
	return melhor


func _marcar_fato(f: Dictionary) -> void:
	var texto: String = f.fala.format(_marcas)
	_marcas["fato"] = texto
	_marcas["fato_mai"] = texto.left(1).to_upper() + texto.substr(1)


func _menu_motivo() -> String:
	var ops: Array = []
	for f in _conversa.fatos:
		ops.append({"id": f.id, "texto": f.texto, "dica": "Motivo real: acalma e ajuda a conversa."})
	if _blitz:
		ops.append({"id": "fiscalizacao", "texto": "Fiscalização de trânsito", "dica": "Vale para parar e pedir documento."})
	ops.append({"id": "rotina", "texto": "“É rotina.”", "dica": "Não explica nada e irrita."})
	ops.append({"id": SOLTA, "texto": SOLTA})
	var o := await _perguntar("Qual foi o motivo?", "Só entra o que você viu ou recebeu." if not _conversa.fatos.is_empty() else "Você não tem um fato para dar.", ops)
	if not vale():
		return "interrompida"
	if o == SOLTA or o == "":
		return ""
	for f in _conversa.fatos:
		if f.id == o:
			_marcar_fato(f)
	return await _mostrar(_conversa.agir("justificar", o))


func _descer() -> String:
	var fim := await _mostrar_pedido(_conversa.agir("descer"))
	if fim != "" or not _cedeu:
		return fim
	return "" if await _tirar_do_carro() else "interrompida"


## Passa o condutor para fora. Sem lugar ou sem corpo disponível, a conversa segue pela janela.
func _tirar_do_carro() -> bool:
	if _desembarcou:
		return true
	if _veiculo.has_method("fazer_descer"):
		var n: Node3D = _veiculo.fazer_descer()
		if is_instance_valid(n):
			_pessoa = n
			_ficha = n.ficha
	if _pessoa == null:
		_conversa.no_carro = true
		_ultima_nota = "A porta não abre deste lado."
		return true
	_desembarcou = true
	Audio.tocar("porta_carro", _veiculo.global_position)
	_pessoa.ficha["reacao_forcada"] = "obedeceu"
	_pessoa.mandar_parar(Jogo.jogador)
	_pessoa.ficha["reacao_forcada"] = ""
	_pessoa.olhar_para(Jogo.jogador.global_position)
	await _esperar(0.8)
	return vale()


func _busca() -> String:
	var a := _conversa.agir("busca")
	if _ficha.get("genero", "m") == "f" and a.cedeu:
		a.pm = "busca_feminina"
	var fim := await _mostrar_pedido(a)
	if fim != "" or not _cedeu:
		return fim
	await _esperar(3.0 if _ficha.get("genero", "m") == "f" else 1.8)
	if not vale():
		return "interrompida"
	var novos := _conversa.revistar()
	_contar_achados(novos, "Nada de ilegal.")
	_ele_diz({"crime": "achado_crime", "infracao": "achado_infracao"}.get(Fatos.pior(novos), "busca_limpa"))
	# O que foi encontrado sai da mão da pessoa: desarmada a partir daqui.
	if _ficha.get("armado", "") != "":
		_ficha["arma_largada"] = _ficha["armado"]
		_ficha["armado"] = ""
	return ""


func _contar_achados(novos: Array[Dictionary], vazio: String) -> void:
	var ilegais := novos.filter(func(a: Dictionary) -> bool: return a.ilicito)
	if ilegais.is_empty():
		var comuns := novos.map(func(a: Dictionary) -> String: return a.nome)
		_ultima_nota = vazio if comuns.is_empty() else "%s Só %s." % [vazio, ", ".join(comuns)]
		return
	_ultima_nota = "Encontrado: %s." % ", ".join(ilegais.map(func(a: Dictionary) -> String: return a.nome))
	Vida.praticar("percepcao", 0.8)


func _consultar_pessoa() -> String:
	var falso := _conversa.identificacao == "nome_falso"
	_ele_diz("espera_radio")
	var r: Dictionary = {}
	if Copom.has_method("consultar_pessoa"):
		r = await Copom.call("consultar_pessoa", _ficha.get("nome", ""), _ficha.get("documento", ""), {} if falso else _ficha)
	else:
		Copom.transmitir(_prefixo(), "Copom, consulta de pessoa: %s." % _ficha.get("nome", ""))
		await _esperar(2.0)
		r = {"encontrado": not falso, "procurado": not falso and _ficha.get("procurado", false), "antecedentes": [] if falso else _ficha.get("antecedentes", [])}
	if not vale():
		return "interrompida"
	if r.is_empty():
		_ultima_nota = "O Copom não respondeu."
		return ""
	var e := _conversa.resultado_consulta(r)
	_ultima_nota = e.narra
	if e.npc == "procurado" and str(r.get("motivo", "")) != "":
		_ultima_nota = "Consta mandado: %s." % r.motivo
	if e.npc != "espera_radio":
		_ele_diz(e.npc)
		await _esperar(1.0)
	return await _tratar_evento(e.evento)


func _consultar_placa() -> String:
	var r: Variant = await Copom.consultar_placa(str(_ficha_carro.get("placa", "")))
	if not vale():
		return "interrompida"
	if not r is Dictionary or r.is_empty():
		_ultima_nota = "Sem resposta para essa placa."
		return ""
	# O jogador pode ter soletrado outra placa: o que voltou não vale para este carro.
	if str(r.get("placa_falada", _ficha_carro.get("placa", ""))).to_upper() != str(_ficha_carro.get("placa", "")).to_upper():
		_ultima_nota = "A placa que voltou não é a deste carro."
		return ""
	_placa_vista = true
	var evento := _conversa.resultado_placa(r)
	_ultima_nota = {"roubado": "Consta queixa de roubo.", "furtado": "Consta queixa de furto.",
		"licenciamento_vencido": "Licenciamento vencido."}.get(str(r.get("situacao", "")), "Placa sem novidade.")
	return await _tratar_evento(evento)


func _decidir() -> String:
	var c := _conversa
	var o := await _perguntar("Encerrar a abordagem", _dica_provas(), [
		{"id": "liberado", "texto": "Agradecer, orientar e liberar", "dica": "Cuidado: há motivo para agir." if c.cabivel() != "liberado" else "Encerra bem e evita reclamação."},
		{"id": "mandado_embora", "texto": "Mandar seguir, sem explicar", "dica": "Rápido, mas pode virar reclamação."},
		{"id": "autuado", "texto": "Registrar a autuação", "dica": "Por: %s." % ", ".join(c.provas.infracao) if not c.provas.infracao.is_empty() else "Você não tem infração constatada: seria excesso."},
		{"id": "detido", "texto": "Deter, algemar e conduzir", "dica": "Por: %s." % ", ".join(c.provas.crime) if not c.provas.crime.is_empty() else "Você não tem crime constatado: seria abuso."},
		{"id": SOLTA, "texto": SOLTA}])
	if not vale():
		return "interrompida"
	match o:
		"liberado", "mandado_embora":
			_dizer(_falas.pm("liberar" if o == "liberado" else o, c.tom, _marcas))
			return o
		"autuado":
			_dizer(_falas.pm("autuar", c.tom, _marcas))
			Audio.tocar("papel", Jogo.jogador.global_position)
			await _esperar(1.0)
			if not vale():
				return "interrompida"
			_ele_diz("autuado_aceita" if c.cabivel() != "liberado" else "autuado_injusto")
			return o
		"detido":
			return await _deter()
	return ""


func _deter() -> String:
	var c := _conversa
	_dizer(_falas.pm("deter", c.tom, _marcas))
	_verbalizou_combate()
	await _esperar(1.0)
	if not vale():
		return "interrompida"
	if c.no_carro and not await _tirar_do_carro():
		return "interrompida"
	if _pessoa == null:
		return ""
	c.no_carro = false
	var fim := await _tratar_evento(c.reacao_a_prisao())
	if fim != "":
		return fim
	_pessoa.algemar()
	Jogo.jogador.animar("algemar", 1.6)
	Audio.tocar("algema", _pessoa.global_position)
	_ele_diz("detido_culpado" if c.cabivel() == "detido" else "detido_inocente")
	Eventos.npc_detido.emit(_pessoa)
	await _esperar(1.0)
	return "detido"


# --- Mostrar no mundo ---

var _cedeu := true


func _mostrar_pedido(a: Dictionary) -> String:
	_cedeu = a.cedeu
	return await _mostrar(a)


## Fala do policial, resposta e corpo do abordado. Devolve a decisão se a reação encerrou tudo.
func _mostrar(a: Dictionary) -> String:
	_mostrar_pm(a)
	if a.estresse > 0.0:
		Vida.mudar_estresse(a.estresse)
	await _esperar(0.7)
	if not vale():
		return "interrompida"
	if a.evento != "":
		return await _tratar_evento(a.evento)
	if a.npc != "":
		_ele_diz(a.npc)
	if a.anim != "" and _pessoa:
		_pessoa.animar(a.anim)
	if a.narra != "":
		_ultima_nota = a.narra
	await _esperar(0.9)
	return "" if vale() else "interrompida"


func _mostrar_pm(a: Dictionary) -> void:
	var texto := _falas.pm(a.pm, a.tom, _marcas)
	if texto != "":
		_dizer(texto)
	if a.escapou:
		_ultima_nota = "Saiu mais duro do que você queria."
		Interface.notificar(_ultima_nota, "ruim")


func _dizer(texto: String) -> void:
	Interface.legenda(Jogo.nome_guerra.capitalize(), texto, 3.0)


func _ele_diz(chave: String) -> void:
	var t: String = _ficha.get("temperamento", "calmo")
	_ultima_fala = _falas.npc(chave, t, _marcas)
	if _ultima_fala == "":
		return
	if _pessoa and is_instance_valid(_pessoa):
		_pessoa.falar(_ultima_fala, 3.0)
	else:
		Interface.legenda("Condutora" if _ficha.get("genero", "m") == "f" else "Condutor", _ultima_fala, 3.0)


## Menu com ids em vez de índices. "" = cancelado ou tempo esgotado.
func _perguntar(titulo: String, texto: String, ops: Array, segundos: float = 0.0) -> String:
	var i: int = await Interface.escolher(titulo, texto, ops, segundos)
	return ops[i].id if i >= 0 and i < ops.size() else ""


func _esperar(segundos: float) -> void:
	if _dono.ritmo > 0.0:
		await _dono.get_tree().create_timer(segundos * _dono.ritmo, false).timeout
	else:
		await _dono.get_tree().process_frame


## Espera um quadro de física e devolve quanto de jogo passou (0 em pausa).
func _quadro() -> float:
	await _dono.get_tree().physics_frame
	return 0.0 if _dono.get_tree().paused else 1.0 / Engine.physics_ticks_per_second


func _verbalizou_combate() -> void:
	if _pessoa and Combate.has_method("verbalizou"):
		Combate.call("verbalizou", _pessoa)


# --- Fuga, luta e arma ---

func _tratar_evento(evento: String) -> String:
	if evento == "":
		return ""
	return await _apos_reacao(evento, false)


## Conduz a reação até o desfecho. "" = pessoa contida, a conversa continua. `ja_agiu`: o NPC já saiu correndo ou atacando.
func _apos_reacao(evento: String, ja_agiu: bool) -> String:
	# Sem corpo fora do carro (na janela ou na hora de descer), a reação é com o veículo.
	if _conversa.no_carro or _pessoa == null:
		if evento == "fuga":
			_ele_diz("fuga")
			_veiculo.fugir_de(Jogo.jogador)
			var fim := await _confirmar_fuga()
			if fim != "":
				return fim
			if not await _chegar_a_janela():
				return "interrompida" if not vale() else "liberado"
			_conversa.desistir_da_fuga()
			_ele_diz("pego")
			return ""
		if not await _tirar_do_carro():
			return "interrompida"
		if _pessoa == null or _conversa.no_carro:
			return ""
	if evento != "luta": # a luta já cobra o próprio estresse
		Vida.mudar_estresse(5.0)
	_ele_diz(evento)
	match evento:
		"fuga":
			if not ja_agiu:
				_pessoa.fugir_de(Jogo.jogador)
			_dizer(_falas.pm("perseguir", "", _marcas))
			Interface.notificar("Correu! Alcance a pessoa.", "ruim")
			Vida.mudar_energia(-6.0)
		"luta":
			if not ja_agiu:
				_pessoa.agredir(Jogo.jogador)
		"saque":
			if await _arma_na_mao(ja_agiu):
				_conversa.conter("arma")
				_parou = true
				return ""
			if not vale():
				return "interrompida"
	Jogo.destravar("abordagem")
	var luta_antes: Variant = Combate.get("ultima_luta")
	var desfecho := await _acompanhar()
	if not vale():
		return "interrompida"
	var luta: Variant = Combate.get("ultima_luta")
	if luta is Dictionary and not is_same(luta, luta_antes) and int(luta.get("excesso", 0)) > 0:
		_conversa.excesso_na_luta()
	if desfecho in ["abatido", "jogador_caiu"]:
		_conversa.recolher_arma()
	if _ficha.get("arma_na_mao", false):
		_ficha["arma_na_mao"] = false
	Jogo.travar("abordagem")
	match desfecho:
		"contido":
			_conversa.conter({"fuga": "fuga", "luta": "luta", "saque": "arma"}[evento])
			_parou = true
			_ele_diz("pego")
			return ""
		"escapou":
			Interface.notificar("Você perdeu a pessoa de vista.", "ruim")
			return "fugiu"
	return "luta"


## Instante em que a arma aparece. Devolve true se largou sem ninguém se ferir.
func _arma_na_mao(ja_agiu: bool) -> bool:
	var arma := str(_ficha.get("armado", "arma"))
	_ficha["arma_na_mao"] = true
	if not ja_agiu:
		_pessoa.animar("mirar")
	Interface.notificar("%s na mão!" % Fatos.nome_arma(arma), "ruim")
	var tem_arma: bool = not Combate.armas_cauteladas.is_empty() or Combate.arma_atual != ""
	var o := await _perguntar("Arma na mão", "Você tem um instante.", [
		{"id": "largar", "texto": "Mandar largar a arma", "dica": "Pode largar ou atacar."},
		{"id": "sacar", "texto": "Sacar e dar a ordem", "dica": "Mais chance de a pessoa largar.", "bloqueada": "" if tem_arma else "Você está desarmado."},
		{"id": "recuar", "texto": "Recuar e pedir apoio", "dica": "Distância é proteção."}], 5.0 * Vida.fator_paciencia())
	if not vale():
		return false
	var chance := 0.0
	match o:
		"largar", "sacar":
			_dizer(_falas.pm("largar_arma", "", _marcas))
			_verbalizou_combate()
			chance = 0.34 * Vida.fator_controle() + (0.16 if o == "sacar" else 0.0)
			if o == "sacar" and Combate.arma_atual == "":
				Combate.sacar(str(Combate.armas_cauteladas[0]))
			if _ficha.get("temperamento", "") == "agressivo":
				chance -= 0.12
			elif _ficha.get("temperamento", "") in ["assustado", "calmo"]:
				chance += 0.15
		"recuar":
			_apoio = true
			Copom.pedir_apoio("Indivíduo armado", 3)
			chance = 0.18
	if not ja_agiu and _rng.randf() < chance:
		_ficha["arma_na_mao"] = false
		_ficha["armado"] = ""
		_ficha["arma_largada"] = arma
		_ele_diz("larga")
		_pessoa.render()
		await _esperar(0.8)
		return vale()
	_pessoa.agredir(Jogo.jogador)
	return false


## Observa a pessoa enquanto o jogador corre, luta ou se protege.
## "contido" | "escapou" | "abatido" | "jogador_caiu" | "interrompida"
func _acompanhar() -> String:
	var limite := 100.0
	var colado := 0.0
	while vale():
		if _jogador_caiu:
			return "jogador_caiu"
		var estado: String = _pessoa.estado
		var d: float = _pessoa.global_position.distance_to(Jogo.jogador.global_position)
		if estado in FORA_DE_ACAO:
			return "abatido"
		if estado in ["rendido", "algemado"]:
			return "contido" if await _chegar_no_rendido() else "escapou"
		if estado != "fugindo" and estado != "agredindo":
			return "escapou" # quem despistou volta a andar como se nada fosse
		if estado == "fugindo":
			if d > 80.0:
				return "escapou"
			# Mão no ombro por um instante basta: quem foi alcançado para ou encara.
			colado = colado + 1.0 / Engine.physics_ticks_per_second if d < 1.5 and not is_instance_valid(Jogo.jogador.veiculo) else 0.0
			if colado > 0.35:
				if _ficha.get("temperamento", "") == "agressivo" and _rng.randf() < 0.4:
					_pessoa.agredir(Jogo.jogador)
				else:
					_pessoa.render()
				colado = 0.0
		limite -= await _quadro()
		if limite <= 0.0:
			return "escapou"
	return "interrompida"


func _chegar_no_rendido() -> bool:
	var espera := 25.0
	while vale() and espera > 0.0 and (_pessoa.global_position.distance_to(Jogo.jogador.global_position) > 3.2 or is_instance_valid(Jogo.jogador.veiculo)):
		espera -= await _quadro()
	return vale() and espera > 0.0


# --- Fechamento ---

func _fechar(decisao: String) -> Dictionary:
	if morta:
		return _desistir()
	if _conversa == null: # veículo que não chegou a ser abordado de perto
		if _ficha.is_empty():
			_ficha = Populacao.nova_ficha("civil")
		var vistos: Array[Dictionary] = []
		if is_instance_valid(_alvo):
			vistos = _observar()
		_conversa = Conversa.new(_ficha, {"blitz": _blitz}, vistos, _rng, _ficha_carro)
	var interrompida := decisao == "interrompida"
	var sem_conversa := not _parou and decisao == "liberado"
	var r := _conversa.encerrar({"interrompida": "luta" if _jogador_caiu else "liberado", "recolhido": "detido"}.get(decisao, decisao))
	if decisao == "recolhido":
		r.merge({"decisao": "autuado", "correto": true, "avaliacao": "correta", "excessos": 0, "excessos_lista": [], "reclamacao": false,
			"explicacao": "Veículo produto de crime localizado e recolhido."}, true)
	elif sem_conversa or interrompida:
		# Ninguém chegou a ser parado: não há o que cobrar do policial além de ter desistido.
		r.merge({"correto": not _conversa.suspeita_em_aberto(), "avaliacao": "omissa" if _conversa.suspeita_em_aberto() and not interrompida else "correta",
			"excessos": 0, "excessos_lista": [], "reclamacao": false, "explicacao": "A abordagem não chegou a acontecer."}, true)
	r.merge({"bairro": Mundo.bairro_em(Jogo.jogador.global_position) if is_instance_valid(Jogo.jogador) else "",
		"a_paisana": _paisana != "", "blitz": _blitz, "desembarcou": _desembarcou, "apoio": _apoio,
		"condutor": _pessoa if _pessoa and is_instance_valid(_pessoa) else null,
		"veiculo": {"placa": _ficha_carro.get("placa", ""), "medidas": r.medidas} if _veiculo else {}}, true)
	_ficha.erase("rotulo")
	if not interrompida and r.decisao in ["liberado", "autuado", "detido"] and not sem_conversa:
		_ficha_carro.erase("tentou_fugir")
	if vale() and not interrompida:
		if not sem_conversa:
			_ultimas_palavras(r)
			_efeitos_no_policial(r)
		_soltar_alvo(r.decisao, decisao == "recolhido")
	return r


func _ultimas_palavras(r: Dictionary) -> void:
	if r.decisao in ["liberado", "autuado"]:
		if r.reclamacao:
			_ele_diz("reclama")
		elif r.decisao == "liberado":
			_ele_diz("liberado_bem" if r.tratamento >= 50 else "liberado_mal")
	if r.decisao in ["liberado", "autuado", "detido"]:
		var falhas: Array = r.excessos_lista.map(func(e: Dictionary) -> String: return e.texto)
		var texto: String = r.explicacao
		if not falhas.is_empty():
			texto += " " + str(falhas[0])
		Interface.notificar(texto, "bom" if r.correto and falhas.is_empty() else ("info" if r.correto else "ruim"))


func _efeitos_no_policial(r: Dictionary) -> void:
	var peso := _conversa.peso_excessos()
	if r.decisao in ["liberado", "autuado", "detido"]:
		Vida.praticar("comunicacao", clampf((r.tratamento - 30.0) / 60.0, 0.1, 1.0) if peso < 4 else -0.5)
		# Segurar a onda com quem provoca é o que treina o controle.
		if _ficha.get("temperamento", "") in ["folgado", "agressivo"]:
			Vida.praticar("controle_emocional", 1.0 if _conversa.duros() == 0 else -0.4)
	Vida.mudar_estresse(1.0 if r.decisao != "liberado" else (-0.5 if r.tratamento > 70 else 0.5))


func _soltar_alvo(decisao: String, recolhido: bool) -> void:
	if decisao in ["liberado", "autuado"] and _pessoa and not _pessoa.estado in FORA_DE_ACAO:
		if _desembarcou and not _blitz and _veiculo and not "recolhido" in _conversa.medidas:
			if not _veiculo.has_method("liberar_abordagem"):
				_veiculo.entrar(_pessoa, "motorista")
		else:
			_pessoa.soltar()
	if _veiculo == null or _blitz or recolhido or decisao in ["fugiu", "detido", "luta"]:
		return
	# Carro sem licenciamento fica: quem autuou não manda seguir.
	if decisao == "autuado" and "recolhido" in _conversa.medidas:
		return
	if _veiculo.has_method("liberar_abordagem"):
		_veiculo.liberar_abordagem()
