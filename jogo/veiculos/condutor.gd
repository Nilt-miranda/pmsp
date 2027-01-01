extends Node
## Motorista automático de um veículo: segue pontos pelas faixas, respeita cruzamento, pedestre e quem vai à frente,
## contorna carro parado, abre passagem para sirene, encosta, foge e acompanha outro veículo.
## Só escreve os comandos do veículo (gas, freio, angulo_ia...); quem move é a física.

const NENHUM := Vector2i(-1, -1)

## "" (desligado), "rota", "circular", "encostar", "fuga", "seguir"
var modo := "": set = _mudar_modo
var v: RigidBody3D
## True quando está parado por causa de cruzamento, fila ou pedestre.
var esperando := false
var travado_ha := 0.0
## Há quantos segundos quer andar e não sai do lugar.
var parado_ha := 0.0
## Precisa dar ré para sair de trás de algo e não cabe: quem está colado atrás recua para abrir espaço.
var quer_re := false
var _res_seguidas := 0 ## quantas vezes deu ré na mesma saída
## True só quando espera o semáforo ou a vez no cruzamento: fila assim anda sozinha.
var espera_a_vez := false

var _pontos := PackedVector3Array()
var _limites := PackedFloat32Array()
var _cruz: Array[Dictionary] = [] ## {"no", "ini", "fim", "de", "para"}
var _i := 0
var _fim_i := -1 ## índice onde parar (-1 = segue)
var _vel := 11.0
var _urgente := false
var _encosta_no_fim := false
var _desviar := true
var _ignora_sinal := false
var _no := NENHUM ## próximo nó a emendar quando circula
var _rumo := 0
var _lateral := 0.0
var _lateral_alvo := 0.0
var _desvio_ate := 0.0
var _vel_alvo := 0.0
var _reservado := NENHUM
var _alvo: Node3D
var _distancia := 9.0
var _bloqueado_ha := 0.0
var _re_por := 0.0
var _espera := 0.0
var _tentativas := 0
var _longe_ha := 0.0
var _perto_ha := 0.0
var _tempo_fuga := 0.0
var _relogio := 0.0
var _tique := randi() % 6
var _parado_na_ordem := 0.0
var _saindo_de_tras := 0.0 ## segundos que restam da manobra de sair de trás de algo parado
var _rente := false ## passando ao lado de quem está estacionado, sem sair da mão
var _buzina_em := 0.0
var _encurralado_ha := 0.0


func _mudar_modo(m: String) -> void:
	if modo == m:
		return
	modo = m
	if m == "":
		_soltar_cruzamento()
		esperando = false
		espera_a_vez = false
		travado_ha = 0.0
		parado_ha = 0.0
		if v:
			v.angulo_ia = INF


func _exit_tree() -> void:
	_soltar_cruzamento()


func _soltar_cruzamento() -> void:
	if _reservado != NENHUM:
		Veiculos.transito.sair_do_cruzamento(_reservado, v)
		_reservado = NENHUM


# --- Ordens ----------------------------------------------------------------------------------

func _comecar(novo: String, pontos: PackedVector3Array, vel_kmh: float) -> void:
	_soltar_cruzamento()
	modo = novo
	_pontos = pontos
	_no = NENHUM
	_i = 0
	_fim_i = -1
	_vel = vel_kmh / 3.6
	_urgente = false
	_encosta_no_fim = false
	_desviar = true
	_ignora_sinal = false
	_lateral = 0.0
	_lateral_alvo = 0.0
	_rente = false
	_bloqueado_ha = 0.0
	_re_por = 0.0
	_tentativas = 0
	_espera = 0.0
	v.re = false
	v.freio_mao = false
	v.pisca_alerta = false
	_preparar()


func seguir(pontos: PackedVector3Array, vel_kmh: float, opcoes: Dictionary) -> void:
	_comecar("rota", pontos, vel_kmh)
	_urgente = opcoes.get("urgente", false)
	_encosta_no_fim = opcoes.get("encostar", false)
	_desviar = opcoes.get("desviar", true)
	_ignora_sinal = opcoes.get("ignorar_semaforo", false)
	_fim_i = _pontos.size() - 1
	_preparar()


func circular(vel_kmh: float) -> void:
	var malha := Veiculos.malha
	var l := malha.localizar(v.global_position, v.frente())
	var d: Vector3 = malha.RUMOS[l.rumo]
	var falta: float = (malha.centro(l.para) - l.ponto).dot(d)
	var p := PackedVector3Array([Vector3(v.global_position.x, 0, v.global_position.z)])
	_comecar("circular", malha.ligar(p, PackedVector3Array([l.ponto + d * clampf(falta - 14.0, 0.0, 9.0)])), vel_kmh)
	_no = l.para
	_rumo = l.rumo
	_emendar_adiante()


func fugir(alvo: Node3D) -> void:
	_alvo = alvo
	circular(98.0 if v.eh_moto() else 90.0)
	modo = "fuga"
	_urgente = true
	_ignora_sinal = true
	_longe_ha = 0.0
	_perto_ha = 0.0
	_encurralado_ha = 0.0
	_tempo_fuga = 0.0
	_preparar()


