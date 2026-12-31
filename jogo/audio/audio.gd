extends Node
## Sons do jogo: tocadores reciclados, laços, motores, ambiente automático e volume por barramento.
## Sons sintetizados por fontes_3d/audio/sons.py. Ids e uso em audio/LISTA.md; id desconhecido é ignorado com aviso.

const PASTA := "res://audio/sons/"
const VOZES_3D := 24
const VOZES_2D := 10
## Barramento -> para onde ele vai. "Geral" é o Master.
const BARRAMENTOS := {"Efeitos": "Master", "Ambiente": "Master", "Radio": "Master", "Interface": "Efeitos"}
const RPM_REFERENCIA := 2000.0
const AMBIENTE_INTERIOR := {"bar": "ambiente_bar", "padaria": "ambiente_padaria", "academia": "ambiente_academia"}
const MUDO := -60.0
## Quem está dentro da viatura ouve a sirene mais baixa: ela toca por minutos e não pode cobrir rádio e fala.
const SIRENE_DENTRO := -14.0

var _sons := {}
var _apelidos := {}
var _streams := {} ## arquivo -> AudioStream
var _vozes_3d: Array[AudioStreamPlayer3D] = []
var _vozes_2d: Array[AudioStreamPlayer] = []
var _lacos := {} ## id -> tocador (2D ou 3D) iniciado por tocar()
var _anexados := {} ## id -> Array de tocadores presos a nós
var _ultima_variacao := {}
var _avisados := {}
var _ambientes := {} ## id -> AudioStreamPlayer
var _ambiente_desejado := {} ## id -> volume em dB
var _espera_ambiente := 0.0
var _estado_antes := Jogo.Estado.MENU
var _encerrado := false ## o programa está fechando: nada mais começa a tocar
var _espera_cachorro := 30.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for nome: String in BARRAMENTOS:
		_garantir_barramento(nome, BARRAMENTOS[nome])
	var d: Dictionary = Dados.ler("res://audio/dados/sons.json")
	_sons = d.get("sons", {})
	_apelidos = d.get("apelidos", {})
	for i in VOZES_3D:
		var v := AudioStreamPlayer3D.new()
		v.process_mode = Node.PROCESS_MODE_PAUSABLE
		add_child(v)
		_vozes_3d.append(v)
	for i in VOZES_2D:
		var v := AudioStreamPlayer.new()
		add_child(v)
		_vozes_2d.append(v)
	# Laço é do lugar onde começou: não atravessa porta, fim de turno nem fim de jogo.
	Eventos.interior_entrou.connect(func(_id: String) -> void: _parar_lacos())
	Eventos.interior_saiu.connect(func(_id: String) -> void: _parar_lacos())
	Eventos.servico_encerrado.connect(func(_r: Dictionary) -> void: _parar_lacos())


func _exit_tree() -> void:
	silenciar()


## Antes de fechar o jogo: `await Audio.encerrar()`. O motor de áudio só solta os recursos alguns quadros depois de parar.
func encerrar() -> void:
	_encerrado = true
	set_process(false)
	silenciar()
	for i in 4:
		await get_tree().process_frame
		OS.delay_msec(30)


func _garantir_barramento(nome: String, destino: String) -> void:
	var i := AudioServer.get_bus_index(nome)
	if i < 0:
		i = AudioServer.bus_count
		AudioServer.add_bus(i)
		AudioServer.set_bus_name(i, nome)
	AudioServer.set_bus_send(i, destino)


func existe(id: String) -> bool:
	return _sons.has(_apelidos.get(id, id))


## Som 2D ou 3D (se pos != null). Laço continua até parar(id).
func tocar(id: String, pos: Variant = null, volume_db: float = 0.0) -> void:
	if _encerrado:
		return
	id = _apelidos.get(id, id)
	var s := _ficha(id)
	if s.is_empty():
		return
	if s.get("laco", false):
		_tocar_laco(id, s, pos, volume_db)
		return
	var v: Node = _voz_livre(pos is Vector3)
	_preparar(v, id, s, volume_db)
	if pos is Vector3:
		v.global_position = pos
	v.set_meta("inicio", Time.get_ticks_msec())
	v.play()


