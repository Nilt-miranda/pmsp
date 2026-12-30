extends Node3D
## Aparência de um veículo: modelo, rodas, luzes, placa, prefixo, giroflex, boneco ao volante, fumaça e som do motor.
## Nomes dos nós do .glb: Carroceria, Vidros, Farois, Lanternas, SetaE, SetaD, GiroE, GiroD, Roda, Volante e os vazios
## PlacaD, PlacaT, Prefixo*, Farol* (onde nasce a luz).

const PASTA := "res://veiculos/modelos/"
const TINTA_PLACA := Color("16181a")
const PERTO_LUZ := 45.0
const MARCHAS := [18.0, 36.0, 60.0, 90.0, 130.0] ## km/h em que cada marcha acaba

static var _pinturas := {}
static var _luzes := {}
static var _placa_material: StandardMaterial3D

var v: RigidBody3D
var pegas: Array[Node3D] = []
var pedais: Array[Node3D] = []

var _pecas := {}
var _rodas: Array[Node3D] = []
var _volante: Node3D
var _boneco: Node3D
var _luz_farol: SpotLight3D
var _luz_giro: OmniLight3D
var _fumaca: CPUParticles3D
var _motor: AudioStreamPlayer3D
var _placas: Array[Label3D] = []
var _prefixos: Array[Label3D] = []
var _giro_ligado := false
var _tempo := randf()
var _devagar := 0.0
var _estado := ""
var _rpm := 900.0


func montar(veiculo: RigidBody3D) -> void:
	v = veiculo
	var modelo: Node3D = _carregar(v.tipo)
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
	_montar_rodas()
	_montar_placas()
	_volante = _pecas.get("Volante")
	for nome: String in ["PegaE", "PegaD"]:
		if _pecas.has(nome):
			pegas.append(_pecas[nome])
	for nome: String in ["PedalE", "PedalD"]:
		if _pecas.has(nome):
			pedais.append(_pecas[nome])
	atualizar_luzes()


func _carregar(nome: String) -> Node3D:
	if ResourceLoader.exists(PASTA + nome + ".glb"):
		return (load(PASTA + nome + ".glb") as PackedScene).instantiate()
	return _provisorio(nome)


## Volumes simples enquanto o modelo do Blender não existe.
func _provisorio(nome: String) -> Node3D:
	var raiz := Node3D.new()
	if nome.begins_with("boneco"):
		return raiz
	var c: float = v.comprimento
	var l: float = v.largura
	var a: float = v.altura
	var tinta := StandardMaterial3D.new()
	tinta.resource_name = "Pintura"
	tinta.metallic = 0.3
	tinta.roughness = 0.35
	var escuro := StandardMaterial3D.new()
	escuro.albedo_color = Color("17191b")
	var por := func(id: String, forma: Mesh, pos: Vector3, mat: Material) -> void:
		var m := MeshInstance3D.new()
		m.name = id
		m.mesh = forma
		forma.surface_set_material(0, mat)
		m.position = pos
		raiz.add_child(m)
	var caixa := func(t: Vector3) -> BoxMesh:
		var b := BoxMesh.new()
		b.size = t
		return b
	por.call("Carroceria", caixa.call(Vector3(l * (0.4 if v.eh_moto() else 1.0), a * 0.4, c * 0.95)), Vector3(0, a * 0.42, 0), tinta)
	if not v.eh_moto():
		por.call("Vidros", caixa.call(Vector3(l * 0.86, a * 0.36, c * 0.5)), Vector3(0, a * 0.8, c * 0.08), escuro)
	por.call("Farois", caixa.call(Vector3(l * 0.7, 0.12, 0.05)), Vector3(0, a * 0.45, -c * 0.48), escuro)
	por.call("Lanternas", caixa.call(Vector3(l * 0.7, 0.12, 0.05)), Vector3(0, a * 0.5, c * 0.48), escuro)
	if v.eh_viatura():
		por.call("GiroE", caixa.call(Vector3(l * 0.35, 0.12, 0.25)), Vector3(-l * 0.2, a + 0.06, 0), escuro)
		por.call("GiroD", caixa.call(Vector3(l * 0.35, 0.12, 0.25)), Vector3(l * 0.2, a + 0.06, 0), escuro)
	var pneu := CylinderMesh.new()
	pneu.top_radius = v.dados.raio
	pneu.bottom_radius = v.dados.raio
	pneu.height = 0.2
	var roda := Node3D.new()
	roda.name = "Roda"
	raiz.add_child(roda)
	var m := MeshInstance3D.new()
	m.mesh = pneu
	pneu.material = escuro
	m.rotation.z = PI / 2.0
	roda.add_child(m)
	for lado: float in [-1.0, 1.0]:
		var p := Node3D.new()
		p.name = "PlacaD" if lado < 0.0 else "PlacaT"
		p.position = Vector3(0, a * 0.36, lado * c * 0.51)
		p.rotation.y = PI if lado < 0.0 else 0.0
		raiz.add_child(p)
	return raiz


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
	var roda: Node3D = _pecas.get("Roda")
	if roda == null:
		return
	var dianteira: Node3D = _pecas.get("RodaD", roda)
	roda.position = Vector3.ZERO
	dianteira.position = Vector3.ZERO
	# Moto usa só uma roda por eixo, no centro.
	for i: int in ([0, 2] if v.eh_moto() else [0, 1, 2, 3]):
		var pai := Node3D.new()
		pai.position = v.rodas[i].pos
		if v.eh_moto():
			pai.position.x = 0.0
		add_child(pai)
		var c: Node3D = (dianteira if i < 2 else roda).duplicate()
		c.visible = true
		if i % 2 == 0 and not v.eh_moto(): # a face de fora do modelo olha para a direita
			c.rotation.y = PI
		var eixo := Node3D.new()
		pai.add_child(eixo)
		eixo.add_child(c)
		pai.set_meta("i", i)
		_rodas.append(pai)
	roda.visible = false
	dianteira.visible = false


