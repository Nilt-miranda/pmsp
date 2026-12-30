shader_type spatial;
// Placas de rua e letreiros: um atlas só. INSTANCE_CUSTOM = (coluna, linha, aceso à noite, -).
uniform sampler2D atlas : source_color, filter_linear_mipmap_anisotropic;
uniform float noite = 0.0;
varying flat vec3 celula;

void vertex() {
	celula = INSTANCE_CUSTOM.rgb;
}

void fragment() {
	vec4 t = texture(atlas, (UV * vec2(0.992, 0.97) + vec2(0.004, 0.015) + floor(celula.xy + 0.5)) / vec2(4.0, 16.0));
	ALBEDO = t.rgb;
	ROUGHNESS = 0.55;
	EMISSION = t.rgb * celula.z * noite;
}