## Passo conforme o chão: "asfalto", "piso" ou "grama".
func passo(chao: String, pos: Vector3, volume_db: float = 0.0) -> void:
	tocar("passo_" + chao, pos, volume_db)


## Som contínuo preso a um nó (motor, sirene), já tocando. Devolve o tocador para ajustar tom, parar e religar.
func anexar(id: String, no: Node3D) -> AudioStreamPlayer3D:
	if _encerrado:
		return null
	id = _apelidos.get(id, id)
	var s := _ficha(id)
	if s.is_empty() or not is_instance_valid(no):
		return null
	var v := AudioStreamPlayer3D.new()
	_preparar(v, id, s, 0.0)
	no.add_child(v)
	if v.is_inside_tree():
		v.play()
	else:
		v.autoplay = true
	var lista: Array = _anexados.get(id, []).filter(func(x: Variant) -> bool: return is_instance_valid(x))
	lista.append(v)
	_anexados[id] = lista
	if _eh_sirene(id):
		_cuidar_da_sirene(v)
	return v


## Ajusta um motor anexado. rpm real (800 a 6000); carga 0 a 1 (quanto o acelerador está pisado).
func rotacao(tocador: AudioStreamPlayer3D, rpm: float, carga: float = 0.5) -> void:
	if not is_instance_valid(tocador):
		return
	tocador.pitch_scale = clampf(rpm / RPM_REFERENCIA, 0.3, 3.8)
	var giro := clampf((rpm - 800.0) / 5000.0, 0.0, 1.0)
	tocador.volume_db = float(tocador.get_meta("db", 0.0)) + lerpf(-7.0, 1.0, giro) + clampf(carga, 0.0, 1.0) * 4.0
	var mistura := tocador.stream as AudioStreamSynchronized
	if mistura == null:
		return
	var alta := smoothstep(0.25, 0.9, giro) * lerpf(0.45, 1.0, clampf(carga, 0.0, 1.0))
	var lenta := 1.0 - smoothstep(0.0, 0.4, giro)
	var pesos := [lenta, maxf(0.0, 1.0 - lenta - alta * 0.8), alta]
	for i in 3:
		mistura.set_sync_stream_volume(i, maxf(MUDO, linear_to_db(maxf(pesos[i], 0.0001))))


## Para tudo que estiver tocando com este id (laços, avulsos e anexados).
func parar(id: String) -> void:
	id = _apelidos.get(id, id)
	if _lacos.has(id):
		var v: Node = _lacos[id]
		_lacos.erase(id)
		var t := create_tween()
		t.tween_property(v, "volume_db", MUDO, 0.2)
		t.tween_callback(v.queue_free)
	for v: Node in _vozes_2d + _vozes_3d:
		if v.playing and v.get_meta("id", "") == id:
			v.stop()
	for v: Variant in _anexados.get(id, []):
		if is_instance_valid(v):
			v.stop()


## Corta tudo na hora (voltar ao menu, fechar o jogo).
func silenciar() -> void:
	for v: Node in _vozes_2d + _vozes_3d:
		v.stop()
	for v: Node in _lacos.values() + _ambientes.values():
		v.stop()
		v.queue_free()
	_lacos.clear()
	_ambientes.clear()
	_ambiente_desejado.clear()
	for lista: Array in _anexados.values():
		for v: Variant in lista:
			if is_instance_valid(v):
				v.stop()
	_anexados.clear()


func tocando(id: String) -> bool:
	id = _apelidos.get(id, id)
	if _lacos.has(id) or _ambiente_desejado.has(id):
		return true
	if _anexados.get(id, []).any(func(v: Variant) -> bool: return is_instance_valid(v) and v.playing and not v.stream_paused):
		return true
	return (_vozes_2d + _vozes_3d).any(func(v: Node) -> bool: return v.playing and v.get_meta("id", "") == id)