func _montar_placas() -> void:
	if _placa_material == null:
		_placa_material = StandardMaterial3D.new()
		if ResourceLoader.exists(PASTA + "placa.png"):
			_placa_material.albedo_texture = load(PASTA + "placa.png")
		_placa_material.roughness = 0.45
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
		malha_q.material = _placa_material
		q.mesh = malha_q
		q.visibility_range_end = 90.0
		q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		base.add_child(q)
		var p: String = v.ficha.placa
		var t := _letreiro(base, p.left(3) + "\n" + p.substr(3) if moto else p, 0.062 if moto else 0.082, TINTA_PLACA)
		t.position = Vector3(0, -0.016, 0.004)
		if moto:
			t.line_spacing = -22.0
		_placas.append(t)
	for nome: String in _pecas:
		if nome.begins_with("Prefixo"):
			var t := _letreiro(_pecas[nome], "", 0.11 if not v.eh_moto() else 0.05, Color("15171a"))
			t.position.z = 0.004
			_prefixos.append(t)
	atualizar_prefixo()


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
		_fonte.variation_opentype = {"wght": 800}
		_fonte.spacing_glyph = 4
	return _fonte


func atualizar_prefixo() -> void:
	for t in _prefixos:
		t.text = v.ficha.get("prefixo", "")


## Boneco simples atrás do vidro, para o trânsito não rodar com carro vazio.
func mostrar_boneco(sim: bool) -> void:
	if sim and _boneco == null:
		_boneco = _carregar("boneco_moto" if v.eh_moto() else "boneco")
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
		for p: String in ["GiroE", "GiroD"]:
			_pintar(p, _luz("rubi", Color("8e0f16"), 0.0))
		if _luz_giro:
			_luz_giro.visible = false
	elif _luz_giro == null:
		_luz_giro = OmniLight3D.new()
		_luz_giro.light_color = Color("ff2a24")
		_luz_giro.omni_range = 13.0
		_luz_giro.shadow_enabled = false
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
		_pintar(p, _luz("seta", Color("d9720f"), 3.0 if pisca else 0.0))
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
	if v.sleeping:
		return
	for r in _rodas:
		var d: Dictionary = v.rodas[r.get_meta("i")]
		r.position.y = (d.pos as Vector3).y + float(d.comp) - 0.097
		if d.frente:
			r.rotation.y = -v.angulo_rodas
		(r.get_child(0) as Node3D).rotation.x = -fmod(float(d.giro), TAU)
	if _volante:
		if v.eh_moto():
			_volante.rotation.y = -v.angulo_rodas
		else:
			_volante.rotation.z = v.angulo_rodas * 4.0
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


func _piscar_giroflex() -> void:
	# Dois lampejos de cada lado, alternando.
	var fase := int(_tempo * 14.0) % 12
	var e := fase in [0, 1, 3, 4]
	var d := fase in [6, 7, 9, 10]
	_pintar("GiroE", _luz("rubi", Color("ff1c18"), 9.0) if e else _luz("rubi", Color("8e0f16"), 0.0))
	_pintar("GiroD", _luz("rubi", Color("ff1c18"), 9.0) if d else _luz("rubi", Color("8e0f16"), 0.0))
	if _luz_giro:
		_luz_giro.light_energy = 3.5 if e or d else 0.0
		_luz_giro.position.x = -0.5 if e else 0.5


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
