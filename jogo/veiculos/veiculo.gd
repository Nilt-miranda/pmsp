extends RigidBody3D
## Um veículo de quatro rodas ou moto. API pública descrita no topo de veiculos.gd.
## Física: corpo rígido apoiado em quatro raios (mola e amortecedor) com aderência por roda.
## Frente = -Z. Origem no chão, no meio do comprimento.

signal chegou()
signal encostou()
signal fugindo()
## como: "escapou" (sumiu de vista), "bateu" (parou no acidente), "desistiu" (parou sozinho).
signal fuga_encerrada(como: String)

const Porta := preload("res://veiculos/porta.gd")
const Condutor := preload("res://veiculos/condutor.gd")
const Visual := preload("res://veiculos/visual.gd")
const ASSENTOS := ["motorista", "passageiro", "tras_esq", "tras_dir"]
const APELIDOS := {"encarregado": "passageiro", "P2": "tras_esq", "P3": "tras_dir"}
const GRAVIDADE := 9.8
const COMPRESSAO := 0.097 ## compressão da mola com o veículo parado
const RIGIDEZ := GRAVIDADE / COMPRESSAO
const AMORTECIMENTO := 9.5
const AUTONOMIA := 17000.0 ## metros com um tanque: uns 3 turnos de patrulha
const RESERVA := 0.12
const ALCANCE := 0.28 ## o raio começa este tanto acima do cubo da roda

var ficha := {}
var tipo := "hatch"
var dados := {}
var motorista: Node3D = null
var ocupantes: Array = []
## Se true, ninguém entra pelas portas.
var trancado := true: set = _definir_trancado
## Vazio = qualquer assento livre serve ao jogador.
var assentos_permitidos: Array = []
var comprimento := 4.0
var largura := 1.7
var altura := 1.5
var dano := 0.0
## Tanque da viatura ou da moto ROCAM, de 0 a 1 (nos outros fica em 1). Vazio não para o veículo: na reserva só avisa.
var combustivel := 1.0
var sirene := false
var giroflex := false ## só a luz, sem som
var tombada := false ## moto caída no chão
var farol := false
var pisca_alerta := false
var em_fuga := false
## True quando a IA conduz com o boneco simples no lugar de uma pessoa de verdade.
var tem_condutor := false: set = _definir_condutor
## Só o trânsito marca true: pode ser retirado quando ficar longe do jogador.
var reciclavel := false

# Comandos (jogador ou IA escrevem aqui)
var gas := 0.0
var freio := 0.0
var direcao := 0.0 ## -1 esquerda, 1 direita
var angulo_ia := INF ## ângulo pedido pela IA, em radianos (INF = usa direcao)
var freio_mao := true
var re := false

var ia: Condutor
var visual: Visual
var em_solo := 0
var velocidade_longa := 0.0
var angulo_rodas := 0.0
var rodas: Array[Dictionary] = []

var _assentos := {} ## assento -> nó
var _camadas := {} ## id do ocupante -> [layer, mask]
var _raio_q := PhysicsRayQueryParameters3D.new()
var _vel_antes := Vector3.ZERO
var _parado_ha := 0.0
var _capotado_ha := 0.0
var _troca := 0.0
var _inclinacao := 0.0
var _atropelados := {}
var _abordado := false
var _condutor_solto: Node3D = null
var _sirene_som: AudioStreamPlayer3D
var _resposta := ""


func montar(novo_tipo: String, nova: Dictionary) -> void:
	tipo = novo_tipo
	ficha = nova
	dados = Dados.ler("res://veiculos/dados/tipos.json")[tipo]
	comprimento = dados.comprimento
	largura = dados.largura
	altura = dados.altura
	combustivel = clampf(float(ficha.get("combustivel", 1.0)), 0.0, 1.0) if eh_viatura() else 1.0
	name = tipo.capitalize().replace(" ", "")
	add_to_group("veiculo")
	mass = dados.massa
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0, 0.5 if eh_moto() else altura * 0.34, _eixo_dianteiro() + float(dados.entre_eixos) * 0.5)
	collision_layer = 1 << 3
	collision_mask = (1 << 0) | (1 << 3)
	physics_material_override = PhysicsMaterial.new()
	physics_material_override.friction = 0.25
	physics_material_override.bounce = 0.08
	linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	angular_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	linear_damp = 0.0
	angular_damp = 0.4
	contact_monitor = true
	max_contacts_reported = 4
	body_entered.connect(_ao_bater)
	_montar_colisao()
	var ze := _eixo_dianteiro()
	var m := float(dados.bitola) / 2.0
	for i in 4:
		rodas.append({"pos": Vector3(-m if i % 2 == 0 else m, float(dados.raio), ze if i < 2 else ze + float(dados.entre_eixos)),
			"frente": i < 2, "comp": COMPRESSAO, "giro": 0.0, "solo": true, "escorrega": 0.0})
	_raio_q.collision_mask = 1
	visual = Visual.new()
	visual.name = "Visual"
	add_child(visual)
	visual.montar(self)


