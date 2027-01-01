extends Node
## A viatura do turno, os colegas dentro e fora dela, o cartão de patrulha e a conversa pela tecla C.

const Convivio := preload("res://quartel/convivio.gd")

const ASSENTO := {"motorista": "motorista", "encarregado": "passageiro", "P2": "tras_esq", "P3": "tras_dir",
	"rocam": "motorista"}
const RAIO_PATIO := 42.0
const RAIO_META := 26.0
const MINUTOS_PARADO := 15
const FORA_DE_ACAO := ["caido", "morto"]
const ESPERA_EMBARQUE := 6.0
const ESPERA_RECOLHER := 16.0 ## segundos para os colegas voltarem sozinhos à viatura
const ESPERA_BRIGA := 20.0 ## quem está em luta quando o jogador embarca
const BUSCA_PERTO := 7.0 ## vindo buscar, a viatura para a esta distância do jogador
const COLEGA_PERDIDO := 40.0
const ESPERA_NA_RUA := 15 ## minutos parado por causa de alguém na calçada, com o jogador ainda sentado
const TRAVADO_PERTO := 4.0 ## segundos sem conseguir andar, já perto de quem chamou
const QUARTO := 0.25 ## abaixo disto o colega sugere abastecer
const MINUTOS_ABASTECER := 5
const ESPERA_NO_POSTO := 20 ## minutos sem andar nem chegar à bomba até desistir do posto
const TENTATIVAS_NO_POSTO := 2
const RETOMA := ["livre", "posto"] ## rumos que voltam depois de atender a rua ou uma ocorrência
## Lugares que entram no cartão. "parada": dá para ficar em frente sem fechar entrada de carro.
const NO_CARTAO := {"posto": "ronda", "estacionamento": "ronda", "quadra": "parada", "farmacia": "parada"}
const LONGE_DA_VIATURA := 35.0
const ACELERADO := 14.0

var viatura: Node3D
var corpos := {} ## id do colega -> NPC
## Para onde o colega motorista vai: {"tipo", "pos": [x, y, z], "urgente", "ate"}
var rumo := {}

## Passeio que o jogador escolheu ou ida ao posto (ver RETOMA), guardado enquanto se atende a rua ou uma ocorrência.
var _guardado := {}
var _perguntando := false ## a pergunta "Encostar?" está na tela
var _abastecendo := false
var _ofereceu_bomba := false ## já perguntou nesta parada na bomba
var _embarcando := {} ## id -> segundos que ainda espera antes de entrar de qualquer jeito
var _proximo_papo := 0
var _acelera_ate := -1
var _salvo := {}
var _vindo_buscar := false
var _avisou_sirene := -1 ## id da última ocorrência em que lembrou da sirene


func _ready() -> void:
	Eventos.veiculo_entrou.connect(_ao_embarcar)
	Eventos.veiculo_saiu.connect(_ao_desembarcar)
	Eventos.ocorrencia_criada.connect(_calma_acabou.unbind(1))
	Eventos.abordagem_iniciada.connect(_ao_abordar)
	Eventos.abordagem_encerrada.connect(func(_a: Node3D, _r: Dictionary) -> void: _ao_encerrar_abordagem.call_deferred())
	Eventos.jogador_ferido.connect(_calma_acabou.unbind(2))
	Eventos.ocorrencia_aceita.connect(_ao_aceitar)
	Eventos.operacao_iniciada.connect(_ao_iniciar_operacao)
	_ouvir_rua.call_deferred() # `Ocorrencias` fica pronto depois do quartel


func zerar() -> void:
	viatura = null
	corpos = {}
	rumo = {}
	_guardado = {}
	_perguntando = false
	_abastecendo = false
	_ofereceu_bomba = false
	_embarcando = {}
	_proximo_papo = 0
	_acelera_ate = -1
	_salvo = {}
	_vindo_buscar = false
	_avisou_sirene = -1


# --- Saída e recolhimento ---------------------------------------------------

func sair_do_patio() -> void:
	var t: Dictionary = Quartel.proximo_turno()
	if Mundo.em_interior():
		Mundo.sair_interior()
	if t.posto == "rocam":
		viatura = Veiculos.viatura_para_servico("moto_rocam", {"dona": "quartel"})
	else:
		var sorte := absi(hash("viatura%d" % t.inicio))
		viatura = Veiculos.viatura_para_servico(["viatura_sw4", "viatura_duster"][sorte % 2],
			{"dona": "quartel", "prefixo": "M-572%02d" % (1 + sorte / 2 % 9)})
	_ouvir_viatura()
	var lugar: String = ASSENTO[Quartel.funcao_no_turno(t.posto)]
	viatura.assentos_permitidos = [lugar]
	viatura.parar_ia()
	viatura.freio_mao = true
	_por_jogador_ao_lado(lugar)
	if t.posto != "rocam":
		for m: Dictionary in Quartel.equipe:
			_criar_corpo(m, true)
	Quartel.iniciar_servico()
	_proximo_papo = Relogio.minutos + randi_range(10, 18)
	if not Quartel.entregou_na_reserva:
		_alguem_fala("inicio")
		return
	Quartel.entregou_na_reserva = false
	if t.posto == "rocam":
		Interface.notificar("Bilhete na chave: \"Da última vez pegamos no tanque vazio. Custa abastecer?\"")
	else:
		_alguem_fala("tanque_vazio")


func _ouvir_viatura() -> void:
	viatura.chegou.connect(_ao_chegar)
	viatura.encostou.connect(_ao_chegar)


func voltar_ao_patio() -> void:
	Mundo.sair_interior()
	Quartel.turno_atual.pausa_ate = 0
	if viatura_no_patio():
		_por_jogador_ao_lado(Quartel.assento_do_jogador())


func _por_jogador_ao_lado(assento: String) -> void:
	var p: Vector3 = viatura.ponto_porta(assento)
	var fora: Vector3 = p - viatura.global_position
	fora = Vector3(fora.x, 0, fora.z).normalized()
	Jogo.jogador.teleportar(Transform3D(Basis.looking_at(-fora), p + fora * 0.35 + Vector3.UP * 0.1))


func _criar_corpo(m: Dictionary, sentado: bool) -> void:
	var assento: String = ASSENTO[m.funcao]
	var onde: Vector3 = viatura.ponto_porta(assento) + Vector3.UP * 0.05
	var n: Node3D = Populacao.criar(Convivio.ficha_corpo(m.id), onde, "quartel")
	if n == null:
		return
	corpos[m.id] = n
	Quartel.batalhao.conversavel(n, m.id, "viatura")
	if sentado:
		viatura.entrar(n, assento)


func viatura_no_patio() -> bool:
	return is_instance_valid(viatura) \
		and viatura.global_position.distance_to(Dados.vetor(Dados.lugar("batalhao").patio.centro)) < RAIO_PATIO


## Entrou no batalhão perto do fim do turno com a viatura no pátio: ela volta para a carga.
func conferir_patio() -> void:
	var t: Dictionary = Quartel.turno_atual
	if not t.has("metas") or t.devolvida or not t.saiu or not Ocorrencias.ativa.is_empty():
		return
	if Relogio.minutos >= t.fim - Quartel.batalhao.ANTECEDENCIA_FIM and viatura_no_patio():
		recolher()
		t.devolvida = true
		Interface.notificar("Viatura entregue no pátio.", "bom")


