extends Node
## CONTRATO do agente `veiculos`: carros, motos, viaturas, trânsito, placas, roubados do dia.
##
## Nó de veículo (veiculo.gd): RigidBody3D no grupo "veiculo", camada 4, frente = -Z, origem no chão. Público:
##   ficha: Dictionary (ver nova_ficha); motorista: Node3D|null; ocupantes: Array; tipo; dano 0–100; sirene; farol
##   entrar(quem, assento := "") -> bool ; sair(quem) ; assento_de(quem) ; quem_esta(assento) ; ponto_porta(assento)
##     assentos: "motorista", "passageiro" (= "encarregado"), "tras_esq" (= "P2"), "tras_dir" (= "P3"), "preso" (viatura)
##   trancado: bool ; assentos_permitidos: Array  -> regem as portas (tecla E); entrar() por código ignora os dois
##   mandar_encostar() -> "obedeceu" | "fugiu" | "ignorou"   ; sinais encostou(), fugindo(), fuga_encerrada(como)
##     ficha.resposta fixa a decisão; em_fuga: bool; liberar_abordagem() devolve ao trânsito
##   fazer_descer() -> NPC do condutor em pé na porta ; ficha_condutor() -> ficha de Populacao (fica em ficha.condutor)
##   parado() ; velocidade_kmh() ; frente() ; eh_viatura() ; eh_moto() ; roubado()
##   ligar_sirene(sim) (som e luz; só o jogador liga) ; ligar_giroflex(sim) (só luz) ; apagar_emergencia() ; ligar_farol(sim) ; buzinar() ; tombar() (moto no chão)
##   definir_dano(v) ; consertar() ; teleportar(t) ; pegas() / pedais() -> [esquerda, direita] de quem dirige
## Condução por IA (com NPC no volante ou com o boneco simples):
##   dirigir_ate(destino, {"urgente", "sirene", "vel", "encostar"})  segue as ruas e encosta; sinal chegou()
##   seguir_rota(pontos, vel_kmh, {"desviar", "ignorar_semaforo", "urgente"}) ; sinal chegou(). Reduz sozinho nas curvas.
##   seguir_veiculo(alvo, distancia) ; circular(vel_kmh) ; fugir_de(alvo) ; encostar_em(pos) ; parar_ia()
## Tanque: v.combustivel (0 a 1) ; v.na_reserva() ; abastecer(v). Só viaturas e moto ROCAM gastam; vazio não para o veículo.
## Rua viva: estacionar_perto(ficha, pos) ; roubado_parado_do_dia() ; soltar_perto(ficha, pos, min, max). Os dois que criam carro
##   devolvem null se a placa já está em cena, e quem pediu tira o carro depois com remover(v) ou dispensar(v).
## Eventos.colisao_veiculo: força = km/h perdidos na batida (ou km/h do carro, se atropelou alguém).

const Malha := preload("res://veiculos/malha.gd")
const Transito := preload("res://veiculos/transito.gd")
const Veiculo := preload("res://veiculos/veiculo.gd")
const Vagas := preload("res://veiculos/vagas.gd")
const Parados := preload("res://veiculos/parados.gd")

const CORES := {"prata": Color("a9adb0"), "branco": Color("e6e5e0"), "preto": Color("17181a"), "cinza": Color("5b6064"),
	"vermelho": Color("8c1f22"), "azul": Color("27466b"), "bege": Color("b7a98a"), "verde": Color("2f4a3a")}
const PESO_CORES := {"prata": 24, "branco": 26, "preto": 18, "cinza": 14, "vermelho": 8, "azul": 5, "bege": 3, "verde": 2}
const VAGA_CASA := Vector3(-172, 0, 116.2)
const LETRAS := "ABCDEFGHIJKLMNOPQRSTUVWXYZ"

## placa -> ficha
var registro := {}
var malha: Malha
var transito: Transito
var parados: Parados