func _exit_tree() -> void:
	# Quem estava dentro não some junto com o carro.
	if not is_queued_for_deletion():
		return
	for q: Variant in _assentos.values():
		if is_instance_valid(q) and not q.is_queued_for_deletion() and q.is_inside_tree():
			sair(q)


func _eixo_dianteiro() -> float:
	return -float(dados.comprimento) / 2.0 + float(dados.balanco)


## Casco inferior chanfrado (sobe guia sem enroscar) e cabine.
func _montar_colisao() -> void:
	var c := comprimento / 2.0
	var l := largura / 2.0
	if eh_moto():
		_casco([Vector3(l * 0.55, 0.32, c * 0.85), Vector3(l * 0.55, 1.0, c * 0.8), Vector3(l * 0.55, 0.32, -c * 0.9), Vector3(l * 0.55, 1.0, -c * 0.7)])
		return
	var cintura := altura * 0.56
	_casco([Vector3(l * 0.8, 0.30, c * 0.8), Vector3(l, 0.42, c * 0.95), Vector3(l, cintura, c * 0.97),
		Vector3(l * 0.8, 0.30, -c * 0.8), Vector3(l * 0.95, 0.42, -c * 0.95), Vector3(l * 0.95, cintura * 0.92, -c * 0.97)])
	var tras := c * (0.25 if tipo == "pickup" else (0.55 if tipo == "sedan" else 0.93))
	var frente_c := -c * (0.62 if tipo == "van" else 0.42)
	_casco([Vector3(l * 0.95, cintura, tras), Vector3(l * 0.76, altura * 0.98, tras - 0.12),
		Vector3(l * 0.95, cintura, frente_c), Vector3(l * 0.76, altura * 0.98, frente_c * 0.35)])


func _casco(meio: Array) -> void:
	var pontos := PackedVector3Array()
	for p: Vector3 in meio:
		pontos.append(p)
		pontos.append(Vector3(-p.x, p.y, p.z))
	var f := CollisionShape3D.new()
	f.shape = ConvexPolygonShape3D.new()
	f.shape.points = pontos
	add_child(f)


# --- Consultas -------------------------------------------------------------------------------

func eh_moto() -> bool:
	return dados.get("moto", false)


func eh_viatura() -> bool:
	return dados.get("viatura", false)


func nome_exibido() -> String:
	if ficha.has("prefixo"):
		return "viatura " + String(ficha.prefixo)
	return "seu carro" if ficha.get("do_jogador", false) else String(dados.nome).to_lower()


func velocidade_kmh() -> float:
	return linear_velocity.length() * 3.6


func parado() -> bool:
	return linear_velocity.length_squared() < 0.16


func frente() -> Vector3:
	return -global_basis.z


## Assentos existentes neste veículo.
func assentos() -> Array:
	var r: Array = dados.get("assentos", ASSENTOS).duplicate()
	if eh_viatura() and not eh_moto():
		r.append("preso")
	return r


func assento_de(quem: Node3D) -> String:
	for a: String in _assentos:
		if is_instance_valid(_assentos[a]) and _assentos[a] == quem:
			return a
	return ""


func quem_esta(assento: String) -> Node3D:
	var q: Variant = _assentos.get(APELIDOS.get(assento, assento))
	return q if is_instance_valid(q) else null


func _livre(assento: String) -> bool:
	return assentos().has(assento) and quem_esta(assento) == null and not (assento == "motorista" and tem_condutor)


## Ponto de contato do quadril com o banco, no espaço do veículo.
func assento_local(assento: String) -> Vector3:
	var x := largura * 0.215
	var y := float(dados.banco)
	var z := float(dados.banco_z)
	var zt := float(dados.get("banco_tras_z", z))
	if eh_moto():
		return Vector3(0, y, z) if assento == "motorista" else Vector3(0, y + 0.05, zt)
	match assento:
		"motorista":
			return Vector3(-x, y, z)
		"passageiro":
			return Vector3(x, y, z)
		"tras_esq":
			return Vector3(-x, y + 0.03, zt)
		"tras_dir":
			return Vector3(x, y + 0.03, zt)
	return Vector3(0, y, comprimento / 2.0 - 0.62)


func transform_assento(assento: String) -> Transform3D:
	return visual.global_transform * Transform3D(Basis.IDENTITY, assento_local(APELIDOS.get(assento, assento)))


