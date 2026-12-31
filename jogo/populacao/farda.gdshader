shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
// Farda do colega PM. COLOR.r = parte, COLOR.g = sombra de contato. Cores iguais às do policial.glb.

uniform sampler2D frente : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D costas : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D nome : source_color, filter_linear_mipmap;
uniform sampler2D bandeira : source_color, filter_linear_mipmap;
uniform sampler2D logomarca : source_color, filter_linear_mipmap;
instance uniform vec4 pele : source_color = vec4(0.6, 0.4, 0.25, 1.0);

varying flat int parte;

void vertex() {
	parte = int(COLOR.r * 255.0 / 16.0);
}

void fragment() {
	vec3 c = vec3(0.009, 0.010, 0.012);
	float r = 0.85;
	float metal = 0.0;
	if (parte == 0) {
		c = pele.rgb;
		r = 0.58;
	} else if (parte == 1) {
		c = vec3(0.205, 0.223, 0.235);
		r = 0.9;
	} else if (parte == 2) {
		c = vec3(0.056, 0.063, 0.070);
		r = 0.92;
	} else if (parte == 4) {
		c = vec3(0.0185, 0.021, 0.025);
		r = 0.9;
	} else if (parte == 5) {
		c = vec3(0.006, 0.0065, 0.008);
		r = 0.5;
	} else if (parte == 6) {
		c = vec3(0.0052, 0.0056, 0.0065);
		r = 0.58;
	} else if (parte == 7) {
		c = vec3(0.0024, 0.0024, 0.003);
		r = 0.9;
	} else if (parte == 8) {
		c = vec3(0.571, 0.323, 0.042);
		r = 0.35;
		metal = 0.9;
	} else if (parte == 9) {
		c = texture(frente, UV).rgb;
		r = 0.8;
	} else if (parte == 10) {
		c = texture(costas, UV).rgb;
		r = 0.8;
	} else if (parte == 11) {
		c = texture(nome, UV).rgb;
		r = 0.8;
	} else if (parte == 12) {
		c = texture(bandeira, UV).rgb;
		r = 0.8;
	} else if (parte == 13) {
		vec4 l = texture(logomarca, UV);
		if (l.a < 0.5) {
			discard;
		}
		c = l.rgb;
		r = 0.8;
	}
	ALBEDO = c * mix(0.5, 1.0, COLOR.g);
	AO = COLOR.g;
	ROUGHNESS = r;
	METALLIC = metal;
	SPECULAR = 0.35;
}