func acompanhar(alvo: Node3D, distancia: float) -> void:
	var s: Vector3 = v.frente() if Veiculos.na_rua(v.global_position) else Vector3.ZERO
	var p := PackedVector3Array([v.global_position * Vector3(1, 0, 1), alvo.global_position * Vector3(1, 0, 1)])
	if p[0].distance_to(p[1]) > 25.0:
		p = Veiculos.rota(p[0], p[1], s)
	_comecar("seguir", Veiculos.malha.ligar(PackedVector3Array(), p), 60.0)
	_alvo = alvo
	_distancia = distancia
	_ignora_sinal = true


## Para na guia assim que der, fora do cruzamento.
func encostar() -> void:
	if modo == "encostar":
		return
	# Parado no trânsito: fica onde está. Procurar a guia agora só arrastaria o carro para longe de quem mandou parar.
	if v.velocidade_kmh() < 4.0:
		_terminar_encostar()
		return
	if modo == "" or _no == NENHUM:
		circular(30.0)
	modo = "encostar"
	_urgente = false
	_espera = 0.0
	_lateral_alvo = _ate_a_guia()
	var vel: float = absf(v.velocidade_longa)
	var precisa := vel * vel / 5.0 + 9.0
	for vez in 4:
		if _no != NENHUM and _comprimento_ate(_pontos.size() - 1) < precisa + 45.0:
			_emendar_adiante()
	_fim_i = _indice_em(precisa)
	for c in _cruz:
		if _fim_i >= int(c.ini) - 1 and _fim_i <= int(c.fim) + 4 and _i <= int(c.fim):
			_fim_i = mini(int(c.fim) + 5, _pontos.size() - 1)
	_vel = minf(_vel, 11.0)


func _terminar_encostar() -> void:
	modo = ""
	v.parar_ia()
	v.freio_mao = true
	v.pisca_alerta = true
	v.encostou.emit()


# --- Rota ------------------------------------------------------------------------------------

func _emendar_adiante() -> void:
	var malha := Veiculos.malha
	var saidas := malha.saidas(_no, _rumo)
	if saidas.is_empty():
		_no = NENHUM
		return
	var s: int = saidas.pick_random()
	if modo == "fuga" and is_instance_valid(_alvo):
		var melhor := -INF
		for op in saidas:
			var nota := malha.centro(malha.vizinho(_no, op)).distance_to(_alvo.global_position) + randf() * 70.0
			if nota > melhor:
				melhor = nota
				s = op
	elif saidas.has(_rumo) and randf() < 0.35:
		s = _rumo
	_pontos = malha.emendar(_pontos, malha.passar(_no, _rumo, s), _rumo)
	_no = malha.vizinho(_no, s)
	_rumo = s
	_preparar()


## Limite de velocidade por curvatura e lista de cruzamentos do caminho.
func _preparar() -> void:
	# Descarta o que já ficou bem para trás.
	if _i > 30:
		var corte := _i - 10
		_pontos = _pontos.slice(corte)
		_i -= corte
		if _fim_i >= 0:
			_fim_i -= corte
	var malha := Veiculos.malha
	var n := _pontos.size()
	_limites.resize(n)
	var ay := 7.0 if modo == "fuga" else (5.0 if _urgente else 2.8)
	for k in n:
		_limites[k] = 60.0
		if k > 0 and k < n - 1:
			var a := _pontos[k] - _pontos[k - 1]
			var b := _pontos[k + 1] - _pontos[k]
			var ang := absf(a.signed_angle_to(b, Vector3.UP))
			if ang > 0.02:
				_limites[k] = maxf(2.2, sqrt(ay * (a.length() + b.length()) * 0.5 / ang))
	_cruz.clear()
	var atual := {}
	for k in n:
		var p := _pontos[k]
		var dentro := NENHUM
		for ix in malha.xs.size():
			if absf(p.x - malha.xs[ix]) > malha.largura_ns[ix] / 2.0 + 5.0:
				continue
			for iz in malha.zs.size():
				if absf(p.z - malha.zs[iz]) <= malha.largura_lo[iz] / 2.0 + 5.0:
					dentro = Vector2i(ix, iz)
			break
		if not atual.is_empty() and atual.no != dentro:
			atual.fim = k
			atual.para = malha.rumo_de(p - _pontos[k - 1])
			atual = {}
		if atual.is_empty() and dentro != NENHUM:
			atual = {"no": dentro, "ini": k, "fim": n - 1, "de": malha.rumo_de(p - _pontos[k - 1] if k > 0 else v.frente()), "para": 0}
			atual.para = atual.de
			_cruz.append(atual)
	# O caminho ainda acaba dentro da esquina: a saída é para onde aponta o último trecho, não "reto".
	if not atual.is_empty() and n - 1 > int(atual.ini):
		atual.para = malha.rumo_de(_pontos[n - 1] - _pontos[n - 2])