## Ponto no chão, do lado de fora, junto à porta do assento.
func ponto_porta(assento: String) -> Vector3:
	var a: String = APELIDOS.get(assento, assento)
	var p := assento_local(a)
	if a == "preso":
		return global_transform * Vector3(0, 0, comprimento / 2.0 + 0.75)
	var lado := 1.0 if p.x > 0.05 else -1.0
	return global_transform * Vector3(lado * (largura / 2.0 + 0.55), 0, p.z - (0.0 if eh_moto() else 0.15))


## [esquerda, direita]: onde ficam as mãos de quem dirige.
func pegas() -> Array[Node3D]:
	return visual.pegas


func pedais() -> Array[Node3D]:
	return visual.pedais


# --- Entrar e sair ---------------------------------------------------------------------------

func pode_entrar(quem: Node3D, assento: String = "") -> bool:
	if trancado or em_fuga or velocidade_kmh() > 6.0 or quem.get("veiculo") != null:
		return false
	var a: String = APELIDOS.get(assento, assento)
	if not assentos_permitidos.is_empty() and a != "" and not assentos_permitidos.has(a):
		return false
	return a == "" or _livre(a)


## Coloca alguém no assento ("" = o livre mais próximo). Não confere tranca: isso é papel das portas.
func entrar(quem: Node3D, assento: String = "") -> bool:
	if not is_instance_valid(quem):
		return false
	var a: String = APELIDOS.get(assento, assento)
	if a == "":
		var perto := INF
		for op: String in assentos():
			if op == "preso" or not _livre(op) or (not assentos_permitidos.is_empty() and not assentos_permitidos.has(op)):
				continue
			var d := ponto_porta(op).distance_squared_to(quem.global_position)
			if d < perto:
				perto = d
				a = op
	# Pessoa de verdade no volante toma o lugar do boneco da IA.
	if a == "motorista" and tem_condutor and quem != Jogo.jogador:
		tem_condutor = false
	if a == "" or not _livre(a):
		return false
	var antes: Variant = quem.get("veiculo")
	if is_instance_valid(antes):
		antes.sair(quem)
	_assentos[a] = quem
	ocupantes = _assentos.values()
	if quem is CollisionObject3D:
		_camadas[quem.get_instance_id()] = [quem.collision_layer, quem.collision_mask]
		quem.collision_layer = 0
		quem.collision_mask = 0
	if quem == _condutor_solto:
		_condutor_solto = null
	quem.set("veiculo", self)
	quem.set("assento", a)
	if a == "motorista":
		motorista = quem
	quem.global_transform = transform_assento(a)
	quem.reset_physics_interpolation()
	if quem == Jogo.jogador:
		_troca = 0.4
		if na_reserva():
			_avisar_reserva()
		if a == "motorista":
			parar_ia()
			freio = 0.0
			freio_mao = false
			acordar()
	elif quem.has_method("animar"):
		quem.animar("dirigir" if a == "motorista" else "sentar")
	visual.atualizar_motor()
	if quem == Jogo.jogador:
		Eventos.veiculo_entrou.emit(self)
	return true


func sair(quem: Node3D) -> void:
	var a := assento_de(quem)
	if a == "":
		return
	_assentos.erase(a)
	ocupantes = _assentos.values()
	if a == "motorista":
		motorista = null
		gas = 0.0
		freio = 0.0
		direcao = 0.0
		freio_mao = true
		if ia:
			ia.modo = ""
	var destino := _ponto_livre(a)
	if quem is CollisionObject3D and _camadas.has(quem.get_instance_id()):
		var c: Array = _camadas[quem.get_instance_id()]
		quem.collision_layer = c[0]
		quem.collision_mask = c[1]
		_camadas.erase(quem.get_instance_id())
	quem.set("veiculo", null)
	quem.set("assento", "")
	var olhar := frente()
	olhar.y = 0.0
	if olhar.length_squared() < 0.01:
		olhar = Vector3.FORWARD
	var t := Transform3D(Basis.looking_at(olhar.normalized()), destino)
	if quem.has_method("teleportar"):
		quem.teleportar(t)
	else:
		quem.global_transform = t
		quem.reset_physics_interpolation()
	if quem != Jogo.jogador and quem.has_method("animar"):
		quem.animar("parado")
	visual.atualizar_motor()
	if quem == Jogo.jogador:
		if sirene:
			ligar_sirene(false)
		Eventos.veiculo_saiu.emit(self)