## Devolve a viatura e dispensa os colegas. Serve também quando o turno acaba à força.
func recolher() -> void:
	parar_de_acelerar()
	rumo = {}
	_guardado = {}
	_embarcando = {}
	_salvo = {}
	if is_instance_valid(viatura):
		if viatura.chegou.is_connected(_ao_chegar):
			viatura.chegou.disconnect(_ao_chegar)
			viatura.encostou.disconnect(_ao_chegar)
		Quartel.entregou_na_reserva = viatura.na_reserva()
		Veiculos.devolver_viatura(viatura)
	viatura = null
	for n: Variant in corpos.values():
		if is_instance_valid(n):
			n.queue_free()
	corpos = {}


# --- Consultas --------------------------------------------------------------

func corpos_validos() -> Array:
	return corpos.values().filter(func(n: Variant) -> bool:
		return is_instance_valid(n) and not n.is_queued_for_deletion() and n.estado not in FORA_DE_ACAO)


func _corpo(id: String) -> Node3D:
	var n: Variant = corpos.get(id)
	return n if is_instance_valid(n) and not n.is_queued_for_deletion() and n.estado not in FORA_DE_ACAO else null


func _embarcado() -> bool:
	return is_instance_valid(viatura) and Jogo.jogador != null and Jogo.jogador.veiculo == viatura


## Id de quem dirige, ou "" se o volante é do jogador (ou o motorista não está em condição).
func colega_motorista() -> String:
	if not is_instance_valid(viatura) or (Jogo.jogador != null and viatura.motorista == Jogo.jogador):
		return ""
	for m: Dictionary in Quartel.equipe:
		if m.funcao == "motorista" and _corpo(m.id) != null:
			return m.id
	return ""


func _ao_volante() -> bool:
	var n := _corpo(colega_motorista())
	return n != null and viatura.motorista == n


func _alguem_fora() -> bool:
	return Quartel.equipe.any(func(m: Dictionary) -> bool:
		var n := _corpo(m.id)
		return n != null and n.veiculo != viatura)


func _calmo() -> bool:
	return Quartel.disponivel() and Ocorrencias.ativa.is_empty() and not Abordagem.em_andamento


# --- Cartão de patrulha -----------------------------------------------------

## Pontos do turno: estacionamentos (parar um tempo) e rondas (passar por três lugares).
func criar_metas(t: Dictionary) -> Array:
	if t.posto != "patrulha":
		return []
	var ordem: Array = Quartel.batalhao.bairros_por_crime()
	ordem.erase(t.area)
	var r := []
	var usados := []
	for i in clampi((t.fim - t.inicio) / 144, 0, 9):
		var bairro: String = ordem[(i / 3) % ordem.size()] if i % 3 == 2 else t.area
		var semente := "%d_%d" % [t.inicio, i]
		var parada := i % 2 == 0
		var pontos := pontos_do_bairro(bairro, semente).slice(0, 1 if parada else 3)
		var nomes := pontos.map(func(_p: Array) -> String: return "")
		# Cada lugar entra uma vez por turno, no meio da ronda ou como ponto de parada.
		var lugares := lugares_do_bairro(bairro, semente).filter(func(l: String) -> bool:
			return not usados.has(l) and (not parada or NO_CARTAO[l] == "parada"))
		if not lugares.is_empty():
			var onde := pontos.size() / 2
			nomes[onde] = lugares[0]
			pontos[onde] = _em_frente(lugares[0])
			usados.append(lugares[0])
		r.append({"tipo": "estacionamento" if parada else "ronda", "bairro": bairro, "pontos": pontos, "lugares": nomes,
			"passo": 0, "minutos": 0})
	return r


## Lugares do cartão que ficam no bairro, em ordem sorteada pela semente.
static func lugares_do_bairro(bairro: String, semente: String) -> Array:
	var b: Dictionary = Dados.mapa().bairros[bairro]
	var r := NO_CARTAO.keys().filter(func(l: String) -> bool:
		var p: Array = Dados.lugar(l).porta
		return p[0] >= b.x[0] and p[0] < b.x[1] and p[2] >= b.z[0] and p[2] < b.z[1])
	r.sort_custom(func(p: String, q: String) -> bool: return hash(p + semente) < hash(q + semente))
	return r


## Ponto da faixa junto à calçada do lugar.
func _em_frente(lugar: String) -> Array:
	var p: Vector3 = Veiculos.malha.localizar(Dados.vetor(Dados.lugar(lugar).porta)).ponto
	return [roundi(p.x), 0, roundi(p.z)]


## Meios de quadra do bairro, em ordem sorteada pela semente. Sempre o mesmo resultado para a mesma semente.
static func pontos_do_bairro(bairro: String, semente: String) -> Array:
	var b: Dictionary = Dados.mapa().bairros[bairro]
	var meios := [-180, -60, 60, 180]
	var r := []
	for rua: Dictionary in Dados.mapa().ruas.norte_sul:
		for z: int in meios:
			if rua.x >= b.x[0] and rua.x < b.x[1] and z >= b.z[0] and z < b.z[1]:
				r.append([roundi(rua.x + rua.largura / 4.0), 0, z])
	for rua: Dictionary in Dados.mapa().ruas.leste_oeste:
		for x: int in meios:
			if rua.z >= b.z[0] and rua.z < b.z[1] and x >= b.x[0] and x < b.x[1]:
				r.append([x, 0, roundi(rua.z + rua.largura / 4.0)])
	r.sort_custom(func(p: Array, q: Array) -> bool: return hash([p, semente]) < hash([q, semente]))
	return r


func meta_atual() -> Dictionary:
	var t: Dictionary = Quartel.turno_atual
	return t.metas[t.meta] if t.meta < t.metas.size() else {}


func _andar_metas() -> void:
	var m := meta_atual()
	if m.is_empty() or not is_instance_valid(viatura):
		return
	var alvo := Dados.vetor(m.pontos[m.passo])
	if viatura.global_position.distance_to(alvo) > RAIO_META \
			or Jogo.jogador.global_position.distance_to(viatura.global_position) > 40.0:
		return
	if m.tipo == "ronda":
		m.passo += 1
		if m.passo < m.pontos.size():
			_seguir_cartao()
			Quartel.atualizar_objetivo()
			return
	else:
		if not viatura.parado():
			return
		m.minutos += 1
		if m.minutos < MINUTOS_PARADO:
			return
	var t: Dictionary = Quartel.turno_atual
	t.meta += 1
	t.metas_feitas += 1
	Carreira.pontuar(2, "Ponto do cartão de patrulha")
	Carreira.mudar_reputacao(m.bairro, 1.0)
	if t.meta >= t.metas.size():
		Carreira.pontuar(6, "Cartão de patrulha completo")
		Interface.notificar("Cartão de patrulha completo.", "bom")
	_seguir_cartao()
	Quartel.atualizar_objetivo()