func _comprimento_ate(k: int) -> float:
	var s := 0.0
	for j in range(_i, mini(k, _pontos.size() - 1)):
		s += _pontos[j].distance_to(_pontos[j + 1])
	return s


func _indice_em(metros: float) -> int:
	var s := 0.0
	for j in range(_i, _pontos.size() - 1):
		s += _pontos[j].distance_to(_pontos[j + 1])
		if s >= metros:
			return j + 1
	return _pontos.size() - 1


## Quanto deslocar para a direita da faixa até ficar junto à guia.
func _ate_a_guia() -> float:
	var l := Veiculos.malha.localizar(v.global_position, v.frente())
	return maxf(0.0, Veiculos.malha.largura(l.de, l.rumo) / 4.0 - v.largura / 2.0 - 0.35)


func _direcao_em(k: int) -> Vector3:
	var a := clampi(k, 0, _pontos.size() - 2)
	var d := _pontos[a + 1] - _pontos[a]
	return d.normalized() if d.length_squared() > 0.0001 else v.frente()


# --- Passo a passo ---------------------------------------------------------------------------

func passo(delta: float) -> void:
	_relogio += delta
	_espera = maxf(0.0, _espera - delta)
	if _pontos.size() < 2:
		_chegar()
		return
	var pos: Vector3 = v.global_position
	pos.y = 0.0
	for tentativa in 4:
		if _i < _pontos.size() - 1 and pos.distance_squared_to(_pontos[_i + 1]) <= pos.distance_squared_to(_pontos[_i]) + 0.01:
			_i += 1
		else:
			break
	# De ré o ponto do caminho volta junto: parado lá na frente, pareceria que o carro saiu da rota.
	while _re_por > 0.0 and _i > 0 and pos.distance_squared_to(_pontos[_i - 1]) < pos.distance_squared_to(_pontos[_i]):
		_i -= 1
	_tique += 1
	if _tique % 6 == 0:
		_perceber(delta * 6.0)
		if modo == "":
			return
	var vel: float = v.velocidade_longa
	if _re_por > 0.0:
		_re_por -= delta
		if _tique % 6 == 0 and not _livre_atras(1.8):
			_re_por = 0.0
		v.re = true
		v.gas = 0.45 if vel > -1.8 else 0.0
		v.freio = 0.0
		v.angulo_ia = -_angulo_para(pos, vel) * 0.8
		if _re_por <= 0.0:
			v.re = false
		return
	# Um condutor de verdade não muda de faixa de supetão.
	_lateral = move_toward(_lateral, _lateral_alvo, delta * (clampf(absf(vel) * 0.32, 0.0, 3.5) if _saindo_de_tras <= 0.0 else 4.0))
	v.angulo_ia = _angulo_para(pos, vel)
	v.re = false
	var erro := _vel_alvo - vel
	if _vel_alvo < 0.3:
		v.gas = 0.0
		v.freio = 1.0 if vel < 1.0 else clampf(-erro * 0.3, 0.15, 1.0)
	elif erro > 0.0:
		v.gas = clampf(erro * 0.7, 0.0, 1.0 if _urgente else 0.55)
		v.freio = 0.0
	else:
		v.gas = 0.0
		v.freio = clampf((-erro - 0.4) * 0.35, 0.0, 1.0)
	v.freio_mao = false


## Perseguição de ponto a partir do eixo traseiro.
func _angulo_para(pos: Vector3, vel: float) -> float:
	var ee := float(v.dados.entre_eixos)
	var eixo: Vector3 = pos - v.frente() * ee * 0.5
	var adiante := clampf(absf(vel) * 0.55 + 3.6, 4.2, 15.0)
	if _saindo_de_tras > 0.0 and absf(vel) < 3.0:
		adiante = 3.0 # saindo de trás de alguém, esterça quase tudo
	var k := _i
	while k < _pontos.size() - 1 and _pontos[k].distance_to(eixo) < adiante:
		k += 1
	var alvo := _pontos[k]
	var d := _direcao_em(k)
	var falta := adiante - alvo.distance_to(eixo)
	if falta > 0.0: # passou do último ponto: prolonga a reta
		alvo += d * falta
	var desloca := _lateral
	if v.ficha.get("sinais", []).has("ziguezague"):
		desloca += sin(_relogio * 1.5) * 0.8
	alvo += Vector3(-d.z, 0, d.x) * desloca
	var l: Vector3 = v.global_basis.inverse() * (alvo - eixo)
	return atan(2.0 * ee * sin(atan2(l.x, -l.z)) / maxf(l.length(), 2.0))