## 0 a 1, na curva que o ouvido percebe. nome: "Geral" ou um dos BARRAMENTOS.
func definir_volume(nome: String, valor: float) -> void:
	var i := _indice(nome)
	if i < 0:
		return
	AudioServer.set_bus_volume_db(i, maxf(MUDO, linear_to_db(maxf(valor * valor, 0.000001))))
	AudioServer.set_bus_mute(i, valor <= 0.001)


func volume(nome: String) -> float:
	var i := _indice(nome)
	if i < 0 or AudioServer.is_bus_mute(i):
		return 0.0
	return sqrt(db_to_linear(AudioServer.get_bus_volume_db(i)))


## Volume é preferência da máquina (a Interface guarda); não entra no save da partida.
func exportar() -> Dictionary:
	return {}


func importar(_d: Dictionary) -> void:
	_encerrado = false
	silenciar()
	set_process(true)


func novo_jogo() -> void:
	_encerrado = false
	silenciar()
	set_process(true)


# ---------- miolo ----------

func _indice(nome: String) -> int:
	return AudioServer.get_bus_index("Master" if nome == "Geral" else nome)


func _ficha(id: String) -> Dictionary:
	if not _sons.has(id) and not _avisados.has(id):
		_avisados[id] = true
		push_warning("Audio: som desconhecido: " + id)
	return _sons.get(id, {})


func _arquivo(nome: String) -> AudioStream:
	if not _streams.has(nome):
		_streams[nome] = load(PASTA + nome)
	return _streams[nome]


func _stream(id: String, s: Dictionary) -> AudioStream:
	if s.has("camadas"):
		var mistura := AudioStreamSynchronized.new()
		mistura.stream_count = 3
		for i in 3:
			mistura.set_sync_stream(i, _arquivo(s.camadas[i]))
			mistura.set_sync_stream_volume(i, 0.0 if i == 0 else MUDO)
		return mistura
	var lista: Array = s.arquivos
	var i := randi() % lista.size()
	if lista.size() > 1 and i == int(_ultima_variacao.get(id, -1)):
		i = (i + 1) % lista.size()
	_ultima_variacao[id] = i
	return _arquivo(lista[i])


func _preparar(v: Node, id: String, s: Dictionary, volume_db: float) -> void:
	v.stream = _stream(id, s)
	v.volume_db = float(s.db) + volume_db
	v.pitch_scale = 1.0 + randf_range(-1.0, 1.0) * float(s.tom)
	v.bus = s.barramento
	v.set_meta("id", id)
	v.set_meta("db", v.volume_db)
	if v is AudioStreamPlayer3D:
		v.unit_size = maxf(float(s.tamanho), 1.0)
		v.max_distance = float(s.alcance)
		v.max_db = 3.0


func _voz_livre(tres_d: bool) -> Node:
	var vozes: Array = _vozes_3d if tres_d else _vozes_2d
	var velha: Node = vozes[0]
	for v: Node in vozes:
		if not v.playing:
			return v
		if int(v.get_meta("inicio", 0)) < int(velha.get_meta("inicio", 0)):
			velha = v
	return velha


func _tocar_laco(id: String, s: Dictionary, pos: Variant, volume_db: float) -> void:
	var v: Node = _lacos.get(id)
	if v != null and (v is AudioStreamPlayer3D) != (pos is Vector3):
		parar(id)
		v = null
	if v == null:
		v = AudioStreamPlayer3D.new() if pos is Vector3 else AudioStreamPlayer.new()
		v.process_mode = Node.PROCESS_MODE_PAUSABLE
		_preparar(v, id, s, volume_db)
		add_child(v)
		_lacos[id] = v
		v.play()
	if pos is Vector3:
		v.global_position = pos