var _vagas: Vagas
var _roubados: Array[String] = [] ## placas dos roubados/furtados do dia
var _salvos: Array = []
var _sortear_parados := false ## save de antes de existirem os roubados parados
var _quadro_lista := -1
var _lista: Array = []
var _pessoas: Array = []
var _sirenes: Array = []


func _ready() -> void:
	malha = Malha.new(Dados.mapa().ruas)
	transito = Transito.new()
	transito.name = "Transito"
	add_child(transito)
	parados = Parados.new()
	parados.name = "Parados"
	add_child(parados)
	Eventos.jogo_iniciado.connect(_ao_iniciar)
	Eventos.interior_saiu.connect(func(_id): _encher_a_rua.call_deferred())
	Relogio.dia_passou.connect(func(_d): _virar_o_dia())


func novo_jogo() -> void:
	registro.clear()
	_roubados.clear()
	_salvos = []
	malha.interdicoes.clear()
	transito.limpar()
	parados.limpar()


func _ao_iniciar(novo: bool) -> void:
	transito.limpar()
	vagas() # monta a planta agora: no meio do jogo daria um tranco
	if _roubados.is_empty():
		sortear_roubados()
	elif _sortear_parados:
		parados.sortear(_roubados)
	_sortear_parados = false
	if novo or _salvos.is_empty():
		_preparar_frota()
	else:
		_recriar_salvos()
	_encher_a_rua()


func _encher_a_rua() -> void:
	parados.atualizar(true)
	transito.encher()


# --- Fichas, placas e registro ---------------------------------------------------------------

## situacao: "regular","roubado","furtado","licenciamento_vencido"
func nova_ficha(modelo: String = "hatch") -> Dictionary:
	var sinais: Array[String] = []
	if randf() < 0.05:
		sinais.append(["farol_apagado", "ziguezague", "sem_cinto", "celular_ao_volante"].pick_random())
	return {"placa": nova_placa(), "modelo": modelo, "cor": _sortear_cor(), "ano": 2030 - mini(24, int(absf(randfn(0.0, 6.5)))),
		"proprietario": String(Populacao.nova_ficha("civil").nome), "situacao": "licenciamento_vencido" if randf() < 0.07 else "regular",
		"adulterado": false, "placa_original": "", "itens": [], "sinais": sinais, "condutor": {}}


## Placa Mercosul ABC1D23, sem repetir as do registro.
func nova_placa() -> String:
	var p := ""
	while p == "" or registro.has(p):
		p = ""
		for i in 7:
			p += LETRAS[randi() % 26] if i in [0, 1, 2, 4] else str(randi() % 10)
	return p


func _sortear_cor() -> String:
	var r := randi() % 100
	for c: String in PESO_CORES:
		r -= int(PESO_CORES[c])
		if r < 0:
			return c
	return "prata"


## Consulta usada pelo COPOM. {} se a placa não existe.
func consultar_placa(placa: String) -> Dictionary:
	return registro.get(placa.strip_edges().to_upper().replace("-", ""), {})


func roubados_do_dia() -> Array:
	return _roubados.map(func(p): return registro[p])


func marcar_recuperado(placa: String) -> void:
	if registro.has(placa):
		registro[placa].situacao = "regular"
	_roubados.erase(placa)
	parados.recuperar(placa)


## 1 ou 2 roubados do dia que estão estacionados, com o lugar conhecido mais perto: [{"placa", "lugar"}].
func roubado_parado_do_dia() -> Array:
	return parados.lista.map(func(e: Dictionary) -> Dictionary: return {"placa": e.placa, "lugar": e.lugar})


## Um roubado que roda pela cidade e ainda não está em cena ({} se não sobrou nenhum). Os parados do dia não contam.
func roubado_fora_de_cena() -> Dictionary:
	var em_cena := _placas_em_cena()
	var fora := _roubados.filter(func(p): return not em_cena.has(p) and not parados.tem(p))
	return {} if fora.is_empty() else registro[fora.pick_random()]


func _placas_em_cena() -> Array:
	return lista().filter(func(v): return is_instance_valid(v)).map(func(v): return v.ficha.placa)