func _perceber(delta: float) -> void:
	var pos: Vector3 = v.global_position * Vector3(1, 0, 1)
	var vel: float = absf(v.velocidade_longa)
	if (modo == "circular" or modo == "fuga") and _no != NENHUM and _comprimento_ate(_pontos.size() - 1) < (110.0 if modo == "fuga" else 45.0):
		_emendar_adiante()
	if modo == "seguir" and not _atualizar_seguir():
		return
	if modo == "fuga" and _conferir_fuga(delta):
		return
	# Empurrado para longe do caminho: planeja de novo.
	if pos.distance_to(_pontos[_i]) > 9.0 + absf(_lateral):
		_replanejar()
		if modo == "":
			return
	var alvo := _vel
	var livre := true
	quer_re = false
	espera_a_vez = false
	# Curvas e fim do caminho.
	var dec := 4.5 if _urgente else 2.8
	var s := 0.0
	var alcance := vel * vel / (2.0 * dec) + 12.0
	for k in range(_i, _pontos.size() - 1):
		alvo = minf(alvo, sqrt(_limites[k] * _limites[k] + 2.0 * dec * s))
		s += _pontos[k].distance_to(_pontos[k + 1])
		if s > alcance:
			break
	if _fim_i >= 0:
		var resta := _comprimento_ate(_fim_i)
		if _encosta_no_fim and resta < 24.0 and not _rente and _cruz_atual().is_empty() and not _guia_ocupada(resta):
			_lateral_alvo = _ate_a_guia()
		alvo = minf(alvo, sqrt(2.0 * dec * 0.7 * maxf(0.0, resta - 0.4)))
		if resta < 1.2 and vel < 0.35:
			_chegar()
			return
	# Durante a ré o plano de contornar não vence: senão volta reto e encosta no mesmo lugar.
	if _re_por > 0.0:
		_desvio_ate = maxf(_desvio_ate, _relogio + 3.0)
	elif _saindo_de_tras > 0.0:
		# Só termina quando saiu mesmo: dar por feito com o carro ainda atrás é empurrar quem está na frente.
		var falta_sair := _lateral_alvo < -0.5 and _lateral_real() - _lateral_alvo > 0.6
		_saindo_de_tras = maxf(1.0 if falta_sair else 0.0, _saindo_de_tras - delta)
	_olhar_estacionados(vel)
	var o := _obstaculo(_lateral_alvo if _rente else _lateral, minf(8.0 + vel * 2.4, 48.0))
	var real := _lateral_real() if _saindo_de_tras > 0.0 else _lateral
	if _rente:
		alvo = minf(alvo, _vel_rente())
	elif real - _lateral_alvo > 0.35:
		# Vira devagar olhando a faixa para onde vai; o que está à frente só conta se for encostar nele.
		alvo = minf(alvo, 2.1)
		o = _obstaculo(real, 12.0)
		if o.is_empty() or float(o.folga) > (1.6 if o.pessoa else 0.7):
			o = _obstaculo(_lateral_alvo, 12.0)
		elif _re_por <= 0.0:
			_recuar()
	else:
		_saindo_de_tras = 0.0
		_res_seguidas = 0
		if _lateral_alvo < -0.5 and not _urgente and modo != "fuga" and not _direita_livre(3.0):
			alvo = minf(alvo, 2.1) # passa devagar ao lado de quem está parado
	# Cruzamento.
	var c := _proximo_cruzamento()
	if _reservado != NENHUM and (c.is_empty() or c.no != _reservado):
		_soltar_cruzamento()
	if not c.is_empty():
		# Passar um pouco do ponto de parada (moto freia curta) não é estar dentro: sem a vez, ainda espera ali.
		var dentro: bool = _i > int(c.ini) or (_i == int(c.ini) and _reservado == c.no)
		var ate: float = 0.0 if dentro else _comprimento_ate(c.ini) - v.comprimento / 2.0
		if _urgente and ate < 30.0:
			alvo = minf(alvo, (15.0 if modo == "fuga" else 9.5) + maxf(0.0, ate) * 0.45)
		# Fila parada antes da linha: a vez é do primeiro. Quem está atrás e segura a vez tranca a esquina.
		var na_fila: bool = not o.is_empty() and not o.pessoa and float(o.vel) < 1.5 and float(o.folga) < ate
		if na_fila and not dentro and not _urgente:
			_soltar_cruzamento()
		elif ate < vel * vel / (2.0 * dec) + 9.0:
			var pode := dentro or _urgente or _ignora_sinal or _sinal_aberto(c, maxf(ate, 0.0), vel)
			if not pode:
				espera_a_vez = true
			if pode and Veiculos.transito.pedir_cruzamento(c.no, v, c.de, c.para, dentro or _urgente):
				_reservado = c.no
			else:
				alvo = minf(alvo, 0.0 if ate < 0.6 else sqrt(2.0 * dec * maxf(0.0, ate - 0.3)))
				livre = false
	if _re_por <= 0.0 and absf(vel) < 0.3 and modo in ["circular", "rota"] and _pediram_espaco():
		_recuar() # sem espaço também: passa o pedido para quem vem depois
	# Quem está no caminho.
	if o.is_empty():
		_bloqueado_ha = 0.0
	else:
		var folga: float = o.folga - (2.2 if o.pessoa else 1.6)
		# Atrás de quem não vai sair, para longe o bastante para conseguir virar.
		if _desviar and modo in ["circular", "rota"] and _saindo_de_tras <= 0.0 and _largado(o) \
				and (_fim_i < 0 or _comprimento_ate(_fim_i) > float(o.folga) + 8.0):
			folga -= 3.4
		# Atrás de quem está manobrando para sair: deixa espaço para a ré dele.
		if not o.pessoa and o.no.ia != null and o.no.ia._saindo_de_tras > 0.0:
			folga -= 8.0
		var livre_ate := sqrt(2.0 * (6.0 if _urgente else 3.4) * maxf(0.0, folga)) + float(o.vel) * 0.95
		if not o.pessoa and not _urgente and not _largado(o):
			# Se o da frente frear, tem que dar para frear também: meio segundo de distância mais o espaço da freada dele.
			livre_ate = minf(livre_ate, sqrt(6.8 * maxf(0.0, folga - vel * 0.5) + pow(float(o.vel) * 0.95, 2.0)))
		if folga < 0.4 and float(o.vel) < 1.0:
			livre_ate = 0.0
		if livre_ate < alvo:
			alvo = livre_ate
			livre = false
			_tentar_desvio(o, delta)
			if _fim_i >= 0 and _comprimento_ate(_fim_i) < 14.0 and vel < 0.4 and _bloqueado_ha > 1.5:
				_chegar()
				return
	if not _rente and _lateral_alvo < 0.0 and _relogio > _desvio_ate and _obstaculo(0.0, 13.0).is_empty() and _direita_livre():
		_lateral_alvo = 0.0
	if modo == "circular":
		alvo = _ceder_a_sirene(alvo)
	if _espera > 0.0:
		alvo = 0.0
		livre = false
	_vel_alvo = maxf(0.0, alvo)
	esperando = not livre and _vel_alvo < 1.0
	if vel > 1.5 or espera_a_vez:
		parado_ha = 0.0
	elif vel < 0.6:
		parado_ha += delta
	# Mandaram encostar e a fila não deixa: vale parar aqui mesmo.
	if modo == "encostar" and vel < 0.4:
		_parado_na_ordem += delta
		if _parado_na_ordem > 1.5:
			_terminar_encostar()
			return
	else:
		_parado_na_ordem = 0.0
	if modo == "circular" and parado_ha > 9.0 and _relogio > _buzina_em and randf() < 0.3:
		_buzina_em = _relogio + randf_range(12.0, 30.0)
		v.buzinar()
	# Preso em alguma coisa que não era para travar.
	if _vel_alvo > 1.2 and vel < 0.35:
		travado_ha += delta
		if travado_ha > 2.0:
			travado_ha = 0.0
			_tentativas += 1
			_re_por = 1.5
	elif vel > 1.5:
		travado_ha = 0.0
		_tentativas = 0