## Primeiro lugar onde cabe uma pessoa em pé: a própria porta, a outra, atrás, na frente, em volta, em cima.
func _ponto_livre(assento: String) -> Vector3:
	var espaco := get_world_3d().direct_space_state
	var corpo := PhysicsShapeQueryParameters3D.new()
	var capsula := CapsuleShape3D.new()
	capsula.radius = 0.32
	capsula.height = 1.75
	corpo.shape = capsula
	corpo.collision_mask = 0b1101
	var raio := PhysicsRayQueryParameters3D.new()
	raio.collision_mask = 1
	var p := ponto_porta(assento)
	var local := to_local(p)
	var tentativas: Array[Vector3] = [p, global_transform * Vector3(-local.x, 0, local.z),
		global_transform * Vector3(0, 0, comprimento / 2.0 + 0.7), global_transform * Vector3(0, 0, -comprimento / 2.0 - 0.7)]
	for r: float in [2.4, 3.4, 4.6, 6.0]:
		for i in 12:
			tentativas.append(global_position + Vector3(cos(i * TAU / 12.0), 0, sin(i * TAU / 12.0)) * r)
	var centro := global_position + Vector3.UP
	for t in tentativas:
		raio.from = Vector3(t.x, global_position.y + 1.6, t.z)
		raio.to = raio.from + Vector3.DOWN * 3.2
		var chao := espaco.intersect_ray(raio)
		if chao.is_empty() or chao.normal.y < 0.7:
			continue
		corpo.transform = Transform3D(Basis.IDENTITY, chao.position + Vector3.UP * 0.95)
		if not espaco.intersect_shape(corpo, 1).is_empty():
			continue
		# Não pode haver parede entre o carro e o ponto.
		raio.from = centro
		raio.to = chao.position + Vector3.UP
		if espaco.intersect_ray(raio).is_empty():
			return chao.position + Vector3.UP * 0.02
	return global_position + Vector3.UP * (altura + 0.1)


func _definir_trancado(v: bool) -> void:
	trancado = v
	if not v and not dados.is_empty() and not has_node("Portas"):
		_criar_portas()


func _criar_portas() -> void:
	var raiz := Node3D.new()
	raiz.name = "Portas"
	add_child(raiz)
	for a: String in assentos():
		if a == "preso":
			continue
		var p := Porta.new()
		p.veiculo = self
		p.assento = a
		p.raio = 0.7 if eh_moto() else 0.62
		var l := assento_local(a)
		var lado := signf(l.x) if not eh_moto() else (-1.0 if a == "motorista" else 1.0)
		p.position = Vector3(lado * (largura / 2.0 + (0.05 if eh_moto() else 0.1)), 1.0, l.z - 0.05)
		raiz.add_child(p)


func _definir_condutor(v: bool) -> void:
	tem_condutor = v
	if visual:
		visual.mostrar_boneco(v)
		visual.atualizar_motor()


## Ficha (Populacao.nova_ficha) de quem conduz. Criada na primeira vez que alguém pergunta.
func ficha_condutor() -> Dictionary:
	if is_instance_valid(motorista) and motorista.get("ficha") is Dictionary:
		return motorista.ficha
	if (ficha.get("condutor", {}) as Dictionary).is_empty():
		var c: Dictionary = Populacao.nova_ficha("suspeito" if roubado() else "civil")
		if not roubado() and String(ficha.get("proprietario", "")) != "" and randf() < 0.8:
			c.nome = ficha.proprietario
		ficha.condutor = c
	return ficha.condutor


func roubado() -> bool:
	return ficha.get("situacao", "") in ["roubado", "furtado"]


## Tira o condutor do carro como NPC em pé na porta. Devolve null se não havia ninguém ou se a Populacao não criou.
func fazer_descer() -> Node3D:
	if is_instance_valid(motorista):
		var m := motorista
		sair(m)
		return m
	if not tem_condutor:
		return null
	var npc: Node3D = Populacao.criar(ficha_condutor(), _ponto_livre("motorista"), "veiculos")
	if npc == null:
		return null
	parar_ia()
	tem_condutor = false
	_condutor_solto = npc
	return npc


# --- Comandos para outros sistemas -----------------------------------------------------------

func _pegar_ia() -> Condutor:
	if ia == null:
		ia = Condutor.new()
		ia.name = "Condutor"
		ia.v = self
		add_child(ia)
	if motorista == null and not tem_condutor:
		tem_condutor = true
	acordar()
	return ia


## Segue as ruas até o destino e encosta na guia. opcoes: "urgente" (corre, fura cruzamento com cuidado),
## "sirene" (liga só o giroflex e implica urgente; o som é sempre decisão do jogador), "vel" (km/h), "encostar" (false = para na própria faixa).
func dirigir_ate(destino: Vector3, opcoes := {}) -> void:
	if opcoes.get("sirene", false):
		ligar_giroflex(true)
	var urgente: bool = opcoes.get("urgente", opcoes.get("sirene", false))
	var s := frente() if Veiculos.na_rua(global_position) else Vector3.ZERO
	_pegar_ia().seguir(Veiculos.rota(global_position, destino, s), float(opcoes.get("vel", 75.0 if urgente else 42.0)),
		{"urgente": urgente, "encostar": opcoes.get("encostar", true)})


