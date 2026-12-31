extends RefCounted
## Tarja de nome do colete. Serve para o policial.glb e para o corpo.glb: troca a textura do material "TxNome".

const FONTE := preload("res://comum/fontes/Overpass.ttf")


## `modelo`: raiz do policial já dentro da árvore ou não. Pode ser chamada de novo a cada letra digitada.
static func aplicar(modelo: Node3D, nome: String) -> void:
	var tela: SubViewport = modelo.get_node_or_null("TarjaNome")
	if tela == null:
		tela = _criar(modelo)
	var rotulo: Label = tela.get_node("Texto")
	rotulo.text = ("SD " + nome.strip_edges()).strip_edges()
	var tam := 84
	var fonte: Font = rotulo.get_theme_font("font")
	while tam > 30 and fonte.get_string_size(rotulo.text, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x > 476.0:
		tam -= 2
	rotulo.add_theme_font_size_override("font_size", tam)
	tela.render_target_update_mode = SubViewport.UPDATE_ONCE


static func _criar(modelo: Node3D) -> SubViewport:
	var tela := SubViewport.new()
	tela.name = "TarjaNome"
	tela.size = Vector2i(512, 128)
	tela.disable_3d = true
	tela.gui_disable_input = true
	var fundo := ColorRect.new()
	fundo.color = Color("#17191B")
	fundo.size = tela.size
	tela.add_child(fundo)
	var l := Label.new()
	l.name = "Texto"
	l.size = tela.size
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var f := FontVariation.new()
	f.base_font = FONTE
	f.variation_opentype = {"wght": 800}
	l.add_theme_font_override("font", f)
	l.add_theme_color_override("font_color", Color("#E9E8E4"))
	tela.add_child(l)
	modelo.add_child(tela)
	for m: MeshInstance3D in modelo.find_children("*", "MeshInstance3D", true, false):
		for i in m.mesh.get_surface_count():
			var mat := m.mesh.surface_get_material(i) as BaseMaterial3D
			if mat and mat.resource_name == "TxNome":
				var novo: BaseMaterial3D = mat.duplicate()
				novo.albedo_texture = tela.get_texture()
				m.set_surface_override_material(i, novo)
	return tela
