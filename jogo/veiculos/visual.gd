extends Node3D
## Aparência de um veículo: modelo, rodas, luzes, placa, prefixo, giroflex, boneco ao volante, fumaça e som do motor.
## Nomes dos nós do .glb: Carroceria, Vidros, Farois, Lanternas, SetaE, SetaD, GiroE, GiroD, Roda, Volante e os vazios
## PlacaD, PlacaT, Prefixo*, Farol* (onde nasce a luz).

const PASTA := "res://veiculos/modelos/"
const TINTA_PLACA := Color("16181a")
const TINTA_OFICIAL := Color("123a86") ## carro oficial usa letra azul na placa Mercosul
const PERTO_LUZ := 45.0
const LARGURA_TANQUE := 0.098
const CAMADA_CABINE := 1 << 9 ## o giroflex não ilumina esta camada: o teto barra a luz
const MARCHAS := [18.0, 36.0, 60.0, 90.0, 130.0] ## km/h em que cada marcha acaba

static var _pinturas := {}
static var _luzes := {}
static var _vidro_claro: StandardMaterial3D
static var _placas_base := {} ## moto? -> material

var v: RigidBody3D
var pegas: Array[Node3D] = []
var pedais: Array[Node3D] = []

var _pecas := {}
var _rodas: Array[Node3D] = []
var _volante: Node3D
var _volante_base := Basis.IDENTITY
var _boneco: Node3D
var _luz_farol: SpotLight3D
var _luz_giro: OmniLight3D
var _fumaca: CPUParticles3D
var _motor: AudioStreamPlayer3D
var _placas: Array[Label3D] = []
var _prefixos: Array[Label3D] = []
var _giro_ligado := false
var _por_dentro := false
var _luz_cabine: OmniLight3D
var _visor: Label3D ## velocidade, atrás do volante
var _terminal: Label3D ## prefixo e hora, na tela da viatura
var _tanque: MeshInstance3D ## parte cheia da barra de combustível, na mesma tela
var _tempo := randf()
var _devagar := 0.0
var _estado := ""
var _rpm := 900.0


func montar(veiculo: RigidBody3D) -> void:
	v = veiculo
	var modelo: Node3D = (load(PASTA + v.tipo + ".glb") as PackedScene).instantiate()
	add_child(modelo)
	for n: Node in modelo.find_children("*", "Node3D", true, false):
		_pecas[String(n.name)] = n
	var cor: Color = Veiculos.CORES.get(v.ficha.get("cor", "prata"), Color("a9adb0"))
	for n: Node in modelo.find_children("*", "MeshInstance3D", true, false):
		var m := n as MeshInstance3D
		for s in m.mesh.get_surface_count():
			var mat := m.mesh.surface_get_material(s)
			if mat and mat.resource_name.begins_with("Pintura"):
				m.set_surface_override_material(s, _pintura(cor, mat))
			elif mat is BaseMaterial3D and mat.albedo_texture: # dizeres da viatura legíveis mesmo vistos de raspão
				mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if _pecas.has("Interior"):
		(_pecas["Interior"] as MeshInstance3D).visibility_range_end = 60.0
		for nome: String in ["Interior", "AroVolante"]:
			if _pecas.has(nome):
				(_pecas[nome] as MeshInstance3D).layers = CAMADA_CABINE
	_montar_rodas()
	_montar_placas()
	_volante = _pecas.get("Volante")
	if _volante:
		_volante_base = _volante.basis
	for nome: String in ["PegaE", "PegaD"]:
		if _pecas.has(nome):
			pegas.append(_pecas[nome])
	for nome: String in ["PedalE", "PedalD"]:
		if _pecas.has(nome):
			pedais.append(_pecas[nome])
	atualizar_luzes()


## Uma pintura por cor, repartida por todos os carros daquela cor.
static func _pintura(cor: Color, base: Material) -> Material:
	var chave := cor.to_html()
	if not _pinturas.has(chave):
		var m: StandardMaterial3D = base.duplicate()
		m.albedo_color = cor
		_pinturas[chave] = m
	return _pinturas[chave]


static func _luz(nome: String, cor: Color, energia: float) -> StandardMaterial3D:
	var chave := "%s%.1f" % [nome, energia]
	if not _luzes.has(chave):
		var m := StandardMaterial3D.new()
		m.albedo_color = cor
		m.roughness = 0.15
		m.metallic_specular = 0.7
		if energia > 0.0:
			m.emission_enabled = true
			m.emission = cor
			m.emission_energy_multiplier = energia
		_luzes[chave] = m
	return _luzes[chave]