func objetivo() -> Dictionary:
	var t: Dictionary = Quartel.turno_atual
	if not t.has("metas"):
		return {}
	var dentro := Mundo.interior_atual == "batalhao"
	var porta := Dados.vetor(Dados.lugar("batalhao").porta)
	if t.devolvida or Relogio.minutos >= t.fim:
		if dentro:
			return Quartel.batalhao.passo("Devolva a arma e encerre o turno", "armaria")
		if t.devolvida or not is_instance_valid(viatura) or (viatura_no_patio() and not _embarcado()):
			return {"texto": "Entre no batalhão e devolva a arma", "pos": porta}
		return {"texto": "Leve a viatura ao pátio do batalhão", "pos": Dados.vetor(Dados.lugar("batalhao").patio.saida)}
	if dentro:
		return Quartel.batalhao.passo("Volte à viatura", "saida_patio")
	if Mundo.em_interior() or t.posto == "rocam" or not is_instance_valid(viatura):
		return {}
	if t.pausa_ate > Relogio.minutos:
		return {"texto": "Refeição no batalhão", "pos": porta}
	if not _embarcado():
		return {"texto": "Embarque na %s" % t.viatura, "pos": viatura.global_position}
	if t.posto == "blitz":
		var p := _pos_blitz()
		return {"texto": "Blitz às 21h: %s" % Mundo.endereco_em(p), "pos": p}
	if rumo.get("tipo", "") == "rua":
		return {"texto": "Desça para agir ou siga a patrulha (C)" if rumo.has("flagrante") else "Veja o que a pessoa quer", "pos": Dados.vetor(rumo.pos)}
	if rumo.get("tipo", "") == "posto":
		return {"texto": "Abastecer: %s" % Dados.lugar("posto").nome, "pos": Dados.vetor(rumo.pos)}
	if rumo.get("tipo", "") == "livre":
		return {"texto": "Patrulhando: %s" % Mundo.endereco_em(Dados.vetor(rumo.pos)), "pos": Dados.vetor(rumo.pos)}
	var m := meta_atual()
	if m.is_empty():
		return {"texto": "Patrulhe a área: %s" % Quartel.batalhao.nome_bairro(t.area)}
	var alvo := Dados.vetor(m.pontos[m.passo])
	var nomes: Array = m.get("lugares", [])
	var lugar: String = nomes[m.passo] if m.passo < nomes.size() else ""
	if lugar != "":
		return {"texto": ("Ronda: %s" if m.tipo == "ronda" else "Pare %d min em frente: %%s" % MINUTOS_PARADO) % Dados.lugar(lugar).nome, "pos": alvo}
	if m.tipo == "ronda":
		return {"texto": "Ronda: passe por %s" % Mundo.endereco_em(alvo), "pos": alvo}
	return {"texto": "Pare %d min em %s" % [MINUTOS_PARADO, Mundo.endereco_em(alvo)], "pos": alvo}


func _pos_blitz() -> Vector3:
	for b: Dictionary in Dados.mapa().blitz:
		if b.id == Quartel.turno_atual.ponto:
			return Dados.vetor(b.pos)
	return Dados.vetor(Dados.mapa().blitz[0].pos)


# --- Rumo, quando o colega dirige -------------------------------------------

## Manda o colega motorista a um lugar. Sem colega no volante, não faz nada.
func ir(pos: Vector3, tipo: String, urgente: bool = false) -> void:
	if colega_motorista() == "":
		return
	if tipo not in ["rua", "ocorrencia", "posto"]:
		_guardado = {}
	elif rumo.get("tipo", "") in RETOMA and rumo.tipo != tipo:
		_guardado = rumo
	rumo = {"tipo": tipo, "pos": [roundi(pos.x), roundi(pos.y), roundi(pos.z)], "urgente": urgente, "ate": 0}
	_dirigir()


func _dirigir() -> void:
	if rumo.is_empty() or not _embarcado() or not _embarcando.is_empty() or not _ao_volante():
		return
	if rumo.tipo == "rua":
		if rumo.ate == 0:
			_encostar_perto(Dados.vetor(rumo.pos))
	elif rumo.urgente:
		viatura.dirigir_ate(Dados.vetor(rumo.pos), {"urgente": true, "sirene": true})
	else:
		viatura.apagar_emergencia()
		viatura.dirigir_ate(Dados.vetor(rumo.pos))


func _seguir_cartao() -> void:
	if not _embarcado() or not _embarcando.is_empty() or not _ao_volante():
		return
	var m := meta_atual()
	if m.is_empty():
		rumo = {}
		viatura.circular(36.0)
	else:
		ir(Dados.vetor(m.pontos[m.passo]), "cartao")


## Escolhe o que o colega faz agora. Chamado quando todos embarcam e quando a situação muda.
func _decidir() -> void:
	if not Quartel.em_servico or not Quartel.turno_atual.has("metas") or not _embarcado():
		return
	_lembrar_da_sirene()
	if _embarcando.is_empty() and Operacoes.atual == "" and _alguem_fora():
		_chamar_a_bordo(ESPERA_EMBARQUE, true)
	_partir()


## Todos a bordo e colega sentado ao volante: segue. Fora disso a viatura não sai.
func _partir() -> void:
	if not _embarcando.is_empty() or not _embarcado() or not _ao_volante() or _abastecendo or Operacoes.em_perseguicao():
		return
	var t: Dictionary = Quartel.turno_atual
	if rumo.get("tipo", "") == "pedido":
		_dirigir()
	elif not Ocorrencias.ativa.is_empty():
		var pos: Variant = _destino_da_ocorrencia()
		if pos != null and viatura.global_position.distance_to(pos) > 25.0:
			ir(pos, "ocorrencia", int(Ocorrencias.ativa.get("prioridade", 1)) >= 2 and _fase() in ["", "caminho"])
	elif Relogio.minutos >= t.fim or t.pausa_ate > Relogio.minutos:
		ir(Dados.vetor(Dados.lugar("batalhao").patio.saida), "patio")
	elif t.posto == "blitz":
		ir(_pos_blitz(), "blitz")
	elif rumo.get("tipo", "") in ["livre", "rua", "posto"]:
		_dirigir()
	else:
		_seguir_cartao()


func _fase() -> String:
	return Ocorrencias.ativa.get("dados", {}).get("fase", "")


## Aonde a ocorrência pede que a viatura vá agora: o local ou, com detido ou BO no balcão, a delegacia. null = fica onde está.
func _destino_da_ocorrencia() -> Variant:
	var dp := Dados.vetor(Dados.lugar("delegacia").porta)
	match _fase():
		"conducao":
			return dp if Ocorrencias.conducao == null or Ocorrencias.conducao.detidos("comigo").is_empty() else null
		"bo":
			return dp if Ocorrencias.ativa.dados.get("no_balcao", false) else null
	return Ocorrencias.ativa.pos


## Colega parado ao volante com serviço a fazer: perdeu a vez de sair ou parou longe do ponto.
func _retomar_marcha() -> void:
	if not _embarcado() or not _embarcando.is_empty() or Operacoes.atual != "" or Operacoes.em_perseguicao() or Abordagem.em_andamento:
		return
	if _alguem_fora():
		_decidir()
		return
	if not _ao_volante() or viatura.ia == null or not viatura.parado():
		return
	# Alguma coisa na frente segura a viatura a poucos metros de quem chamou: atende dali mesmo.
	if rumo.get("tipo", "") == "rua" and rumo.ate == 0 and not _perguntando and viatura.ia.modo != "" and viatura.ia.parado_ha > TRAVADO_PERTO \
			and viatura.global_position.distance_to(Dados.vetor(rumo.pos)) < 30.0:
		viatura.ia.encostar()
		return
	if viatura.ia.modo != "":
		return
	if not Ocorrencias.ativa.is_empty():
		var pos: Variant = _destino_da_ocorrencia()
		if pos != null and (rumo.get("tipo", "") != "ocorrencia" or Dados.vetor(rumo.pos).distance_to(pos) > 3.0):
			_partir()
	elif rumo.get("tipo", "") == "posto":
		# Parou fora da bomba (vaga tomada, entrada fechada): tenta de novo, mas não roda o turno inteiro atrás dela.
		if not na_bomba():
			rumo["tentativas"] = int(rumo.get("tentativas", 0)) + 1
			_partir()
	elif rumo.get("tipo", "") == "livre" or (rumo.get("tipo", "") == "rua" and rumo.ate == 0):
		_partir()
	elif rumo.get("tipo", "") == "cartao" and viatura.global_position.distance_to(Dados.vetor(rumo.pos)) > RAIO_META:
		_partir()