## Tem carro largado na guia entre aqui e o fim: encostar agora poria o carro atrás dele, sem espaço para sair.
func _guia_ocupada(resta: float) -> bool:
	var o := _obstaculo(_ate_a_guia(), resta + 1.0)
	return not o.is_empty() and not o.pessoa and _largado(o)


## Carro estacionado na guia que sobra um pouco na faixa: abre de longe o bastante para passar, sem cruzar o eixo da rua.
## Não é o _obstaculo(): aqui interessa o estacionado mesmo com outro carro andando no meio.
func _olhar_estacionados(vel: float) -> void:
	var desvio := 0.0
	if _desviar and _saindo_de_tras <= 0.0 and modo != "encostar" and _cruz_atual().is_empty():
		var d := _direcao_em(_i)
		var lado := Vector3(-d.z, 0, d.x)
		var l := Veiculos.malha.localizar(v.global_position, v.frente())
		var ate_o_eixo: float = Veiculos.malha.largura(l.de, l.rumo) / 4.0 - v.largura / 2.0 - 0.05
		for o: Node3D in Veiculos.lista():
			if o == v or (o.ia != null and o.ia.modo != "") or o.linear_velocity.length_squared() > 0.3 or absf(o.global_position.y - v.global_position.y) > 3.0:
				continue
			var paralelo: bool = absf(o.frente().dot(d)) > 0.7
			var longe: float = (o.global_position - v.global_position).dot(d)
			if longe > 14.0 + vel * 2.0 or longe < -((o.comprimento if paralelo else o.largura) + v.comprimento) / 2.0 - 0.5:
				continue
			var fora: float = (o.global_position - _pontos[_i]).dot(lado)
			var precisa: float = fora - (o.largura if paralelo else o.comprimento) / 2.0 - v.largura / 2.0 - 0.5
			if fora > 0.5 and precisa < 0.0 and precisa > -ate_o_eixo:
				desvio = minf(desvio, precisa)
	if desvio < 0.0 and (_rente or _lateral_alvo > desvio):
		_lateral_alvo = desvio
		_rente = true
	elif desvio == 0.0 and _rente:
		_lateral_alvo = 0.0
		_rente = false