## Segue pontos dados. opcoes: "desviar" (contorna obstáculo parado; padrão true), "ignorar_semaforo", "urgente".
func seguir_rota(pontos: PackedVector3Array, vel_kmh: float = 40.0, opcoes := {}) -> void:
	_pegar_ia().seguir(Veiculos.malha.ligar(PackedVector3Array(), pontos), vel_kmh, opcoes)


## Acompanha outro veículo a uma distância, em metros.
func seguir_veiculo(alvo: Node3D, distancia: float = 9.0) -> void:
	_pegar_ia().acompanhar(alvo, distancia)


## Circula sem destino, como o trânsito comum.
func circular(vel_kmh: float = 40.0) -> void:
	_abordado = false
	_pegar_ia().circular(vel_kmh)


## Foge pelas ruas para longe do alvo. Termina em fuga_encerrada.
func fugir_de(alvo: Node3D) -> void:
	_abordado = true
	_pegar_ia().fugir(alvo)
	em_fuga = true
	fugindo.emit()


func encostar_em(pos: Vector3) -> void:
	dirigir_ate(pos, {"vel": 30.0})


## Freia e fica parado; a IA esquece a rota.
func parar_ia() -> void:
	em_fuga = false
	angulo_ia = INF
	direcao = 0.0
	gas = 0.0
	if ia:
		ia.modo = ""
	freio = 0.6
	freio_mao = velocidade_kmh() < 8.0


## Ordem de parada. Devolve "obedeceu", "fugiu" ou "ignorou". A decisão de cada condutor não muda se repetir a ordem.
func mandar_encostar() -> String:
	if em_fuga:
		if not sem_saida():
			return "fugiu"
		# Fechado no trânsito com a polícia do lado: acabou a fuga.
		parar_ia()
		entregar_se()
		fuga_encerrada.emit("desistiu")
		encostou.emit()
		return "obedeceu"
	if (motorista == null and not tem_condutor) or (motorista != null and motorista == Jogo.jogador):
		return "obedeceu"
	if _resposta == "" or _resposta == "ignorou":
		_resposta = _decidir_ordem()
	match _resposta:
		"obedeceu":
			_abordado = true
			_pegar_ia().encostar()
		"fugiu":
			fugir_de(_autoridade())
	return _resposta


## Quem se entregou não foge de novo na ordem seguinte.
func entregar_se() -> void:
	_resposta = "obedeceu"
	_abordado = true
	freio_mao = true
	pisca_alerta = true


## True quando está quase parado e outro veículo fecha a frente: não há fuga possível.
func sem_saida() -> bool:
	if velocidade_kmh() > 9.0:
		return false
	for o: Node3D in Veiculos.perto(global_position, 11.0):
		if o == self or o.velocidade_kmh() > 9.0:
			continue
		var l := to_local(o.global_position)
		if l.z < 0.0 and -l.z < comprimento / 2.0 + float(o.comprimento) / 2.0 + 3.0 and absf(l.x) < largura / 2.0 + float(o.largura) / 2.0:
			return true
	return false


func _autoridade() -> Node3D:
	var j := Jogo.jogador
	if j and is_instance_valid(j.veiculo):
		return j.veiculo
	return j


func _decidir_ordem() -> String:
	if ficha.has("resposta"): # outros sistemas podem fixar: "obedeceu", "fugiu", "ignorou"
		return ficha.resposta
	var c := ficha_condutor()
	var j := Jogo.jogador
	var na_viatura: bool = j != null and is_instance_valid(j.veiculo) and j.veiculo.eh_viatura()
	var identificado: bool = na_viatura or (j != null and j.fardado)
	var foge := 0.01
	if roubado():
		foge = 0.45
	elif ficha.get("situacao", "") == "licenciamento_vencido":
		foge = 0.05
	if c.get("procurado", false):
		foge += 0.3
	if String(c.get("armado", "")) != "":
		foge += 0.1
	match String(c.get("temperamento", "calmo")):
		"assustado", "nervoso":
			foge *= 1.35
		"agressivo":
			foge *= 1.5
		"calmo":
			foge *= 0.8
	if eh_moto():
		foge *= 1.3
	if dano > 60.0:
		foge *= 0.3
	if sem_saida():
		foge = 0.0
	# Muita polícia por perto desanima a fuga.
	var viaturas := 0
	for v: Node3D in Veiculos.perto(global_position, 45.0):
		viaturas += int(v.eh_viatura())
	if viaturas >= 2:
		foge *= 0.6
	if not identificado:
		# À paisana: quem não deve ignora um desconhecido; quem deve desconfia menos.
		return "fugiu" if randf() < foge * 0.5 else ("obedeceu" if randf() < 0.3 else "ignorou")
	return "fugiu" if randf() < foge else "obedeceu"