## Sirene é decisão do jogador, em qualquer banco. Uma lembrança por ocorrência.
func _lembrar_da_sirene() -> void:
	var oc: Dictionary = Ocorrencias.ativa
	if oc.is_empty() or int(oc.get("prioridade", 1)) < 2 or _fase() not in ["", "caminho"] or int(oc.get("id", 0)) == _avisou_sirene or viatura.sirene \
			or _veio_da_rua(oc):
		return
	_avisou_sirene = int(oc.get("id", 0))
	Interface.notificar("Chamado urgente. Sirene: tecla G.")


func replanejar() -> void:
	rumo = {}
	_guardado = {}
	_decidir()


func _ao_chegar() -> void:
	if _vindo_buscar:
		_vindo_buscar = false
		_fala(colega_motorista(), "Cheguei. Embarca.")
		return
	if not _embarcado() or _perguntando:
		return
	match rumo.get("tipo", ""):
		"ocorrencia":
			viatura.ligar_sirene(false)
			_fala(colega_motorista(), "Chegamos. É aqui.")
		"rua":
			rumo.ate = Relogio.minutos + ESPERA_NA_RUA
			if not rumo.has("flagrante"):
				_comentar("rua_parou", colega_motorista())
		"posto":
			_abastecer()
		"livre":
			rumo.ate = Relogio.minutos + 25
			viatura.circular(34.0)
		"patio":
			_fala(colega_motorista(), "Pronto. Batalhão.")
		"pedido":
			viatura.apagar_emergencia()
			rumo = {}


# --- Embarque e desembarque -------------------------------------------------

func _ao_embarcar(v: Node3D) -> void:
	if v != viatura or not is_instance_valid(viatura) or not Quartel.em_servico:
		return
	_vindo_buscar = false
	_embarcando = {}
	_garantir_motorista()
	_largar_rua()
	_chamar_a_bordo(ESPERA_EMBARQUE, true)
	_decidir()
	Quartel.atualizar_objetivo()


## Manda quem está a pé voltar para o próprio lugar na viatura.
func _chamar_a_bordo(espera: float, correndo: bool) -> void:
	for m: Dictionary in Quartel.equipe:
		var n := _corpo(m.id)
		if n == null or n.veiculo == viatura or _embarcando.has(m.id):
			continue
		if n.estado == "agredindo":
			# Colega em luta não fica para trás: a viatura espera por ele, mas não para sempre.
			if _embarcado():
				_embarcando[m.id] = ESPERA_BRIGA
			continue
		n.ir_para(viatura.ponto_porta(ASSENTO[m.funcao]), correndo)
		_embarcando[m.id] = espera


## Põe o colega no banco dele; se estiver ocupado, em outro. O do jogador só com ele já sentado em algum.
func _sentar(id: String) -> void:
	var n := _corpo(id)
	if n == null or n.veiculo == viatura:
		return
	if n.estado == "agredindo":
		n.soltar()
	n.parar()
	for a: String in [ASSENTO[_funcao(id)], "passageiro", "tras_esq", "tras_dir"]:
		if viatura.quem_esta(a) == null and (_embarcado() or not viatura.assentos_permitidos.has(a)):
			viatura.entrar(n, a)
			return


## O jogador desceu: quem estava em banco trocado volta ao seu, para o do jogador ficar livre.
func _arrumar_bancos() -> void:
	for vez in 2:
		for m: Dictionary in Quartel.equipe:
			var n := _corpo(m.id)
			if n != null and n.veiculo == viatura and n.assento != ASSENTO[m.funcao] and viatura.quem_esta(ASSENTO[m.funcao]) == null:
				viatura.entrar(n, ASSENTO[m.funcao])


## O motorista caiu: outro colega assume. Sem nenhum em condição, o volante é do jogador; a viatura nunca fica sem quem dirija.
func _garantir_motorista() -> void:
	if not is_instance_valid(viatura) or Quartel.turno_atual.get("posto", "") == "rocam":
		return
	var caido := {}
	for m: Dictionary in Quartel.equipe:
		if m.funcao == "motorista":
			caido = m
	if caido.is_empty() or _corpo(caido.id) != null or viatura.motorista == Jogo.jogador:
		return
	var antigo: Variant = corpos.get(caido.id)
	if is_instance_valid(antigo) and antigo.veiculo == viatura:
		viatura.sair(antigo)
	for m: Dictionary in Quartel.equipe:
		var n := _corpo(m.id)
		if n == null:
			continue
		caido.funcao = m.funcao
		m.funcao = "motorista"
		_embarcando.erase(m.id)
		if n.veiculo == viatura:
			viatura.entrar(n, "motorista")
		_fala(m.id, "Eu assumo o volante.")
		return
	if not viatura.assentos_permitidos.has("motorista"):
		viatura.assentos_permitidos.append("motorista")
		Interface.notificar("Sem motorista. Assuma o volante da viatura.", "ruim")


## Sem o jogador a bordo a viatura do turno não anda nem toca sirene, venha a ordem de onde vier.
## Única exceção: ele chamou a viatura (tecla C) e ela ainda está longe.
func _segurar_viatura() -> void:
	if not Quartel.em_servico or not is_instance_valid(viatura) or Jogo.jogador == null or _embarcado():
		return
	if viatura.sirene:
		viatura.ligar_sirene(false)
	var andando: bool = viatura.ia != null and viatura.ia.modo != ""
	_vindo_buscar = _vindo_buscar and andando
	if _vindo_buscar:
		if viatura.global_position.distance_to(Jogo.jogador.global_position) > BUSCA_PERTO:
			return
		_vindo_buscar = false
		_fala(colega_motorista(), "Cheguei. Embarca.")
	if andando:
		viatura.parar_ia()
		viatura.freio_mao = true
	# O boneco da IA no volante tiraria o lugar de quem dirige de verdade.
	if viatura.tem_condutor:
		viatura.tem_condutor = false


## Colega que ficou para trás a pé reaparece na calçada, atrás do jogador.
func _trazer_perdidos() -> void:
	var j := Jogo.jogador
	for n: Node3D in corpos_validos():
		if n.veiculo == null and n.estado == "seguindo" and n.global_position.distance_to(j.global_position) > COLEGA_PERDIDO:
			n.global_position = Mundo.calcada_perto(j.global_position + j.global_basis.z * 14.0) + Vector3.UP * 0.05
			n.reset_physics_interpolation()