## Ao lado do estacionado, sem pressa; se ainda não abriu o suficiente, só até onde não encosta nele.
func _vel_rente() -> float:
	var real := _lateral_real()
	var limite := 7.5 if not _urgente else 14.0
	if real - _lateral_alvo < 0.25:
		return limite if not _direita_livre(8.0) else INF
	var p := _obstaculo(real, 16.0)
	if p.is_empty() or p.pessoa or not _largado(p):
		return limite
	if float(p.folga) < 0.8 and absf(v.velocidade_longa) < 0.4 and _re_por <= 0.0:
		_recuar()
	return minf(limite, sqrt(6.8 * maxf(0.0, float(p.folga) - 0.6)))


## Pessoa quieta ou veículo sem ninguém conduzindo: não adianta esperar.
func _largado(o: Dictionary) -> bool:
	if o.pessoa:
		return not (o.no is CharacterBody3D) or (o.no.velocity as Vector3).length_squared() < 0.1
	return float(o.vel) < 0.5 and (o.no.ia == null or o.no.ia.modo == "")


## Deslocamento para passar pela esquerda do obstáculo, com folga maior para gente.
func _passar_por(o: Dictionary) -> float:
	var meia: float = 1.0 if o.pessoa else o.no.largura / 2.0 + 0.65
	return float(o.lado) - v.largura / 2.0 - meia


## Dá ré para ganhar espaço de manobra, o quanto a rua atrás deixar.
func _recuar() -> void:
	# Desvio largo (carro largado e alguém em pé ao lado) precisa de mais pista para virar.
	# Quem já foi e voltou duas vezes sem conseguir, também.
	if (_lateral_real() - _lateral_alvo > 2.0 or _res_seguidas >= 2) and _livre_atras(9.0):
		_re_por = 5.5
	elif _livre_atras(7.0):
		_re_por = 3.2
	elif _livre_atras(3.0):
		_re_por = 1.7
	quer_re = _re_por <= 0.0
	if not quer_re:
		_res_seguidas += 1


## Alguém colado na frente precisa dar ré? Olha pela frente do carro, não pela faixa: na fila, quem também está
## saindo já mira o lado e não veria.
func _pediram_espaco() -> bool:
	for o: Node3D in Veiculos.lista():
		if o == v or o.ia == null or not o.ia.quer_re:
			continue
		var l := v.to_local(o.global_position)
		if l.z < 0.0 and -l.z < (o.comprimento + v.comprimento) / 2.0 + 4.0 and absf(l.x) < (o.largura + v.largura) / 2.0 + 0.3 and absf(l.y) < 3.0 and o.frente().dot(v.frente()) > 0.5:
			return true
	return false


## Quanto o veículo está de fato deslocado do eixo da faixa.
func _lateral_real() -> float:
	var d := _direcao_em(_i)
	return (v.global_position - _pontos[_i]).dot(Vector3(-d.z, 0, d.x))


## Nada ao lado direito: só volta para a faixa depois que a traseira passou pelo que contornou.
func _direita_livre(adiante: float = 0.8) -> bool:
	for o: Node3D in Veiculos.lista() + Veiculos.pessoas_a_pe():
		if o == v or not is_instance_valid(o):
			continue
		var l := v.to_local(o.global_position)
		var carro: bool = o.is_in_group("veiculo")
		var meio: float = o.comprimento / 2.0 if carro else 0.4
		var largo: float = o.largura / 2.0 if carro else 0.4
		if l.x > 0.0 and l.x - largo < v.largura / 2.0 + 2.2 and l.z - meio < v.comprimento / 2.0 + 0.8 \
				and -l.z - meio < v.comprimento / 2.0 + adiante and absf(l.y) < 3.0:
			return false
	return true


func _livre_atras(metros: float) -> bool:
	var limite: float = v.comprimento / 2.0 + metros
	for o: Node3D in Veiculos.lista() + Veiculos.pessoas_a_pe():
		if o == v or not is_instance_valid(o):
			continue
		var l := v.to_local(o.global_position)
		var carro: bool = o.is_in_group("veiculo")
		var meio: float = o.comprimento / 2.0 if carro else 0.4
		if carro and o.linear_velocity.length_squared() > 1.0:
			meio += 7.0 # vem chegando
		if l.z > 0.0 and l.z - meio < limite and absf(l.x) < v.largura / 2.0 + 1.0 and absf(l.y) < 3.0:
			return false
	return true


func preso_de_vez() -> bool:
	return _tentativas >= 4 or parado_ha > 14.0


func urgente() -> bool:
	return _urgente


func _cruz_atual() -> Dictionary:
	for c in _cruz:
		if _i >= int(c.ini) and _i < int(c.fim):
			return c
	return {}


func _proximo_cruzamento() -> Dictionary:
	for c in _cruz:
		if int(c.fim) > _i and (_fim_i < 0 or int(c.ini) < _fim_i):
			return c
	return {}


func _sinal_aberto(c: Dictionary, ate: float, vel: float) -> bool:
	if Mundo.sinal_aberto(c.no, int(c.de) % 2 == 1):
		return true
	# Fechou em cima: passa, porque não daria para parar antes da linha.
	return ate < vel * vel / 13.0 - 0.5