## Fim da abordagem: o veículo volta a circular (se ainda houver quem conduza).
func liberar_abordagem() -> void:
	_abordado = false
	pisca_alerta = false
	_resposta = ""
	if is_instance_valid(_condutor_solto):
		Populacao.liberar(_condutor_solto)
		if is_instance_valid(_condutor_solto):
			_condutor_solto.queue_free()
		_condutor_solto = null
		tem_condutor = true
	if tem_condutor or (is_instance_valid(motorista) and motorista != Jogo.jogador):
		circular()


func abordado() -> bool:
	return _abordado


func ligar_sirene(sim: bool) -> void:
	if not eh_viatura() or sirene == sim:
		return
	sirene = sim
	visual.atualizar_giroflex()
	if sim and _sirene_som == null:
		_sirene_som = Audio.anexar("sirene_wail", self)
	elif is_instance_valid(_sirene_som):
		_sirene_som.stream_paused = not sim


## Desliga som e luz de emergência.
func apagar_emergencia() -> void:
	ligar_sirene(false)
	ligar_giroflex(false)


## Só a luz do giroflex, sem som.
func ligar_giroflex(sim: bool) -> void:
	if eh_viatura():
		giroflex = sim
		visual.atualizar_giroflex()


## Derruba a moto: quem estava nela sai e ela fica deitada até consertar().
func tombar() -> void:
	if not eh_moto() or tombada:
		return
	parar_ia()
	tem_condutor = false
	for q: Variant in _assentos.values():
		if is_instance_valid(q):
			sair(q)
	tombada = true
	trancado = true
	freio_mao = true
	visual.deitar()


func ligar_farol(sim: bool) -> void:
	farol = sim
	visual.atualizar_luzes()


func buzinar() -> void:
	Audio.tocar("buzina_moto" if eh_moto() else "buzina", global_position + Vector3.UP)


func definir_dano(valor: float) -> void:
	dano = clampf(valor, 0.0, 100.0)
	visual.atualizar_dano()


func consertar() -> void:
	definir_dano(0.0)
	if tombada:
		tombada = false
		visual.position = Vector3.ZERO


## Coloca o veículo parado e aprumado num lugar, sem interpolar.
func teleportar(t: Transform3D) -> void:
	global_transform = t
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	_vel_antes = Vector3.ZERO
	angulo_rodas = 0.0
	for r in rodas:
		r.comp = COMPRESSAO
	acordar()
	reset_physics_interpolation()


func acordar() -> void:
	sleeping = false
	_parado_ha = 0.0


# --- Simulação -------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	_troca = maxf(0.0, _troca - delta)
	for q: Variant in _assentos.values():
		if not is_instance_valid(q):
			_limpar_ocupantes()
			break
	var j := Jogo.jogador
	if j != null and _assentos.values().has(j):
		if motorista == j:
			_ler_jogador(delta)
		if Jogo.controle_livre() and Input.is_action_just_pressed("sirene"):
			ligar_sirene(not sirene) # qualquer um na viatura alcança o botão
		if _troca <= 0.0 and Jogo.controle_livre() and Input.is_action_just_pressed("interagir"):
			if velocidade_kmh() > 12.0:
				Interface.notificar("Pare o veículo para descer.")
			else:
				sair(j)
	if ia and ia.modo != "":
		ia.passo(delta)
	if not sleeping:
		_simular(delta)
		_gastar(delta)
		_atropelar(delta)
		_vel_antes = linear_velocity
		_dormir_se_parado(delta)
	visual.passo(delta)
	for a: String in _assentos:
		_assentos[a].global_transform = transform_assento(a)


## Só viaturas gastam, e só pela distância rodada.
func _gastar(delta: float) -> void:
	if combustivel <= 0.0 or em_solo == 0 or not eh_viatura() or absf(velocidade_longa) < 0.2: # parada ela ainda treme
		return
	var antes := combustivel
	combustivel = maxf(0.0, combustivel - absf(velocidade_longa) * delta / AUTONOMIA)
	if antes > RESERVA and combustivel <= RESERVA:
		_avisar_reserva()


func na_reserva() -> bool:
	return combustivel <= RESERVA


func _avisar_reserva() -> void:
	if _assentos.values().has(Jogo.jogador):
		Interface.notificar("Viatura na reserva. Dá para abastecer no %s." % Dados.lugar("posto").nome)