## Sem nada acontecendo, colega espera dentro da viatura, não no pé do jogador.
func _recolher_equipe() -> void:
	if is_instance_valid(viatura) and Quartel.em_servico and Ocorrencias.ativa.is_empty() and Operacoes.atual == "" \
			and not Abordagem.em_andamento and not _embarcado():
		_chamar_a_bordo(ESPERA_RECOLHER, false)


func _physics_process(_delta: float) -> void:
	_segurar_viatura()


func _process(delta: float) -> void:
	if _embarcando.is_empty() or not Quartel.em_servico:
		return
	if not is_instance_valid(viatura):
		_embarcando = {}
		return
	for id: String in _embarcando.keys():
		_embarcando[id] -= delta
		var n := _corpo(id)
		var assento: String = ASSENTO[_funcao(id)]
		if n != null and _embarcando[id] > 0.0 and (n.estado == "agredindo" \
				or n.global_position.distance_to(viatura.ponto_porta(assento)) > 1.4):
			if n.estado == "parado": # acabou a luta ou o caminho dele falhou
				n.ir_para(viatura.ponto_porta(assento), true)
			continue
		_sentar(id)
		_embarcando.erase(id)
	if _embarcando.is_empty():
		_partir()


func _funcao(id: String) -> String:
	for m: Dictionary in Quartel.equipe:
		if m.id == id:
			return m.funcao
	return "P2"


func _ao_desembarcar(v: Node3D) -> void:
	if v != viatura or not is_instance_valid(viatura) or not Quartel.em_servico:
		return
	parar_de_acelerar()
	# Quem dirige espera: a viatura não sai do lugar sem o jogador dentro, e a sirene não fica tocando sozinha.
	if colega_motorista() != "":
		viatura.parar_ia()
		viatura.freio_mao = true
	viatura.ligar_sirene(false)
	_vindo_buscar = false
	_embarcando = {}
	_arrumar_bancos()
	var atendendo := not Ocorrencias.ativa.is_empty()
	if not atendendo:
		_recolher_equipe()
		Quartel.atualizar_objetivo()
		return
	_descer_equipe()
	Quartel.atualizar_objetivo()


## Ocorrência no local: um colega guarda a viatura e os outros dão cobertura. Quem está de mal fica sentado.
func _descer_equipe() -> void:
	var omisso := ""
	var parceiro := ""
	for m: Dictionary in Quartel.equipe:
		var n := _corpo(m.id)
		if n == null or n.veiculo != viatura:
			continue
		if Convivio.relacao(m.id) <= Convivio.RELACAO_RUIM:
			omisso = m.id
			continue
		viatura.sair(n)
		if m.funcao == "motorista":
			n.ir_para(Mundo.calcada_perto(viatura.global_position)) # guarda a viatura
		else:
			_dar_cobertura(n)
			parceiro = m.id
	if omisso != "":
		_fala(omisso, Quartel.convivio.fala("omissao", omisso))
	elif parceiro != "" and randf() < 0.7:
		_fala(parceiro, Quartel.convivio.fala("apoio", parceiro))


## Acompanha o jogador de lado e com distância, um de cada lado.
func _dar_cobertura(n: Node3D) -> void:
	var lado := 1.0
	for outro: Node3D in corpos_validos():
		if outro != n and outro.estado == "seguindo" and outro.lado_seguir > 0.0:
			lado = -1.0
	n.lado_seguir = lado
	n.distancia_seguir = 3.6
	n.seguir(Jogo.jogador)


func _ao_encerrar_abordagem() -> void:
	if is_instance_valid(viatura):
		_recolher_equipe()


func _ao_iniciar_operacao(tipo: String) -> void:
	parar_de_acelerar()
	if tipo != "blitz" or not is_instance_valid(viatura):
		return
	for id: String in corpos:
		var n := _corpo(id)
		if n != null:
			if n.veiculo == viatura:
				viatura.sair(n)
			n.parar()


# --- Rua viva ---------------------------------------------------------------

func _ouvir_rua() -> void:
	Ocorrencias.rua.comecou.connect(_ao_comecar_rua)
	Ocorrencias.rua.terminou.connect(_ao_terminar_rua)


## Quem está acenando já tem fala em encostar_para. Do roubado parado ninguém avisa: só se fala depois da placa confirmada.
func _ao_comecar_rua(evento: Dictionary) -> void:
	parar_de_acelerar()
	match evento.get("tipo", ""):
		"flagrante":
			_comentar("rua_flagrante")
			# Ninguém pula de carro andando: o colega encosta perto e o jogador decide se desce.
			if _calmo() and _embarcado() and _ao_volante() and _embarcando.is_empty():
				ir(evento.pos, "rua")
				rumo.flagrante = true
				Quartel.atualizar_objetivo()
		"roubado_parado":
			_comentar("rua_achou")
		"camera":
			# Deixa o aviso do COPOM terminar.
			await get_tree().create_timer(4.0, false).timeout
			if _segue() and Ocorrencias.ativa.is_empty():
				_comentar("rua_camera")


## Virou ocorrência: daí em diante vale o fluxo dela. Senão, a viatura larga a parada e volta ao que fazia.
func _ao_terminar_rua(evento: Dictionary, como: String) -> void:
	if _perguntando:
		Interface.cancelar_escolha() # quem chamava desistiu: não há mais por que encostar
	if como == "ocorrencia" or not _segue():
		return
	match como:
		"resolvido", "copom", "perdido":
			_comentar("rua_" + como)
		"achado":
			if evento.get("tipo", "") != "roubado_parado":
				_comentar("rua_achou")
		"abandonado":
			if evento.get("tipo", "") == "flagrante":
				_comentar("rua_abandonado")
	if rumo.get("tipo", "") == "rua":
		_seguir_depois_da_rua()


## Aceita pelo rádio, a ocorrência é longe e só interessa a quem dirige. Nascida na rua com o jogador a pé, a equipe desce para ajudar.
func _ao_aceitar(oc: Dictionary) -> void:
	if _veio_da_rua(oc) and Quartel.em_servico and is_instance_valid(viatura) and not _embarcado() and viatura.parado() \
			and viatura.global_position.distance_to(oc.pos) < COLEGA_PERDIDO \
			and viatura.global_position.distance_to(Jogo.jogador.global_position) < COLEGA_PERDIDO:
		for id: String in _embarcando:
			var n := _corpo(id)
			if n != null and _funcao(id) != "motorista":
				_dar_cobertura(n) # ainda voltava a pé para a viatura
		_embarcando = {}
		_descer_equipe()
	_decidir()


func _veio_da_rua(oc: Dictionary) -> bool:
	return oc.get("dados", {}).get("origem", "radio") != "radio"


## Alguém na rua quer atenção. Com colega ao volante, pergunta ao jogador e encosta perto; true = vai parar.
## false não quer dizer recusa: dirigindo o jogador, ou com ele a pé, o colega só comenta. Use com await.
func encostar_para(alvo: Node3D) -> bool:
	if not is_instance_valid(alvo) or not is_instance_valid(viatura) or Jogo.jogador == null or not _calmo() \
			or _perguntando or not Jogo.controle_livre() or Mundo.em_interior():
		return false
	parar_de_acelerar()
	var id := colega_motorista()
	if not _embarcado() or id == "":
		_comentar("rua_aviso")
		return false
	if not _ao_volante() or not _embarcando.is_empty():
		return false
	_comentar("rua_denuncia", id)
	# Já vai devagar enquanto espera a resposta, senão a pessoa ficaria para trás.
	_encostar_perto(alvo.global_position)
	_perguntando = true
	var i: int = await Interface.escolher("Tem gente chamando a viatura", "Encostar para ver o que é?",
		[{"texto": "Encostar"}, {"texto": "Seguir a patrulha"}], 8.0, true)
	_perguntando = false
	if not _segue() or not _embarcado():
		return false
	if i != 0 or not is_instance_valid(alvo) or not _calmo() or not _ao_volante():
		_decidir()
		return false
	ir(alvo.global_position, "rua")
	Quartel.atualizar_objetivo()
	return true