## O que estiver mais perto sobre o caminho deslocado `lateral`: {"folga", "vel", "no", "pessoa", "lado"} ou {}.
func _obstaculo(lateral: float, alcance: float) -> Dictionary:
	var pos: Vector3 = v.global_position
	var corpos: Array = [] # [ponto, distância lateral que atrapalha, nó, é pessoa]
	var r2 := (alcance + 6.0) * (alcance + 6.0)
	for o: Node3D in Veiculos.lista():
		if o == v or not is_instance_valid(o) or o.global_position.distance_squared_to(pos) > r2 or absf(o.global_position.y - pos.y) > 3.0:
			continue
		var meio: Vector3 = o.frente() * (float(o.comprimento) / 2.0 - 0.3)
		var l: float = v.largura / 2.0 + o.largura / 2.0 + 0.28
		corpos.append([o.global_position, l, o, false])
		corpos.append([o.global_position + meio, l, o, false])
		corpos.append([o.global_position - meio, l, o, false])
	for p: Node3D in Veiculos.pessoas_a_pe():
		if not is_instance_valid(p) or p.global_position.distance_squared_to(pos) > r2 or absf(p.global_position.y - pos.y) > 3.0:
			continue
		var vp: Vector3 = p.velocity if p is CharacterBody3D else Vector3.ZERO
		# De quem está quieto dá para passar mais perto do que de quem pode dar um passo.
		var l: float = v.largura / 2.0 + (0.35 if modo == "fuga" or (lateral < -0.5 and vp.length_squared() < 0.1) else 0.75)
		corpos.append([p.global_position, l, p, true])
		if vp.length_squared() > 0.3 and modo != "fuga":
			corpos.append([p.global_position + vp * 0.9, l, p, true])
	if corpos.is_empty():
		return {}
	var melhor := {}
	# Conta a partir do centro do veículo, não do ponto da rota.
	var s := -(pos - _pontos[_i]).dot(_direcao_em(_i))
	for k in range(_i, _pontos.size() - 1):
		var a := _pontos[k]
		var d := _pontos[k + 1] - a
		var c := d.length()
		if c < 0.01:
			continue
		d /= c
		var lado := Vector3(-d.z, 0, d.x)
		for b: Array in corpos:
			var rel: Vector3 = b[0] - a
			var ao_longo := rel.dot(d)
			if ao_longo < -0.2 or ao_longo > c + 0.2 or absf(rel.dot(lado) - lateral) > float(b[1]):
				continue
			var folga: float = s + ao_longo - v.comprimento / 2.0
			if folga < -v.comprimento * 0.45:
				continue
			if melhor.is_empty() or folga < float(melhor.folga):
				var vel_o: float = 0.0 if b[3] else maxf(0.0, (b[2].linear_velocity as Vector3).dot(d))
				melhor = {"folga": folga, "vel": vel_o, "no": b[2], "pessoa": b[3], "lado": rel.dot(lado)}
		s += c
		if s > alcance or not melhor.is_empty():
			break
	return melhor


## Carro parado na frente (acidente, abordagem, vaga dupla): passa pela esquerda se não vier ninguém.
func _tentar_desvio(o: Dictionary, delta: float) -> void:
	var outro: Node3D = o.no
	var andando: bool = o.pessoa and outro is CharacterBody3D and (outro.velocity as Vector3).length_squared() > 0.1
	if andando or (float(o.vel) > 1.5 and not _urgente):
		_bloqueado_ha = 0.0
		return
	_bloqueado_ha += delta
	if not _desviar or modo == "encostar":
		return
	# No desvio e cara a cara com alguém: recua e volta para a faixa.
	if _lateral < -1.0 and not o.pessoa and _bloqueado_ha > 2.0 and outro.frente().dot(v.frente()) < -0.5:
		_recuar()
		if _re_por > 0.0:
			_lateral_alvo = 0.0
			_saindo_de_tras = 0.0
			_bloqueado_ha = 0.0
		return
	# Fila que espera o sinal anda sozinha; fila atrás de carro largado na rua, não.
	var na_fila: bool = not o.pessoa and outro.ia != null and outro.ia.modo != "" and outro.ia.esperando
	var paciencia := 4.0 if o.pessoa else 2.5
	if _urgente:
		paciencia = 0.0
	elif na_fila:
		paciencia = 30.0 if outro.ia.espera_a_vez else 14.0
	# No meio do cruzamento só contorna o que está largado ali; com os outros, a vez resolve.
	if _bloqueado_ha < paciencia or float(o.folga) > 22.0 or (not _cruz_atual().is_empty() and (_bloqueado_ha < 6.0 or not _largado(o))):
		return
	var olhar := float(o.folga) + 26.0 + absf(v.velocidade_longa) * 1.5
	var desvio := _passar_por(o)
	var la := _obstaculo(desvio, olhar)
	# Alguém em pé ao lado do carro parado: passa por fora dos dois, se a rua deixar.
	if not la.is_empty() and _largado(la) and float(la.folga) < float(o.folga) + 9.0:
		desvio = minf(desvio, _passar_por(la))
		la = _obstaculo(desvio, olhar)
	var l := Veiculos.malha.localizar(v.global_position, v.frente())
	if desvio < -(Veiculos.malha.largura(l.de, l.rumo) * 0.75 - v.largura / 2.0 - 0.25):
		return
	if la.is_empty() or float(la.folga) > float(o.folga) + 16.0:
		_lateral_alvo = desvio
		_rente = false
		_desvio_ate = _relogio + 3.0
		_bloqueado_ha = 0.0
		if float(o.folga) < absf(desvio - _lateral) / 0.3 + 2.0:
			_saindo_de_tras = 9.0
			if float(o.folga) < 3.2 and absf(v.velocidade_longa) < 1.0:
				_recuar()


