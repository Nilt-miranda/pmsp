shader_type spatial;
render_mode cull_disabled;
uniform sampler2D imagem : source_color, filter_linear_mipmap_anisotropic;

void vertex() {
	float solto = UV.x;
	VERTEX.z += sin(TIME * 3.1 + UV.x * 5.0) * 0.14 * solto + sin(TIME * 1.7 + UV.y * 3.0) * 0.05 * solto;
	VERTEX.y -= solto * solto * 0.22;
}

void fragment() {
	ALBEDO = texture(imagem, UV).rgb;
	ROUGHNESS = 0.9;
	BACKLIGHT = vec3(0.15);
}