## Para junto à guia perto de `pos`. Se já está em cima ou passou, encosta ali mesmo em vez de dar a volta na quadra.
func _encostar_perto(pos: Vector3) -> void:
	var adiante := -viatura.to_local(pos).z
	if adiante > 14.0:
		viatura.dirigir_ate(pos, {"vel": 24.0})
	elif viatura.global_position.distance_to(pos) < 30.0:
		if viatura.ia != null and viatura.ia.modo != "":
			viatura.ia.encostar()
		else:
			_ao_chegar.call_deferred()
	else:
		viatura.dirigir_ate(pos, {"vel": 30.0})


## O atendimento na calçada acabou ou foi deixado: volta o rumo que havia.
func _largar_rua() -> void:
	if rumo.get("tipo", "") == "rua":
		rumo = _guardado
		_guardado = {}
		if not rumo.is_empty():
			rumo.ate = 0


func _seguir_depois_da_rua() -> void:
	_largar_rua()
	_decidir()
	Quartel.atualizar_objetivo()


# --- Combustível ------------------------------------------------------------

## Viatura dentro de uma das vagas das bombas, virada para qualquer lado.
func na_bomba() -> bool:
	if not is_instance_valid(viatura):
		return false
	return Mundo.vagas_do_lugar("posto").any(func(vaga: Transform3D) -> bool:
		var p := vaga.affine_inverse() * viatura.global_position
		return absf(p.x) < 1.8 and absf(p.z) < 3.5)


func _ir_ao_posto() -> void:
	ir(Mundo.pontos_do_lugar("posto").bomba_1, "posto")
	Quartel.atualizar_objetivo()


## Cinco minutos parado e tanque cheio. Depois a patrulha volta ao que fazia.
func _abastecer() -> void:
	if _abastecendo or not na_bomba() or not viatura.parado():
		return
	_abastecendo = true
	parar_de_acelerar()
	if _ao_volante():
		viatura.parar_ia()
		viatura.freio_mao = true
	await get_tree().process_frame # pode ter vindo do próprio minuto do relógio
	if _segue():
		var v := viatura
		await Interface.transicao(func() -> void:
			Relogio.avancar(MINUTOS_ABASTECER)
			Veiculos.abastecer(v), "Abastecendo")
	_abastecendo = false
	_ofereceu_bomba = true
	if not _segue():
		return
	Interface.notificar("Tanque cheio.", "bom")
	var frentistas := Populacao.no_lugar("posto").filter(func(n: Node3D) -> bool:
		return n.ficha.get("funcao", "") == "frentista" and n.global_position.distance_to(viatura.global_position) < 9.0)
	if not frentistas.is_empty() and randf() < 0.5:
		frentistas[0].falar(["Completei. Bom serviço.", "Está cheio, pode ir.", "Cheio até o automático. Vão com Deus."].pick_random())
	else:
		_falar_do_posto("abasteceu")
	_largar_posto()


func _largar_posto() -> void:
	if rumo.get("tipo", "") == "posto":
		rumo = _guardado
		_guardado = {}
		if not rumo.is_empty():
			rumo.ate = 0
	_decidir()
	Quartel.atualizar_objetivo()


## Chamado a cada minuto calmo. true = a viatura está ocupada com o posto e o resto da patrulha espera.
func _cuidar_do_tanque() -> bool:
	if rumo.get("tipo", "") == "posto":
		if na_bomba():
			_abastecer()
		elif _embarcado():
			rumo["parado"] = int(rumo.get("parado", 0)) + 1 if viatura.parado() else 0
			if rumo.parado > ESPERA_NO_POSTO or rumo.get("tentativas", 0) > TENTATIVAS_NO_POSTO:
				_falar_do_posto("posto_cheio")
				_largar_posto()
		return true
	if not na_bomba():
		_ofereceu_bomba = false
		if _embarcado():
			_sugerir_posto()
	elif not _ofereceu_bomba and viatura.parado() and viatura.combustivel < 0.95 and Jogo.controle_livre() \
			and viatura.global_position.distance_to(Jogo.jogador.global_position) < 8.0:
		_oferecer_bomba()
	return false


## Na ROCAM o parceiro anda na moto dele, fora de `corpos`.
func _falar_do_posto(situacao: String) -> void:
	if corpos.is_empty() and not Quartel.equipe.is_empty():
		var id: String = Quartel.equipe[0].id
		_fala(id, Quartel.convivio.fala(situacao, id))
	else:
		_alguem_fala(situacao)


func _oferecer_bomba() -> void:
	_ofereceu_bomba = true
	parar_de_acelerar()
	var i: int = await Interface.escolher(Dados.lugar("posto").nome, "Tanque em %d%%. Abastecer a viatura?" % roundi(viatura.combustivel * 100.0),
		[{"texto": "Abastecer", "dica": "%d minutos" % MINUTOS_ABASTECER}, {"texto": "Agora não"}], 0.0, true)
	if i == 0 and _segue():
		_pedir_para_abastecer()


## O colega pode ter saído da vaga enquanto a pergunta estava na tela: aí ele volta a ela.
func _pedir_para_abastecer() -> void:
	if na_bomba() and viatura.parado():
		_abastecer()
	elif _ao_volante() and _embarcado() and _calmo():
		_ir_ao_posto()


## Uma vez por turno, abaixo de um quarto. Dirigindo o jogador, o colega só comenta.
func _sugerir_posto() -> void:
	var t: Dictionary = Quartel.turno_atual
	if t.get("sugeriu_posto", false) or viatura.combustivel >= QUARTO or Quartel.equipe.is_empty() or not Jogo.controle_livre() \
			or rumo.get("tipo", "") not in ["", "cartao", "livre"] or Relogio.minutos >= t.fim:
		return
	t.sugeriu_posto = true
	_falar_do_posto("sugere_posto")
	if not _ao_volante():
		return
	parar_de_acelerar()
	var i: int = await Interface.escolher("Menos de um quarto de tanque", "Passar no %s?" % Dados.lugar("posto").nome,
		[{"texto": "Passar no posto"}, {"texto": "Depois"}], 10.0, true)
	if i == 0 and _segue() and _embarcado() and _calmo() and _ao_volante():
		_ir_ao_posto()


# --- Falas espontâneas ------------------------------------------------------

func _fala(id: String, texto: String) -> void:
	if id == "" or texto == "":
		return
	Interface.legenda(Convivio.chamado(id), texto)


func _alguem_fala(situacao: String) -> void:
	var ids := corpos.keys().filter(func(id: String) -> bool: return _corpo(id) != null)
	if not ids.is_empty():
		var id: String = ids.pick_random()
		_fala(id, Quartel.convivio.fala(situacao, id))