func _montar_rodas() -> void:
	var roda: Node3D = _pecas["Roda"]
	roda.position = Vector3.ZERO
	# Moto usa só uma roda por eixo, no centro; a da frente vira junto com o guidão.
	for i: int in ([0, 2] if v.eh_moto() else [0, 1, 2, 3]):
		var pai := Node3D.new()
		pai.position = v.rodas[i].pos
		if v.eh_moto():
			pai.position.x = 0.0
		if v.eh_moto() and i == 0:
			var guidao: Node3D = _pecas["Volante"]
			pai.position -= guidao.position
			guidao.add_child(pai)
		else:
			add_child(pai)
		var c: Node3D = roda.duplicate()
		if i % 2 == 0 and not v.eh_moto(): # a face de fora do modelo olha para a direita
			c.rotation.y = PI
		var eixo := Node3D.new()
		pai.add_child(eixo)
		eixo.add_child(c)
		pai.set_meta("i", i)
		_rodas.append(pai)
	roda.visible = false


func _montar_placas() -> void:
	for nome: String in ["PlacaD", "PlacaT"]:
		if not _pecas.has(nome):
			continue
		var base := Node3D.new()
		(_pecas[nome] as Node3D).add_child(base)
		# Placa olha para +Z local; a da frente é virada pelo vazio do modelo.
		var moto: bool = v.eh_moto()
		var tam := Vector2(0.20, 0.17) if moto else Vector2(0.40, 0.13)
		var q := MeshInstance3D.new()
		var malha_q := QuadMesh.new()
		malha_q.size = tam
		malha_q.material = _placa_base(moto)
		q.mesh = malha_q
		q.visibility_range_end = 90.0
		q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		base.add_child(q)
		var p: String = v.ficha.placa
		var t := _letreiro(base, p.left(3) + "\n" + p.substr(3) if moto else p, 0.050 if moto else 0.075, TINTA_OFICIAL if v.eh_viatura() else TINTA_PLACA)
		t.position = Vector3(0, -0.018 if moto else -0.016, 0.004)
		if moto:
			t.line_spacing = -22.0
		# Letras largas (W, M) não podem passar da borda.
		var largura_texto := t.font.get_multiline_string_size(t.text, HORIZONTAL_ALIGNMENT_CENTER, -1, t.font_size).x * t.pixel_size
		t.scale.x = minf(1.0, tam.x * 0.9 / largura_texto)
		_placas.append(t)
	for nome: String in _pecas:
		if nome.begins_with("Prefixo"):
			# Branco sobre a lataria cinza; no teto, que é branco, preto e maior (é para o helicóptero ler).
			var teto := nome == "PrefixoC"
			var altura_letra := 0.17 if teto else ((0.036 if nome == "PrefixoT" else 0.026) if v.eh_moto() else (0.040 if nome == "PrefixoT" else 0.062))
			var t := _letreiro(_pecas[nome], "", altura_letra, Color("15171a") if teto else Color("f4f3ef"))
			t.position.z = 0.004
			_prefixos.append(t)
	atualizar_prefixo()


static func _placa_base(moto: bool) -> StandardMaterial3D:
	if not _placas_base.has(moto):
		var m := StandardMaterial3D.new()
		m.albedo_texture = load(PASTA + ("placa_moto.png" if moto else "placa.png"))
		m.roughness = 0.45
		_placas_base[moto] = m
	return _placas_base[moto]


func _letreiro(pai: Node3D, texto: String, altura_letra: float, cor: Color) -> Label3D:
	var t := Label3D.new()
	t.text = texto
	t.font = _fonte_forte()
	t.font_size = 96
	t.pixel_size = altura_letra / 68.0
	t.outline_size = 0
	t.modulate = cor
	t.shaded = true
	t.double_sided = false
	t.alpha_cut = Label3D.ALPHA_CUT_OPAQUE_PREPASS
	t.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	t.visibility_range_end = 45.0
	t.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pai.add_child(t)
	return t


static var _fonte: FontVariation

static func _fonte_forte() -> FontVariation:
	if _fonte == null:
		_fonte = FontVariation.new()
		_fonte.base_font = load("res://comum/fontes/Overpass.ttf")
		_fonte.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 800}
		_fonte.spacing_glyph = 4
	return _fonte