## 3 a 10 veículos roubados ou furtados por dia. Os que ninguém achou ontem saem de circulação.
func sortear_roubados() -> void:
	var em_cena := _placas_em_cena()
	_roubados = _roubados.filter(func(p): return em_cena.has(p))
	var quantos := randi_range(3, 10)
	while _roubados.size() < quantos:
		var f := nova_ficha(["hatch", "hatch", "sedan", "suv", "pickup", "van", "moto", "moto"].pick_random())
		f.situacao = "roubado" if randf() < 0.55 else "furtado"
		if randf() < 0.3:
			f.sinais = ["vidro_quebrado"]
		registro[f.placa] = f
		_roubados.append(f.placa)
	parados.sortear(_roubados)
	# O registro não cresce para sempre: esquece placas comuns de quem já saiu de cena.
	if registro.size() > 600:
		for p: String in registro.keys():
			if not em_cena.has(p) and not _roubados.has(p):
				registro.erase(p)


# --- Criar, achar, remover -------------------------------------------------------------------

## Cria veículo em jogo. tipo: "hatch","sedan","suv","pickup","van","moto","viatura_sw4"/"viatura_duster","moto_rocam".
## Ficha incompleta é completada (chaves extras ficam). Sem condutor, fica parado; o trânsito não recicla.
func criar(tipo: String, onde: Transform3D, ficha: Dictionary = {}) -> Node3D:
	if not Dados.ler("res://veiculos/dados/tipos.json").has(tipo):
		push_error("Veiculos: tipo desconhecido: " + tipo)
		return null
	var completa := nova_ficha(tipo)
	if tipo.begins_with("viatura") or tipo == "moto_rocam":
		completa.merge({"cor": "branco", "proprietario": "Polícia Militar do Estado de São Paulo", "situacao": "regular", "sinais": [],
			"combustivel": randf_range(0.6, 1.0), "prefixo": "%s-57%03d" % ["R" if tipo == "moto_rocam" else "M", randi_range(100, 399)]}, true)
	# Sem alterar a constante que alguém possa ter passado.
	if ficha.is_read_only():
		ficha = ficha.duplicate(true)
	ficha.merge(completa)
	ficha.modelo = tipo
	registro[ficha.placa] = ficha
	var v := Veiculo.new()
	v.montar(tipo, ficha)
	v.transform = onde
	(Jogo.principal.veiculos if Jogo.principal and Jogo.principal.veiculos else self).add_child(v)
	_quadro_lista = -1
	return v


## Põe o carro da ficha parado numa vaga da rua a até `raio` metros de `pos`, na mais próxima que estiver livre:
## junto à guia, na mão certa, longe de garagem, faixa, esquina e ponto de ônibus. Fica trancado e sem condutor.
## null se não houver vaga ou se a placa já estiver em cena. Não confere se o jogador está olhando.
func estacionar_perto(ficha: Dictionary, pos: Vector3, raio: float = 45.0) -> Node3D:
	var tipo: String = ficha.get("modelo", "hatch")
	if por_placa(ficha.get("placa", "")) != null:
		return null
	var m := medidas(tipo)
	for v in vagas().perto(pos, m.comprimento, m.largura, raio):
		if vagas().livre(v.t, m.comprimento, m.largura):
			return criar(tipo, v.t, ficha)
	return null


## Põe o veículo da ficha para circular, a uma distância de `pos` entre `minimo` e `maximo`, fora da vista do jogador
## (ou, se não der, a mais de 80 m dele). null se não couber agora ou se a placa já estiver em cena.
## O trânsito não o recicla: no fim, chame dispensar(v), que o devolve ao trânsito, ou remover(v).
func soltar_perto(ficha: Dictionary, pos: Vector3, minimo: float, maximo: float) -> Node3D:
	if por_placa(ficha.get("placa", "")) != null:
		return null
	return transito.soltar(ficha, pos, minimo, maximo)


