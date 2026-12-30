shader_type spatial;
render_mode cull_disabled;
// Cartões de folhagem com recorte e balanço leve do vento.
uniform sampler2D folha : source_color, repeat_disable, filter_linear_mipmap;
uniform float noite = 0.0;
varying flat float s;

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	s = INSTANCE_CUSTOM.a;
	VERTEX.x += sin(TIME * 1.3 + w.x * 0.7 + w.z * 0.5) * 0.035 * max(VERTEX.y - 1.0, 0.0) * 0.3;
}

void fragment() {
	vec4 t = texture(folha, UV);
	ALBEDO = t.rgb * mix(vec3(0.75, 0.68, 0.55), vec3(0.95, 0.88, 0.85), s);
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = 0.42;
	ROUGHNESS = 0.85;
	SPECULAR = 0.2;
	NORMAL = normalize(NORMAL * (FRONT_FACING ? 1.0 : -1.0));
	BACKLIGHT = t.rgb * 0.35;
}