## Fala de uma situação da rua. Sem `id`, comenta quem estiver perto do jogador e em bons termos com ele.
func _comentar(situacao: String, id: String = "") -> void:
	if id == "":
		var perto := Quartel.colegas_perto(15.0).map(func(n: Node3D) -> String: return n.ficha.colega).filter(
			func(c: String) -> bool: return Convivio.relacao(c) > Convivio.RELACAO_RUIM)
		if perto.is_empty():
			return
		id = perto.pick_random()
	_fala(id, Quartel.convivio.fala(situacao, id))


func _papear() -> void:
	_proximo_papo = Relogio.minutos + randi_range(14, 26)
	var ids := corpos.keys().filter(func(id: String) -> bool:
		var n := _corpo(id)
		return n != null and n.veiculo == viatura)
	if ids.is_empty() or not Jogo.controle_livre():
		return
	var id: String = ids.pick_random()
	if Convivio.relacao(id) <= Convivio.RELACAO_RUIM:
		if randf() < 0.4:
			_fala(id, Quartel.convivio.fala("atrito", id))
		return
	_fala(id, Quartel.convivio.fala("noite" if Relogio.entre(22.0, 5.0) and randf() < 0.5 else "viatura", id))


## Colega que se dá bem com o jogador repara nos carros da lista da preleção.
func _reparar_placas() -> void:
	var id := Convivio.mais_proximo(Quartel.equipe.filter(func(m: Dictionary) -> bool: return _corpo(m.id) != null))
	if id == "" or Convivio.relacao(id) < 10.0:
		return
	var parados: Array = Veiculos.roubado_parado_do_dia().map(func(r: Dictionary) -> String: return r.placa)
	for v: Node3D in Veiculos.perto(viatura.global_position, 32.0):
		if parados.has(v.ficha.placa): # esse é para o jogador descobrir
			continue
		if v == viatura or not v.roubado() or Quartel.turno_atual.avisadas.has(v.ficha.placa) or randf() > 0.6:
			continue
		Quartel.turno_atual.avisadas.append(v.ficha.placa)
		_fala(id, Quartel.convivio.fala("aviso_placa", id, {"placa": v.ficha.placa,
			"cor": Quartel.batalhao.nome_cor(v.ficha), "modelo": Quartel.batalhao.nome_modelo(v.ficha)}))
		return


## Numa abordagem a pé, um colega desce para dar segurança; os outros ficam na viatura.
func _ao_abordar(_alvo: Node3D) -> void:
	parar_de_acelerar()
	if not is_instance_valid(viatura) or not Quartel.em_servico or _embarcado() or Operacoes.atual != "" or not Ocorrencias.ativa.is_empty() \
			or viatura.global_position.distance_to(Jogo.jogador.global_position) > LONGE_DA_VIATURA:
		return
	for m: Dictionary in Quartel.equipe:
		var n := _corpo(m.id)
		if n == null or m.funcao == "motorista" or n.estado == "agredindo" or Convivio.relacao(m.id) <= Convivio.RELACAO_RUIM:
			continue
		_embarcando.erase(m.id)
		if n.veiculo == viatura:
			viatura.sair(n)
		_dar_cobertura(n)
		return


func reagir_a_excesso() -> void:
	var falou := false
	for n: Node3D in Quartel.colegas_perto(25.0):
		var id: String = n.ficha.colega
		var rigoroso: bool = Convivio.colega(id).temperamento in ["calmo", "certinho"]
		Convivio.mudar(id, -5.0 if rigoroso else -2.0)
		if not falou:
			falou = true
			_fala(id, Quartel.convivio.fala("excesso", id))


func depois_da_ocorrencia(r: Dictionary) -> void:
	if not is_instance_valid(viatura):
		return
	viatura.apagar_emergencia()
	# O passeio que o jogador tinha pedido continua de onde parou; sem ele, vale o cartão.
	rumo = rumo if rumo.get("tipo", "") in RETOMA else _guardado
	_guardado = {}
	if not rumo.is_empty():
		rumo.ate = 0
	for m: Dictionary in Quartel.equipe:
		Convivio.mudar(m.id, 1.0 if r.get("exito", false) else -0.5)
	_alguem_fala.call_deferred("pos_ocorrencia")
	_recolher_equipe.call_deferred()
	_decidir.call_deferred()


func depois_da_operacao() -> void:
	if not is_instance_valid(viatura):
		return
	replanejar()
	_recolher_equipe()


func avisar_fim() -> void:
	if not Ocorrencias.ativa.is_empty():
		Interface.notificar("Seu turno acabou, mas a ocorrência continua. Conta como hora extra.")
		return
	_alguem_fala("fim")
	Interface.notificar("Fim do turno. Recolha ao batalhão.", "radio")
	replanejar()
	Quartel.atualizar_objetivo()


# --- Minuto a minuto --------------------------------------------------------

func minuto(m: int) -> void:
	if _acelera_ate >= 0 and (m >= _acelera_ate or not _calmo() or not _embarcado()):
		parar_de_acelerar()
	if _abastecendo or not is_instance_valid(viatura) or Jogo.jogador == null or Mundo.em_interior():
		return
	_garantir_motorista()
	_retomar_marcha()
	if not _embarcado():
		_trazer_perdidos()
		_recolher_equipe()
	if m == Quartel.turno_atual.pausa_ate and Quartel.turno_atual.refeicoes < Quartel.batalhao.refeicoes_do_turno():
		Interface.notificar("Passou a hora da refeição. De volta à patrulha.")
		replanejar()
		Quartel.atualizar_objetivo()
	# Na ROCAM o turno inteiro é operação: lá "calmo" é não ter ocorrência, abordagem nem perseguição.
	if Operacoes.atual == "rocam" and Ocorrencias.ativa.is_empty() and not Abordagem.em_andamento and not Operacoes.em_perseguicao():
		_cuidar_do_tanque()
	if not _calmo():
		return
	if rumo.get("tipo", "") == "rua":
		# Com o controle preso, o jogador ainda está conversando pela janela.
		if _embarcado() and rumo.ate > 0 and m >= rumo.ate and Jogo.controle_livre():
			_seguir_depois_da_rua()
		return
	if _cuidar_do_tanque():
		return
	_andar_metas()
	if not _embarcado():
		return
	if rumo.get("tipo", "") == "livre" and rumo.ate > 0 and m >= rumo.ate:
		replanejar()
		Quartel.atualizar_objetivo()
	if m >= _proximo_papo:
		_papear()
	elif m % 2 == 0:
		_reparar_placas()


# --- Tecla C ----------------------------------------------------------------

func _unhandled_input(ev: InputEvent) -> void:
	if ev.is_action_pressed("equipe") and Jogo.controle_livre() and not Mundo.em_interior() \
			and Quartel.em_servico and is_instance_valid(viatura) and Quartel.turno_atual.posto != "rocam":
		get_viewport().set_input_as_handled()
		Quartel.fazer(menu)