func por_placa(placa: String) -> Node3D:
	if placa != "":
		for v in lista():
			if is_instance_valid(v) and v.ficha.placa == placa:
				return v
	return null


## Linha de dados/tipos.json: comprimento, largura, nome...
func medidas(tipo: String) -> Dictionary:
	return Dados.ler("res://veiculos/dados/tipos.json")[tipo]


## Planta das vagas de rua, montada na primeira vez que alguém precisa.
func vagas() -> Vagas:
	if _vagas == null:
		_vagas = Vagas.new()
	return _vagas


## O ponto está no quadro da câmera? Não conta parede no caminho.
func a_vista(pos: Vector3) -> bool:
	var cam := get_viewport().get_camera_3d()
	return cam != null and cam.is_position_in_frustum(pos + Vector3.UP)


func remover(v: Node3D) -> void:
	if not is_instance_valid(v) or v.is_queued_for_deletion():
		return
	_esvaziar(v)
	_quadro_lista = -1
	v.queue_free()


func _esvaziar(v: Node3D) -> void:
	for q: Variant in v.ocupantes.duplicate():
		if is_instance_valid(q):
			v.sair(q)


## Manda embora: apaga a sirene, segue no trânsito e some quando estiver longe do jogador.
func dispensar(v: Node3D) -> void:
	if not is_instance_valid(v):
		return
	v.apagar_emergencia()
	v.reciclavel = true
	v.circular(45.0)


func por_prefixo(prefixo: String) -> Node3D:
	for v in lista():
		if is_instance_valid(v) and v.ficha.get("prefixo", "") == prefixo:
			return v
	return null


func perto(pos: Vector3, raio: float) -> Array:
	return lista().filter(func(v): return is_instance_valid(v) and v.global_position.distance_to(pos) <= raio)


## Todos os veículos em cena. Vale para o tique de física atual; não guarde.
func lista() -> Array:
	_atualizar_listas()
	return _lista


## Jogador e NPCs fora de veículos.
func pessoas_a_pe() -> Array:
	_atualizar_listas()
	return _pessoas


func sirenes() -> Array:
	_atualizar_listas()
	return _sirenes


func _atualizar_listas() -> void:
	var q := Engine.get_physics_frames()
	if q == _quadro_lista:
		return
	_quadro_lista = q
	_lista = get_tree().get_nodes_in_group("veiculo").filter(func(v): return not v.is_queued_for_deletion())
	# Viatura correndo só com o giroflex também pede passagem.
	_sirenes = _lista.filter(func(v): return v.sirene or (v.giroflex and v.ia != null and v.ia.modo != "" and v.ia.urgente()))
	_pessoas = get_tree().get_nodes_in_group("npc").filter(func(n): return n.get("veiculo") == null)
	if Jogo.jogador and Jogo.jogador.veiculo == null:
		_pessoas.append(Jogo.jogador)


func lugar_livre(pos: Vector3, raio: float) -> bool:
	return perto(pos, raio).is_empty()


# --- Ruas ------------------------------------------------------------------------------------

## Rota pelas ruas (lista de Vector3 na faixa da direita).
## `sentido` = frente do veículo, para não pedir meia-volta. Entra e sai do pátio do batalhão pelo portão.
func rota(de: Vector3, para: Vector3, sentido: Vector3 = Vector3.ZERO) -> PackedVector3Array:
	var sai := no_patio(de)
	var entra := no_patio(para)
	var chao := Vector3(1, 0, 1)
	if sai and entra:
		return Malha.ligar(PackedVector3Array(), PackedVector3Array([de * chao, para * chao]))
	var portao := Dados.vetor(Dados.lugar("batalhao").patio.saida)
	var faixa_oeste := Vector3(portao.x, 0, -malha.largura_lo[2] / 4.0)
	var r := PackedVector3Array()
	if sai:
		# Alinha com o portão, sai e entra na faixa mais próxima (rumo oeste).
		r = Malha.ligar(r, PackedVector3Array([de * chao, Vector3(de.x, 0, minf(de.z + 5.0, -18.0)), Vector3(portao.x, 0, -17.0)]))
		r = Malha.ligar(r, Malha.curva(Vector3(portao.x, 0, -11.5), faixa_oeste, faixa_oeste + Vector3(-7.5, 0, 0)))
		return Malha.ligar(r, malha.rota(r[r.size() - 1], para, Vector3.LEFT))
	if entra:
		r = malha.rota(de, faixa_oeste + Vector3(7.5, 0, 0), sentido, 2)
		r = Malha.ligar(r, Malha.curva(faixa_oeste + Vector3(7.5, 0, 0), faixa_oeste, Vector3(portao.x, 0, -11.5)))
		return Malha.ligar(r, PackedVector3Array([para * chao]))
	return malha.rota(de, para, sentido)