func _ceder_a_sirene(alvo: float) -> float:
	var cedendo := false
	for s: Node3D in Veiculos.sirenes():
		if s == v or not is_instance_valid(s) or s.parado():
			continue
		var rel: Vector3 = v.global_basis.inverse() * (s.global_position - v.global_position)
		var d := rel.length()
		if d > 48.0:
			continue
		var mesmo: float = s.frente().dot(v.frente())
		if rel.z > -3.0 and mesmo > 0.4 and absf(rel.x) < 9.0:
			cedendo = true
			if _cruz_atual().is_empty():
				alvo = minf(alvo, 0.0 if d < 22.0 and _lateral > _ate_a_guia() * 0.6 else 5.0)
		elif rel.z < 0.0 and mesmo < -0.4 and absf(rel.x) < 11.0:
			cedendo = true
			alvo = minf(alvo, 5.5)
	if cedendo and not _rente:
		_lateral_alvo = _ate_a_guia() * 0.85
	elif _lateral_alvo > 0.0:
		_lateral_alvo = 0.0
	return alvo


func _atualizar_seguir() -> bool:
	if not is_instance_valid(_alvo):
		_alvo = null
		v.parar_ia()
		return false
	var p := _alvo.global_position * Vector3(1, 0, 1)
	if _pontos[_pontos.size() - 1].distance_to(p) > 2.0:
		_pontos.append(p)
		_preparar()
	var d: float = v.global_position.distance_to(_alvo.global_position) - v.comprimento
	var va: float = _alvo.velocidade_kmh() / 3.6
	_urgente = va > 16.0 or _alvo.sirene
	_vel = clampf(va + (d - _distancia) * 0.55, 0.0, 27.0)
	return true


func _conferir_fuga(delta: float) -> bool:
	_tempo_fuga += delta
	var d := 999.0
	for quem: Node3D in [_alvo if is_instance_valid(_alvo) else null, Jogo.jogador]:
		if quem != null:
			d = minf(d, quem.global_position.distance_to(v.global_position))
	_longe_ha = _longe_ha + delta if d > 135.0 else 0.0
	_perto_ha = _perto_ha + delta if d < 15.0 and v.velocidade_kmh() < 9.0 else 0.0
	if _longe_ha > 7.0:
		circular(42.0)
		v.em_fuga = false
		v.fuga_encerrada.emit("escapou")
		return true
	var bateu_feio: bool = v.dano >= 78.0 and v.velocidade_kmh() < 30.0
	# Cansa: com a polícia colada por muito tempo, alguns desistem.
	_encurralado_ha = _encurralado_ha + delta if v.sem_saida() else 0.0
	var desiste := _perto_ha > 2.5 or (_encurralado_ha > 3.0 and d < 40.0) or (_tempo_fuga > 35.0 and d < 18.0 and randf() < 0.02 * delta)
	if bateu_feio or desiste or preso_de_vez():
		modo = ""
		v.parar_ia()
		v.entregar_se()
		v.fuga_encerrada.emit("desistiu" if desiste and not bateu_feio else "bateu")
		v.encostou.emit()
		return true
	return false


func _replanejar() -> void:
	match modo:
		"rota":
			var fim := _pontos[_pontos.size() - 1]
			var op := {"urgente": _urgente, "encostar": _encosta_no_fim, "desviar": _desviar, "ignorar_semaforo": _ignora_sinal}
			seguir(Veiculos.rota(v.global_position, fim, v.frente()), _vel * 3.6, op)
		"fuga":
			var t := _tempo_fuga
			fugir(_alvo)
			_tempo_fuga = t
		"seguir":
			acompanhar(_alvo, _distancia)
		"encostar":
			_terminar_encostar()
		_:
			circular(_vel * 3.6)


func _chegar() -> void:
	if modo == "encostar":
		_terminar_encostar()
		return
	modo = ""
	v.parar_ia()
	v.freio_mao = true
	v.chegou.emit()


## Aviso do veículo: bateu em algo.
func bateu(_com: Node, forca: float) -> void:
	if modo == "circular" and forca > 8.0:
		_espera = randf_range(5.0, 9.0)
		v.pisca_alerta = true
		get_tree().create_timer(_espera, false).timeout.connect(_desligar_alerta)


func _desligar_alerta() -> void:
	if is_instance_valid(v) and modo == "circular":
		v.pisca_alerta = false