func atualizar_prefixo() -> void:
	for t in _prefixos:
		t.text = v.ficha.get("prefixo", "")


## Boneco simples atrás do vidro, para o trânsito não rodar com carro vazio.
func mostrar_boneco(sim: bool) -> void:
	if sim and _boneco == null:
		_boneco = (load(PASTA + ("boneco_moto.glb" if v.eh_moto() else "boneco.glb")) as PackedScene).instantiate()
		_boneco.position = v.assento_local("motorista")
		add_child(_boneco)
	if _boneco:
		_boneco.visible = sim


func inclinar(angulo: float) -> void:
	rotation.z = angulo


## Moto deitada no chão, de lado.
func deitar() -> void:
	rotation.z = 1.32
	position = Vector3(0.1, 0.12, 0)


# --- Luzes -----------------------------------------------------------------------------------

func _pintar(peca: String, mat: Material) -> void:
	var m := _pecas.get(peca) as MeshInstance3D
	if m:
		m.material_override = mat


func atualizar_luzes() -> void:
	_estado = ""


func atualizar_giroflex() -> void:
	_giro_ligado = v.sirene or v.giroflex
	if not _giro_ligado:
		_pintar("GiroE", _luz("rubi", Color("8e0f16"), 0.0))
		_pintar("GiroD", _luz("azul", Color("123c8e"), 0.0))
		if _luz_giro:
			_luz_giro.visible = false
	elif _luz_giro == null:
		_luz_giro = OmniLight3D.new()
		_luz_giro.light_color = Color("ff2a24")
		_luz_giro.omni_range = 13.0
		_luz_giro.shadow_enabled = false
		_luz_giro.light_cull_mask &= ~CAMADA_CABINE
		_luz_giro.position = Vector3(0, v.altura + 0.45, 0)
		add_child(_luz_giro)


func _aplicar_luzes(re: bool, freando: bool, pisca: bool) -> void:
	var chave := "%s%s%s%s" % [v.farol, re, freando, pisca]
	if chave == _estado:
		return
	_estado = chave
	_pintar("Farois", _luz("farol", Color("f4f1e6"), 3.2 if v.farol else 0.0))
	_pintar("Lanternas", _luz("lanterna", Color("a3141a"), 4.0 if freando else (1.1 if v.farol else 0.0)))
	_pintar("Re", _luz("re", Color("e8e6df"), 2.5 if re else 0.0))
	for p: String in ["SetaE", "SetaD"]:
		if pisca or not v.eh_viatura():
			_pintar(p, _luz("seta", Color("d9720f"), 3.0 if pisca else 0.0))
		else: # lente clara, como nos modelos atuais da frota
			_pintar(p, _luz("seta_clara", Color("a89a86"), 0.0))
	if not _giro_ligado:
		atualizar_giroflex()


func _luz_de_verdade(sim: bool) -> void:
	if sim and _luz_farol == null:
		_luz_farol = SpotLight3D.new()
		_luz_farol.light_color = Color("fff0d2")
		_luz_farol.light_energy = 5.0
		_luz_farol.spot_range = 34.0
		_luz_farol.spot_angle = 34.0
		_luz_farol.spot_attenuation = 1.2
		_luz_farol.shadow_enabled = false
		_luz_farol.position = Vector3(0, v.altura * 0.45, -v.comprimento / 2.0 - 0.05)
		_luz_farol.rotation_degrees.x = -7.0
		add_child(_luz_farol)
	if _luz_farol:
		_luz_farol.visible = sim


# --- Dano e motor ----------------------------------------------------------------------------

func atualizar_dano() -> void:
	if v.dano >= 65.0 and _fumaca == null:
		_fumaca = CPUParticles3D.new()
		_fumaca.amount = 18
		_fumaca.lifetime = 1.8
		_fumaca.local_coords = false
		_fumaca.direction = Vector3.UP
		_fumaca.spread = 14.0
		_fumaca.gravity = Vector3(0, 0.6, 0)
		_fumaca.initial_velocity_min = 0.7
		_fumaca.initial_velocity_max = 1.3
		_fumaca.scale_amount_min = 0.5
		_fumaca.scale_amount_max = 1.3
		var q := QuadMesh.new()
		q.size = Vector2(0.7, 0.7)
		var m := StandardMaterial3D.new()
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.vertex_color_use_as_albedo = true
		m.albedo_texture = _bolota()
		q.material = m
		_fumaca.mesh = q
		var g := Gradient.new()
		g.set_color(0, Color(0.55, 0.55, 0.55, 0.4))
		g.set_color(1, Color(0.4, 0.4, 0.4, 0.0))
		_fumaca.color_ramp = g
		_fumaca.position = Vector3(0, v.altura * 0.55, -v.comprimento * 0.36)
		add_child(_fumaca)
	if _fumaca:
		_fumaca.emitting = v.dano >= 65.0