func _ler_jogador(delta: float) -> void:
	angulo_ia = INF
	if not Jogo.controle_livre():
		gas = 0.0
		freio = 0.0 if velocidade_kmh() > 5.0 else 1.0
		direcao = move_toward(direcao, 0.0, delta * 3.0)
		return
	var alvo := Input.get_axis("mover_esquerda", "mover_direita")
	# Volante responde rápido devagar e com mais calma em velocidade.
	var ritmo := 4.5 if signf(alvo) != signf(direcao) or alvo == 0.0 else lerpf(3.2, 1.7, clampf(velocidade_kmh() / 110.0, 0.0, 1.0))
	direcao = move_toward(direcao, alvo, delta * ritmo)
	var para_frente := Input.get_action_strength("mover_frente")
	var para_tras := Input.get_action_strength("mover_tras")
	if para_tras > 0.0 and velocidade_longa < 0.8:
		re = true
	elif para_frente > 0.0 and velocidade_longa > -0.8:
		re = false
	gas = para_tras if re else para_frente
	freio = para_frente if re else para_tras
	freio_mao = Input.is_action_pressed("pular")
	if gas > 0.0 or freio > 0.0 or alvo != 0.0:
		acordar()
	if Input.is_action_just_pressed("farol"):
		ligar_farol(not farol)
	if Input.is_action_just_pressed("buzina"):
		buzinar()


func _simular(delta: float) -> void:
	var espaco := get_world_3d().direct_space_state
	var base := global_basis
	var cima := base.y
	var origem := global_position
	var cm := origem + base * center_of_mass
	var vel := linear_velocity
	var giro := angular_velocity
	velocidade_longa = -vel.dot(base.z)
	var va := absf(velocidade_longa)
	var raio_roda := float(dados.raio)
	# Ângulo máximo: o que os pneus seguram nesta velocidade, com pequena sobra para derrapar.
	var maximo := minf(0.62, atan(float(dados.entre_eixos) * 9.5 / maxf(va * va, 1.0)) + 0.035)
	if freio_mao:
		maximo = minf(0.62, maximo + 0.15)
	var alvo := clampf(angulo_ia, -maximo, maximo) if angulo_ia != INF else direcao * maximo
	angulo_rodas = move_toward(angulo_rodas, alvo, delta * 2.6)
	var mr := mass / 4.0
	var motor := _forca_motor(va)
	var freada := freio * 9.0
	if gas < 0.05 and freio < 0.05:
		freada = 0.7 if va > 0.4 else 2.0
	em_solo = 0
	for r in rodas:
		var cubo: Vector3 = origem + base * (r.pos as Vector3)
		_raio_q.from = cubo + cima * ALCANCE
		_raio_q.to = cubo - cima * (raio_roda + 0.16)
		var h := espaco.intersect_ray(_raio_q)
		if h.is_empty():
			r.comp = move_toward(r.comp, -0.06, delta * 1.5)
			r.solo = false
			continue
		em_solo += 1
		r.solo = true
		var n: Vector3 = h.normal
		var p: Vector3 = h.position
		var comp := COMPRESSAO + ALCANCE + raio_roda - _raio_q.from.distance_to(p)
		r.comp = clampf(move_toward(r.comp, comp, delta * 3.0), -0.06, 0.24)
		var vp := vel + giro.cross(p - cm)
		var carga := clampf((r.comp * RIGIDEZ - vp.dot(n) * AMORTECIMENTO) * mr, 0.0, mr * 40.0)
		apply_force(n * carga, p - origem)
		var f := -base.z
		if r.frente:
			f = f.rotated(cima, -angulo_rodas)
		f = (f - n * f.dot(n)).normalized()
		var lado := f.cross(n)
		var vl := vp.dot(f)
		var vs := vp.dot(lado)
		# Longitudinal: motor e freio (o freio nunca inverte o movimento).
		var fx := motor * (0.35 if r.frente else 0.65) / 2.0
		var trava := freada * (1.25 if r.frente else 0.75)
		if freio_mao and not r.frente:
			trava = maxf(trava, 7.5)
		fx -= clampf(vl * 0.45 / delta, -trava, trava) * mr
		var fy := -vs * mr * 0.42 / delta
		var limite := 1.12 * maxf(carga, mr * 2.0)
		var limite_y := limite
		if not r.frente:
			limite_y *= 0.42 if freio_mao and va > 3.0 else 1.06
		r.escorrega = absf(vs) if absf(fy) > limite_y else 0.0
		fy = clampf(fy, -limite_y, limite_y)
		fx = clampf(fx, -limite, limite)
		var soma := sqrt(fx * fx + fy * fy)
		if soma > limite:
			fx *= limite / soma
			fy *= limite / soma
		# Aplicar mais perto do centro de massa contém a rolagem sem tirar o balanço.
		var alto := p + cima * (cm - p).dot(cima) * (1.0 if eh_moto() else 0.55)
		apply_force(f * fx + lado * fy, alto - origem)
		r.giro += vl / raio_roda * delta
	apply_central_force(-vel * vel.length() * mass * 0.00035)
	if em_solo >= 2:
		apply_torque(-cima * giro.dot(cima) * mass * 0.35)
	if eh_moto():
		# Moto fica em pé pelo equilíbrio do piloto; a inclinação da curva é só visual.
		apply_torque((cima.cross(Vector3.UP) * 60.0 - (giro - cima * giro.dot(cima)) * 9.0) * mass * 0.25)
		var inclina := clampf(atan(velocidade_longa * giro.dot(cima) / GRAVIDADE), -0.75, 0.75)
		if motorista == null and not tem_condutor:
			inclina = 0.14 # no descanso lateral
		_inclinacao = lerpf(_inclinacao, inclina, 1.0 - exp(-7.0 * delta))
		if not tombada:
			visual.inclinar(_inclinacao)
	if cima.y < 0.35 and vel.length() < 1.5:
		_capotado_ha += delta
		if _capotado_ha > 2.5:
			_capotado_ha = 0.0
			var olhar := Vector3(-base.z.x, 0, -base.z.z)
			if olhar.length() < 0.1:
				olhar = Vector3.FORWARD
			teleportar(Transform3D(Basis.looking_at(olhar.normalized()), Vector3(origem.x, maxf(0.0, origem.y - altura) + 0.25, origem.z)))
	else:
		_capotado_ha = 0.0