func _parar_lacos() -> void:
	for id: String in _lacos.keys():
		parar(id)


func _eh_sirene(id: String) -> bool:
	return id.begins_with("sirene_")


## A sirene só soa com o jogador dentro daquele veículo. Ligar e desligar é do veículo (stream_paused);
## aqui o som para de verdade quando o jogador não está lá e volta se ele embarcar com ela ainda ligada.
func _cuidar_da_sirene(v: AudioStreamPlayer3D) -> void:
	var j := Jogo.jogador
	var dentro: bool = Jogo.estado in [Jogo.Estado.JOGANDO, Jogo.Estado.PAUSADO] and is_instance_valid(j) \
		and j.veiculo != null and j.veiculo == v.get_parent()
	if not dentro:
		if not v.get_meta("cortada", false):
			v.stop()
			v.set_meta("cortada", true)
		return
	v.volume_db = float(v.get_meta("db", 0.0)) + SIRENE_DENTRO
	if v.get_meta("cortada", false) and not v.stream_paused:
		v.set_meta("cortada", false)
		v.play()


func _process(delta: float) -> void:
	if Jogo.estado != _estado_antes:
		_estado_antes = Jogo.estado
		if _estado_antes in [Jogo.Estado.MENU, Jogo.Estado.FIM]:
			silenciar()
	for id: String in _anexados:
		if _eh_sirene(id):
			for v: Variant in _anexados[id]:
				if is_instance_valid(v):
					_cuidar_da_sirene(v)
	_espera_ambiente -= delta
	if _espera_ambiente <= 0.0:
		_espera_ambiente = 0.5
		_ambiente_desejado = _calcular_ambiente()
		for id: String in _ambiente_desejado:
			if not _ambientes.has(id):
				var v := AudioStreamPlayer.new()
				_preparar(v, id, _sons[id], 0.0)
				v.volume_db = MUDO
				add_child(v)
				_ambientes[id] = v
				v.play(randf() * v.stream.get_length())
	for id: String in _ambientes.keys():
		var v: AudioStreamPlayer = _ambientes[id]
		var alvo: float = _ambiente_desejado.get(id, MUDO)
		v.volume_db = move_toward(v.volume_db, alvo, delta * (30.0 if alvo > MUDO else 22.0))
		if alvo <= MUDO and v.volume_db <= MUDO + 1.0:
			_ambientes.erase(id)
			v.stop()
			v.queue_free()
	_cachorro(delta)


## Quais ambientes deveriam soar agora, com o volume de cada um.
func _calcular_ambiente() -> Dictionary:
	if Jogo.estado == Jogo.Estado.MENU or not is_instance_valid(Jogo.jogador):
		return {}
	var abafa := -8.0 if Jogo.estado != Jogo.Estado.JOGANDO else 0.0
	if Mundo.em_interior():
		var id: String = AMBIENTE_INTERIOR.get(Mundo.interior_atual, "ambiente_interno")
		return {id: float(_sons[id].db) + abafa}
	if Jogo.jogador.veiculo != null:
		abafa -= 6.0
	var r := {}
	if Relogio.entre(5.5, 19.0):
		r.ambiente_dia = float(_sons.ambiente_dia.db) + abafa
	else:
		r.ambiente_noite = float(_sons.ambiente_noite.db) + abafa
		if Mundo.bairro_em(Jogo.jogador.global_position) != "centro":
			r.grilo = float(_sons.grilo.db) + abafa
	return r


func _cachorro(delta: float) -> void:
	if Jogo.estado != Jogo.Estado.JOGANDO or Mundo.em_interior() and Mundo.interior_atual != "casa":
		return
	_espera_cachorro -= delta
	if _espera_cachorro <= 0.0:
		_espera_cachorro = randf_range(30.0, 90.0)
		if Relogio.entre(19.0, 6.0):
			tocar("cachorro_longe", null, -8.0 if Mundo.em_interior() else randf_range(-6.0, 0.0))
