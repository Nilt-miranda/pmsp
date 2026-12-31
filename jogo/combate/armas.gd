extends RefCounted
## Tabela das armas e montagem do modelo na mão.

## disp_* em radianos; dano no tronco; recarga e cadencia em segundos.
const DADOS := {
	"pistola": {"nome": "Pistola", "capacidade": 16, "dano": 42.0, "cadencia": 0.17, "recarga": 1.8, "recuo": 0.024,
		"disp_mira": 0.009, "disp_solta": 0.055, "som": "tiro_pistola", "som_recarga": "recarga_pistola", "pose": "mirar", "pose_baixa": "arma_baixa"},
	"fuzil": {"nome": "Fuzil", "capacidade": 30, "dano": 66.0, "cadencia": 0.14, "recarga": 2.5, "recuo": 0.014,
		"disp_mira": 0.0045, "disp_solta": 0.065, "som": "tiro_fuzil", "som_recarga": "recarga_fuzil", "pose": "mirar_fuzil", "pose_baixa": "fuzil_baixo"},
	"revolver": {"nome": "Revólver", "capacidade": 6, "dano": 40.0, "cadencia": 0.5, "som": "tiro_revolver"},
	"faca": {"nome": "Faca", "capacidade": 0, "dano": 24.0, "cadencia": 1.0, "som": ""}}
const PARTES := {"cabeca": 3.0, "tronco": 1.0, "braco": 0.45, "perna": 0.55}


static func modelo(tipo: String) -> Node3D:
	if not DADOS.has(tipo):
		return null
	# O importador põe uma raiz vazia por cima; a arma de verdade é o filho dela.
	var cena: Node3D = load("res://combate/modelos/%s.glb" % tipo).instantiate()
	var n: Node3D = cena.get_child(0)
	cena.remove_child(n)
	cena.free()
	n.name = "Arma"
	if n is MeshInstance3D:
		n.visibility_range_end = 60.0
	for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		m.visibility_range_end = 60.0
	if DADOS[tipo].som != "":
		n.get_node("Boca").add_child(_clarao())
	return n


static var _labareda: ArrayMesh


static func _clarao() -> MeshInstance3D:
	if _labareda == null:
		_labareda = _malha_clarao()
	var c := MeshInstance3D.new()
	c.name = "Clarao"
	c.mesh = _labareda
	c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var luz := OmniLight3D.new()
	luz.light_color = Color("#FFC873")
	luz.light_energy = 2.2
	luz.omni_range = 6.0
	c.add_child(luz)
	c.hide()
	return c


## Parte do corpo pela altura do acerto (origem do NPC no chão) e pela distância ao eixo do corpo.
static func parte_do_corpo(npc: Node3D, ponto: Vector3) -> String:
	var local := npc.to_local(ponto)
	var alt := 1.76
	if "ficha" in npc:
		alt *= float(npc.ficha.get("aparencia", {}).get("altura", 1.0))
	var h := local.y / alt
	if h > 0.86:
		return "cabeca"
	if h < 0.47:
		return "perna"
	return "braco" if absf(local.x) > 0.21 else "tronco"


## Labareda: três folhas cruzadas abrindo para a frente (-Z).
static func _malha_clarao() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 3:
		var lado := Vector3.UP.rotated(Vector3.FORWARD, PI * k / 3.0)
		for par: Array in [[0.055, 0.17, Color(1, 0.72, 0.3, 0.75)], [0.026, 0.1, Color(1, 0.96, 0.8, 1)]]:
			for s: float in [-1.0, 1.0]:
				st.set_color(par[2])
				st.add_vertex(Vector3.ZERO)
				st.set_color(Color(par[2], 0.0))
				st.add_vertex(Vector3(0, 0, -par[1] * 0.35) + lado * par[0] * s)
				st.set_color(Color(par[2], 0.0))
				st.add_vertex(Vector3(0, 0, -par[1]))
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.vertex_color_use_as_albedo = true
	st.set_material(mat)
	return st.commit()