func no_patio(pos: Vector3) -> bool:
	var c := Dados.vetor(Dados.lugar("batalhao").patio.centro)
	return absf(pos.x - c.x) < 17.0 and absf(pos.z - c.z) < 16.0


func na_rua(pos: Vector3) -> bool:
	return (malha.localizar(pos).ponto as Vector3).distance_to(Vector3(pos.x, 0, pos.z)) < 7.0


## Lugar livre na faixa, a cerca de `distancia` metros do ponto e já virado para ele. Bom para quem chega dirigindo.
func ponto_de_partida(pos: Vector3, distancia: float = 100.0) -> Transform3D:
	var melhor := Transform3D(Basis.IDENTITY, pos)
	var nota := INF
	for ix in malha.xs.size():
		for iz in malha.zs.size():
			for r in 4:
				var de := Vector2i(ix, iz)
				if malha.vizinho(de, r) == malha.NENHUM:
					continue
				for t: float in [22.0, 48.0, 74.0, 96.0]:
					var p := malha.centro(de) + malha.RUMOS[r] * t + malha.faixa(de, r)
					var n := absf(p.distance_to(pos) - distancia) - malha.RUMOS[r].dot((pos - p).normalized()) * 25.0
					if n < nota and lugar_livre(p, 8.0):
						nota = n
						melhor = Transform3D(Basis.looking_at(malha.RUMOS[r]), p)
	return melhor


## Fecha um trecho ao trânsito comum (blitz, acidente). Rotas pedidas também o evitam, se houver outro caminho.
func interditar(id: String, pos: Vector3, raio: float) -> void:
	malha.interdicoes[id] = {"pos": Vector3(pos.x, 0, pos.z), "raio": raio}


func liberar_trecho(id: String) -> void:
	malha.interdicoes.erase(id)


# --- Frota fixa: carro do jogador e pátio do batalhão ----------------------------------------

func _preparar_frota() -> void:
	var carro := criar("hatch", Transform3D(Basis.looking_at(Vector3.RIGHT), VAGA_CASA), {"cor": "prata", "ano": 2017,
		"proprietario": Jogo.nome_guerra, "situacao": "regular", "sinais": [], "do_jogador": true})
	carro.trancado = false
	var vagas: Array = Dados.lugar("batalhao").patio.vagas
	var tipos := ["viatura_sw4", "viatura_duster", "viatura_sw4", "viatura_duster", "moto_rocam"]
	for i in vagas.size():
		criar(tipos[i % tipos.size()], _na_vaga(vagas[i]), {"patio": i})


func _na_vaga(vaga: Array) -> Transform3D:
	return Transform3D(Basis.looking_at(Vector3(0, 0, 1)), Dados.vetor(vaga))


func carro_do_jogador() -> Node3D:
	for v in lista():
		if is_instance_valid(v) and v.ficha.get("do_jogador", false):
			return v
	return null