static func _bolota() -> GradientTexture2D:
	var t := GradientTexture2D.new()
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 64
	t.height = 64
	var g := Gradient.new()
	g.set_color(0, Color.WHITE)
	g.set_color(1, Color(1, 1, 1, 0))
	t.gradient = g
	return t


func motor_ligado() -> bool:
	return v.dano < 100.0 and (v.tem_condutor or v.motorista != null)


func atualizar_motor() -> void:
	if not v.is_inside_tree():
		return
	var ligado := motor_ligado()
	if ligado and _motor == null:
		var id := "motor_moto" if v.eh_moto() else ("motor_diesel" if v.tipo in ["viatura_sw4", "pickup", "van"] else "motor_carro")
		_motor = Audio.anexar(id if v.motorista == Jogo.jogador or v.eh_moto() else "motor_transito", self)
		if _motor and v.motorista == Jogo.jogador:
			Audio.tocar("motor_partida", v.global_position)
	elif not ligado and _motor:
		_motor.queue_free()
		_motor = null


# --- A cada tique de física ------------------------------------------------------------------

func passo(delta: float) -> void:
	_tempo += delta
	_devagar -= delta
	if _devagar <= 0.0:
		_devagar = 0.8
		_a_cada_pouco()
	var ligado := motor_ligado()
	_aplicar_luzes(ligado and v.re, ligado and v.freio > 0.08, v.pisca_alerta and fmod(_tempo, 0.8) < 0.4)
	if _giro_ligado:
		_piscar_giroflex()
	_clarear_vidros()
	if _por_dentro and _luz_cabine:
		_atualizar_painel()
	if v.sleeping:
		return
	for r in _rodas:
		var d: Dictionary = v.rodas[r.get_meta("i")]
		r.position.y = (d.pos as Vector3).y + float(d.comp) - 0.097
		if d.frente and not v.eh_moto():
			r.rotation.y = -v.angulo_rodas
		(r.get_child(0) as Node3D).rotation.x = -fmod(float(d.giro), TAU)
	if _volante:
		if v.eh_moto():
			_volante.rotation.y = -v.angulo_rodas
		else:
			_volante.basis = _volante_base * Basis(Vector3.BACK, -v.angulo_rodas * 4.0)
	if _motor:
		# Câmbio de mentira: o giro sobe dentro de cada marcha e cai na troca.
		var kmh := absf(float(v.velocidade_longa)) * 3.6
		var topo := 200.0
		for f: float in MARCHAS:
			if kmh < f:
				topo = f
				break
		var alvo: float = 900.0 + 3600.0 * clampf(kmh / topo, 0.0, 1.0) * (0.75 + 0.25 * v.gas) + v.gas * 500.0
		_rpm = lerpf(_rpm, alvo, 1.0 - exp(-6.0 * delta))
		Audio.rotacao(_motor, _rpm, v.gas)


## Por fora o vidro é escuro; com a câmera dentro do carro ele fica quase transparente.
func _clarear_vidros() -> void:
	var dentro := false
	if v.ocupantes.has(Jogo.jogador):
		var cam := get_viewport().get_camera_3d()
		if cam:
			var p := to_local(cam.global_position)
			dentro = absf(p.x) < v.largura / 2.0 and absf(p.z) < v.comprimento / 2.0 and p.y < v.altura
	if dentro == _por_dentro:
		return
	_por_dentro = dentro
	if _vidro_claro == null:
		_vidro_claro = StandardMaterial3D.new()
		_vidro_claro.albedo_color = Color(0.2, 0.25, 0.26, 0.1)
		_vidro_claro.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_vidro_claro.roughness = 0.1
	_pintar("Vidros", _vidro_claro if dentro else null)
	_mostrar_painel(dentro)


