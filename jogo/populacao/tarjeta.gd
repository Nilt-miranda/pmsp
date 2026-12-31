extends RefCounted
## Desenha a tarjeta de nome do colete ("SD ANDRADE") letra por letra, uma vez por nome.

const FONTE := preload("res://comum/fontes/Overpass.ttf")
const TAMANHO := Vector2i(512, 128)
const GRADUACOES := ["SD", "CB", "SGT", "1SGT", "2SGT", "3SGT", "1ºSGT", "2ºSGT", "3ºSGT", "SUBTEN", "TEN", "ASP", "CAP", "MAJ"]


static func textura(nome: String) -> Texture2D:
	var tela := SubViewport.new()
	tela.size = TAMANHO
	tela.disable_3d = true
	tela.render_target_update_mode = SubViewport.UPDATE_ONCE
	var fundo := ColorRect.new()
	fundo.color = Color("17191b")
	fundo.size = TAMANHO
	tela.add_child(fundo)
	var letra := FontVariation.new()
	letra.base_font = FONTE
	letra.variation_opentype = {"wght": 800}
	var texto := Label.new()
	texto.text = nome.to_upper()
	if texto.text.get_slice(" ", 0) not in GRADUACOES:
		texto.text = "SD " + texto.text
	texto.size = TAMANHO
	texto.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	texto.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	texto.add_theme_font_override("font", letra)
	var corpo := 92
	while corpo > 30 and letra.get_string_size(texto.text, HORIZONTAL_ALIGNMENT_LEFT, -1, corpo).x > 470.0:
		corpo -= 4
	texto.add_theme_font_size_override("font_size", corpo)
	texto.add_theme_color_override("font_color", Color("e8e6e1"))
	tela.add_child(texto)
	Populacao.add_child(tela)
	return tela.get_texture()