## Viatura do pátio, destrancada e pronta. `ficha` acrescenta chaves (prefixo, dona...). Cria uma se o pátio estiver vazio.
func viatura_para_servico(tipo: String, ficha: Dictionary = {}) -> Node3D:
	var achada: Node3D = null
	for v in lista():
		if is_instance_valid(v) and v.tipo == tipo and v.ficha.has("patio") and v.trancado and v.ocupantes.is_empty():
			achada = v
			break
	if achada == null:
		var patio: Dictionary = Dados.lugar("batalhao").patio
		var onde := _na_vaga(patio.centro)
		for vaga: Array in patio.vagas:
			if lugar_livre(Dados.vetor(vaga), 2.2):
				onde = _na_vaga(vaga)
				break
		achada = criar(tipo, onde, {"patio": 0})
	achada.ficha.merge(ficha, true)
	achada.visual.atualizar_prefixo()
	achada.consertar()
	achada.trancado = false
	return achada


## Fim do turno: tira todos, tranca e guarda na vaga.
func devolver_viatura(v: Node3D) -> void:
	if not is_instance_valid(v):
		return
	_esvaziar(v)
	v.apagar_emergencia()
	v.ligar_farol(false)
	v.parar_ia()
	v.tem_condutor = false
	v.trancado = true
	v.assentos_permitidos = []
	v.consertar()
	v.ficha.patio = 0
	for vaga: Array in Dados.lugar("batalhao").patio.vagas:
		if perto(Dados.vetor(vaga), 2.2).all(func(o): return o == v):
			v.teleportar(_na_vaga(vaga))
			return
	remover(v)


## Enche o tanque. false se não é veículo de serviço. Quem chama cuida do lugar, do tempo e da fala.
func abastecer(v: Node3D) -> bool:
	if not is_instance_valid(v) or not v.eh_viatura():
		return false
	v.combustivel = 1.0
	return true


func _virar_o_dia() -> void:
	sortear_roubados()
	# As outras equipes também usam o pátio: o que ficou guardado quase vazio volta abastecido.
	for v in lista():
		if v.ficha.has("patio") and v.trancado and v.ocupantes.is_empty() and v.combustivel < 0.25:
			v.combustivel = randf_range(0.6, 1.0)


# --- Salvar ----------------------------------------------------------------------------------

## Trânsito comum e carros de ocorrência renascem sozinhos; guarda só a frota fixa.
func exportar() -> Dictionary:
	var salvos := []
	for v in lista():
		if not is_instance_valid(v) or not (v.ficha.has("patio") or v.ficha.get("do_jogador", false)):
			continue
		var o: Vector3 = v.global_position
		var f: Dictionary = v.ficha.duplicate(true)
		if v.eh_viatura():
			f.combustivel = v.combustivel
		salvos.append({"tipo": v.tipo, "ficha": f, "pos": [o.x, o.y, o.z], "giro": v.global_rotation.y, "dano": v.dano,
			"trancado": v.trancado, "permitidos": v.assentos_permitidos, "farol": v.farol,
			"jogador": v.assento_de(Jogo.jogador) if Jogo.jogador else ""})
	return {"salvos": salvos, "roubados": roubados_do_dia(), "parados": parados.exportar()}


func importar(d: Dictionary) -> void:
	novo_jogo()
	_salvos = d.get("salvos", [])
	for f: Dictionary in d.get("roubados", []):
		f.ano = int(f.ano)
		registro[f.placa] = f
		_roubados.append(f.placa)
	_sortear_parados = not d.has("parados")
	parados.importar(d.get("parados", []).filter(func(e): return registro.has(e.placa)))


func _recriar_salvos() -> void:
	for s: Dictionary in _salvos:
		var f: Dictionary = s.ficha
		for k: String in ["ano", "patio"]:
			if f.has(k):
				f[k] = int(f[k])
		var v := criar(s.tipo, Transform3D(Basis(Vector3.UP, float(s.giro)), Dados.vetor(s.pos)), f)
		v.definir_dano(float(s.dano))
		v.assentos_permitidos = s.permitidos
		v.trancado = s.trancado
		v.ligar_farol(s.farol)
		if String(s.jogador) != "" and not Mundo.em_interior():
			v.entrar(Jogo.jogador, s.jogador)
	_salvos = []