func _forca_motor(va: float) -> float:
	if gas <= 0.01 or dano >= 100.0 or tombada or (motorista == null and not tem_condutor):
		return 0.0
	var a := float(dados.acel)
	var vmax := 8.0 if re else float(dados.vmax) / 3.6
	# Força cheia até ~35 km/h, depois potência constante; some perto da máxima.
	var forca := minf(a, a * 9.7 / maxf(va, 1.0)) * clampf((vmax - va) / 2.0, 0.0, 1.0)
	forca += minf(va * va * 0.00035, 1.0) # compensa o arrasto do ar
	if dano > 60.0:
		forca *= lerpf(1.0, 0.45, (dano - 60.0) / 40.0)
	return forca * gas * mass * (-0.75 if re else 1.0)


func _dormir_se_parado(delta: float) -> void:
	var quieto := linear_velocity.length_squared() < 0.004 and angular_velocity.length_squared() < 0.004 and gas < 0.01 and em_solo == 4
	if quieto and (ia == null or ia.modo == ""):
		_parado_ha += delta
		if _parado_ha > 0.6:
			sleeping = true
	else:
		_parado_ha = 0.0


func _limpar_ocupantes() -> void:
	for a: String in _assentos.keys():
		if not is_instance_valid(_assentos[a]):
			_assentos.erase(a)
	ocupantes = _assentos.values()
	if not is_instance_valid(motorista):
		motorista = null
		freio_mao = true
		gas = 0.0


## Pessoas não travam o carro (ele tem muito mais massa): quem é atingido leva dano e o carro perde um pouco de embalo.
func _atropelar(delta: float) -> void:
	for id: int in _atropelados.keys():
		_atropelados[id] -= delta
		if _atropelados[id] <= 0.0:
			_atropelados.erase(id)
	var v := linear_velocity
	if v.length_squared() < 5.0:
		return
	var inversa := global_transform.affine_inverse()
	for p: Node3D in Veiculos.pessoas_a_pe():
		if not is_instance_valid(p) or _atropelados.has(p.get_instance_id()) or p.global_position.distance_squared_to(global_position) > 16.0:
			continue
		var l := inversa * p.global_position
		if absf(l.x) > largura / 2.0 + 0.28 or absf(l.z) > comprimento / 2.0 + 0.4 or l.y > altura or l.y < -1.5:
			continue
		# Só conta quem está no caminho, não quem encosta na lateral.
		if v.normalized().dot((p.global_position - global_position).normalized()) < 0.35:
			continue
		_atropelados[p.get_instance_id()] = 1.5
		var kmh := velocidade_kmh()
		linear_velocity *= 0.86
		if p.has_method("levar_dano"):
			p.levar_dano(maxf(4.0, (kmh - 8.0) * 1.3), "atropelamento", motorista if motorista else self)
		Audio.tocar("batida", p.global_position, -8.0)
		Eventos.colisao_veiculo.emit(self, p, kmh)


## Força da colisão = km/h perdidos no choque.
func _ao_bater(com: Node) -> void:
	acordar()
	var perdeu := (linear_velocity - _vel_antes).length() * 3.6
	if perdeu < 5.0:
		return
	_vel_antes = linear_velocity
	if perdeu > 13.0:
		definir_dano(dano + (perdeu - 13.0) * 0.75)
	Audio.tocar("batida", global_position + Vector3.UP * 0.6, clampf((perdeu - 30.0) * 0.4, -10.0, 4.0))
	if perdeu > 34.0:
		for q: Variant in _assentos.values():
			if is_instance_valid(q) and q.has_method("levar_dano"):
				q.levar_dano((perdeu - 34.0) * 0.55, "colisao", com if com.is_in_group("veiculo") else self)
	if ia:
		ia.bateu(com, perdeu)
	Eventos.colisao_veiculo.emit(self, com, perdeu)