## Painel aceso e um fio de luz na cabine, só com a câmera dentro: sem isso o painel vira uma mancha preta.
func _mostrar_painel(sim: bool) -> void:
	if not _pecas.has("Visor"):
		return
	if sim and _luz_cabine == null:
		_luz_cabine = OmniLight3D.new()
		_luz_cabine.omni_range = 2.2
		_luz_cabine.light_specular = 0.0
		_luz_cabine.shadow_enabled = false
		_luz_cabine.position = Vector3(0, v.altura - 0.35, 0.05)
		add_child(_luz_cabine)
		_visor = _tela("Visor", 0.030)
		_terminal = _tela("Terminal", 0.024)
		_terminal.position.y = 0.019
		_tanque = _medidor(_pecas["Terminal"])
	if _luz_cabine:
		_luz_cabine.visible = sim
		_visor.visible = sim
		_terminal.visible = sim
		(_tanque.get_parent() as Node3D).visible = sim
	if sim:
		_atualizar_painel()


func _tela(peca: String, altura_letra: float) -> Label3D:
	var t := _letreiro(_pecas[peca], "", altura_letra, Color("9bc27e"))
	t.shaded = false
	t.position.z = 0.003
	return t


## Barra do tanque embaixo da tela: trilho escuro com três marcas de quarto e a parte cheia por cima.
func _medidor(pai: Node3D) -> MeshInstance3D:
	var barra := Node3D.new()
	barra.position = Vector3(-0.012, -0.045, 0.003)
	pai.add_child(barra)
	var nome := _letreiro(barra, "TANQUE", 0.011, Color("9bc27e"))
	nome.shaded = false
	nome.position.x = -0.047
	_tira(barra, Vector2(LARGURA_TANQUE, 0.012), LARGURA_TANQUE / 2.0, 0.0, Color("2c3a29"))
	var cheio := _tira(barra, Vector2(LARGURA_TANQUE, 0.012), 0.0, 0.0004, Color("9bc27e"))
	for k in 3:
		_tira(barra, Vector2(0.0012, 0.012), LARGURA_TANQUE * (k + 1) / 4.0, 0.0008, Color("0b1210"))
	return cheio


func _tira(pai: Node3D, tamanho: Vector2, x: float, z: float, cor: Color) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = tamanho
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = cor
	q.material = mat
	m.mesh = q
	m.position = Vector3(x, 0, z)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pai.add_child(m)
	return m


func _atualizar_painel() -> void:
	var cheio: float = maxf(v.combustivel, 0.02)
	_tanque.scale.x = cheio
	_tanque.position.x = LARGURA_TANQUE * cheio / 2.0
	((_tanque.mesh as QuadMesh).material as StandardMaterial3D).albedo_color = Color("e0a03a") if v.na_reserva() else Color("9bc27e")
	_luz_cabine.light_energy = 0.12 if Relogio.entre(17.75, 6.25) else 0.7
	_visor.text = "%d km/h" % roundi(absf(float(v.velocidade_longa)) * 3.6)
	_terminal.text = "%s\n%s" % [v.ficha.get("prefixo", ""), Relogio.texto_hora()]


func _piscar_giroflex() -> void:
	# Vermelho do lado do motorista, azul do outro: dois lampejos de cada, alternando.
	var fase := int(_tempo * 14.0) % 12
	var e := fase in [0, 1, 3, 4]
	var d := fase in [6, 7, 9, 10]
	_pintar("GiroE", _luz("rubi", Color("ff1c18"), 3.2) if e else _luz("rubi", Color("8e0f16"), 0.0))
	_pintar("GiroD", _luz("azul", Color("2a6bff"), 3.6) if d else _luz("azul", Color("123c8e"), 0.0))
	if _luz_giro:
		_luz_giro.light_energy = 3.5 if e or d else 0.0
		_luz_giro.position.x = -0.5 if e else 0.5
		_luz_giro.light_color = Color("ff2a24") if e else Color("3a74ff")


func _a_cada_pouco() -> void:
	var cam := get_viewport().get_camera_3d()
	var d := 999.0 if cam == null else cam.global_position.distance_to(global_position)
	var noite: bool = Relogio.entre(17.75, 6.25)
	if v.tem_condutor or (v.motorista != null and v.motorista != Jogo.jogador):
		var quer: bool = noite and not v.ficha.get("sinais", []).has("farol_apagado")
		if v.farol != quer and v.ia != null and v.ia.modo != "":
			v.ligar_farol(quer)
	_luz_de_verdade(v.farol and noite and (d < PERTO_LUZ or v.motorista == Jogo.jogador))
	if _luz_giro:
		_luz_giro.visible = _giro_ligado and d < 70.0