func menu() -> void:
	var t: Dictionary = Quartel.turno_atual
	var acoes := []
	var opcoes := []
	var por := func(acao: String, texto: String, dica := "") -> void:
		acoes.append(acao)
		opcoes.append({"texto": texto, "dica": dica})
	var calmo := _calmo()
	var dentro := _embarcado()
	var dirige := dentro and colega_motorista() != ""
	if dirige and calmo:
		por.call("rumo", "Sugerir outro rumo")
	if calmo and na_bomba() and viatura.parado() and viatura.combustivel < 0.95:
		por.call("abastecer", "Abastecer a viatura", "%d minutos" % MINUTOS_ABASTECER)
	elif calmo and dirige and rumo.get("tipo", "") != "posto" and viatura.combustivel < 0.95:
		por.call("posto", "Passar no " + Dados.lugar("posto").nome, "Tanque em %d%%" % roundi(viatura.combustivel * 100.0))
	if dirige and Ocorrencias.ativa.is_empty() and viatura.velocidade_kmh() > 3.0:
		por.call("parar", "Pedir para parar aqui")
	elif dirige and Ocorrencias.ativa.is_empty() and (rumo.is_empty() or rumo.tipo == "rua"):
		por.call("seguir", "Seguir viagem")
	if not dentro and colega_motorista() != "" and Ocorrencias.ativa.is_empty() \
			and viatura.global_position.distance_to(Jogo.jogador.global_position) > LONGE_DA_VIATURA:
		por.call("buscar", "Chamar a viatura até aqui")
	for m: Dictionary in Quartel.equipe:
		var n := _corpo(m.id)
		if n != null and Ocorrencias.ativa.is_empty() and n.global_position.distance_to(Jogo.jogador.global_position) < 7.0:
			por.call("conversa:" + m.id, "Conversar com " + m.nome)
	if calmo and t.refeicoes < Quartel.batalhao.refeicoes_do_turno() and t.pausa_ate <= Relogio.minutos \
			and Relogio.minutos > t.inicio + 120:
		por.call("refeicao", "Parar para a refeição", "No rancho do batalhão. Uma hora sem chamado.")
	if calmo and dentro:
		por.call("adiantar", "Adiantar o tempo", "Até tocar o rádio")
	por.call("", "Voltar")
	var i: int = await Interface.escolher("Equipe da " + t.viatura, "", opcoes, 0.0, true)
	if i < 0 or not _segue():
		return
	match acoes[i]:
		"rumo":
			await _sugerir_rumo()
		"abastecer":
			_pedir_para_abastecer()
		"posto":
			_ir_ao_posto()
		"parar":
			rumo = {}
			viatura.parar_ia()
		"seguir":
			_seguir_depois_da_rua()
		"buscar":
			_buscar_jogador()
		"refeicao":
			t.pausa_ate = Relogio.minutos + 60
			Copom.transmitir(t.viatura, "COPOM, %s em pausa para refeição." % t.viatura)
			replanejar()
		"adiantar":
			await _adiantar()
		_:
			if acoes[i].begins_with("conversa:"):
				await Quartel.convivio.conversar(acoes[i].get_slice(":", 1), "viatura")


func _buscar_jogador() -> void:
	var id := colega_motorista()
	if id == "":
		return
	# Quem ainda voltava a pé embarca já: a viatura não sai deixando gente na rua.
	_embarcando = {}
	for m: Dictionary in Quartel.equipe:
		_sentar(m.id)
	if not _ao_volante():
		return
	_vindo_buscar = true
	viatura.dirigir_ate(Jogo.jogador.global_position)
	_fala(id, "Estou indo te buscar.")


func _segue() -> bool:
	return Jogo.estado == Jogo.Estado.JOGANDO and Quartel.em_servico and is_instance_valid(viatura) and Jogo.jogador != null


func _sugerir_rumo() -> void:
	var bairros: Array = Dados.mapa().bairros.keys()
	var opcoes := [{"texto": "Seguir o cartão de patrulha"}]
	for b: String in bairros:
		opcoes.append({"texto": "Rodar por " + Quartel.batalhao.nome_bairro(b)})
	opcoes.append({"texto": "Passar na padaria"})
	opcoes.append({"texto": "Voltar"})
	var i: int = await Interface.escolher("Para onde?", "", opcoes, 0.0, true)
	if i < 0 or i > bairros.size() + 1 or not _segue():
		return
	var id := colega_motorista()
	if i == 0:
		replanejar()
	elif i <= bairros.size():
		ir(Dados.vetor(pontos_do_bairro(bairros[i - 1], str(Relogio.minutos))[0]), "livre")
	else:
		ir(Dados.vetor(Dados.lugar("padaria").porta), "livre")
	_fala(id, Quartel.convivio.fala("rumo_ruim" if Convivio.relacao(id) < -5.0 else "rumo_ok", id))
	Quartel.atualizar_objetivo()


# --- Adiantar trecho calmo --------------------------------------------------

func _adiantar() -> void:
	var tempos := [30, 60, 120]
	var i: int = await Interface.escolher("Adiantar o tempo", "Para sozinho se tocar ocorrência.",
		[{"texto": "Meia hora"}, {"texto": "Uma hora"}, {"texto": "Duas horas"}, {"texto": "Voltar"}], 0.0, true)
	if i >= 0 and i < tempos.size() and _segue():
		adiantar(tempos[i])


func adiantar(minutos: int) -> void:
	if not _calmo() or not _embarcado():
		return
	_acelera_ate = mini(Relogio.minutos + minutos, Quartel.turno_atual.fim)
	Relogio.acelerador = ACELERADO


func parar_de_acelerar() -> void:
	if _acelera_ate < 0:
		return
	_acelera_ate = -1
	Relogio.acelerador = 1.0


func _calma_acabou() -> void:
	parar_de_acelerar()


# --- Salvar -----------------------------------------------------------------

func exportar() -> Dictionary:
	if not _salvo.is_empty():
		return _salvo
	var dentro := []
	for id: String in corpos:
		var n := _corpo(id)
		if n != null and n.veiculo != null:
			dentro.append(id)
	# Acontecimento de rua não vai para o save: fica o rumo que havia antes dele.
	return {"rumo": _guardado if rumo.get("tipo", "") == "rua" else rumo, "guardado": _guardado, "dentro": dentro, "proximo_papo": _proximo_papo}


func importar(d: Dictionary) -> void:
	zerar()
	_salvo = d


## Depois de carregar: acha a viatura que o `veiculos` recriou e põe os colegas de volta.
func recriar() -> void:
	var d := _salvo
	_salvo = {}
	rumo = d.get("rumo", {})
	_guardado = d.get("guardado", {})
	_proximo_papo = d.get("proximo_papo", 0)
	var t: Dictionary = Quartel.turno_atual
	if not Quartel.em_servico or not t.get("saiu", false) or t.get("devolvida", true) or Jogo.jogador == null:
		return
	viatura = Veiculos.por_prefixo(t.viatura)
	if viatura == null:
		viatura = Veiculos.viatura_para_servico("moto_rocam" if t.posto == "rocam" else "viatura_duster",
			{"dona": "quartel", "prefixo": t.viatura})
		viatura.assentos_permitidos = [Quartel.assento_do_jogador()]
	_ouvir_viatura()
	if t.posto == "rocam":
		return
	for m: Dictionary in Quartel.equipe:
		var sentado: bool = d.dentro.has(m.id) or Mundo.em_interior()
		_criar_corpo(m, sentado)
		if not sentado and corpos.has(m.id):
			_dar_cobertura(corpos[m.id])
	_decidir()
	if Ocorrencias.ativa.is_empty():
		_recolher_equipe()
	Quartel.atualizar_objetivo()
