shader_type sky;
// Céu de São Paulo: azul lavado, bruma no horizonte, tarde alaranjada, clarão da cidade à noite.
uniform sampler2D ruido : repeat_enable, filter_linear_mipmap;
uniform vec3 topo : source_color;
uniform vec3 horizonte : source_color;
uniform vec3 brilho : source_color;
uniform vec3 nuvem : source_color;
uniform vec3 sol_dir = vec3(0.0, 1.0, 0.0);
uniform float noite = 0.0;
uniform float energia = 1.0;
uniform float cobertura = 0.45;

void sky() {
	vec3 e = EYEDIR;
	float y = max(e.y, 0.0);
	vec3 cor = mix(horizonte, topo, pow(1.0 - pow(1.0 - y, 3.0), 0.75));
	float s = max(dot(e, sol_dir), 0.0);
	cor += brilho * (pow(s, 6.0) * 0.35 + pow(s, 48.0) * 0.5) * (1.0 - noite);
	if (e.y > 0.02) {
		vec2 uv = e.xz / (e.y + 0.12) * 0.16;
		float n = texture(ruido, uv).r * 0.6 + texture(ruido, uv * 2.7 + 0.31).r * 0.4;
		float c = smoothstep(cobertura, cobertura + 0.28, n) * smoothstep(0.02, 0.22, e.y);
		cor = mix(cor, nuvem + brilho * pow(s, 8.0) * 0.4, c * 0.75);
		if (noite > 0.3 && !AT_CUBEMAP_PASS) {
			vec2 g = e.xz / (e.y + 0.4) * 90.0;
			vec2 id = floor(g);
			float h = fract(sin(dot(id, vec2(12.9898, 78.233))) * 43758.5453);
			float est = step(0.9975, h) * smoothstep(0.35, 0.0, length(fract(g) - 0.5));
			cor += est * 0.35 * (noite - 0.3) * (1.0 - c) * smoothstep(0.15, 0.6, e.y);
		}
	}
	if (!AT_CUBEMAP_PASS) {
		cor += brilho * smoothstep(0.99965, 0.9998, s) * 14.0 * (1.0 - noite) * step(0.0, e.y);
	}
	COLOR = mix(cor, horizonte * 0.55, smoothstep(0.0, -0.25, e.y)) * energia;
}
