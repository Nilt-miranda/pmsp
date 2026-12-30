shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
// Um material para todo mundo. COLOR.r = índice da cor, COLOR.g = sombra de contato, COLOR.b = 1 na frente do corpo.
// UV = posição em repouso (x + 0,5 ; altura / 2), usada nas estampas.

instance uniform vec4 pele : source_color = vec4(0.6, 0.4, 0.25, 1.0);
instance uniform vec4 cabelo : source_color = vec4(0.05, 0.03, 0.02, 1.0);
instance uniform vec4 cima : source_color = vec4(0.8, 0.8, 0.8, 1.0);
instance uniform vec4 baixo : source_color = vec4(0.2, 0.25, 0.35, 1.0);
instance uniform vec4 calcado : source_color = vec4(0.1, 0.1, 0.1, 1.0);
instance uniform vec4 extra : source_color = vec4(0.5, 0.1, 0.1, 1.0);
instance uniform vec4 segunda : source_color = vec4(0.9, 0.9, 0.9, 1.0); // cor da estampa
instance uniform int estampa = 0; // 0 lisa, 1 listra, 2 xadrez, 3 faixa no peito, 4 miúda

varying flat int parte;

void vertex() {
	parte = int(COLOR.r * 255.0 / 16.0);
}

float grao(vec2 p) {
	return fract(sin(dot(floor(p), vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec3 c = vec3(0.8);
	float r = 0.9;
	float brilho = 0.3;
	vec2 p = vec2(UV.x - 0.5, (1.0 - UV.y) * 2.0);
	if (parte == 0) {
		c = pele.rgb;
		r = 0.58;
		brilho = 0.4;
	} else if (parte == 1) {
		c = cabelo.rgb * mix(0.75, 1.15, grao(vec2(p.x * 420.0, p.y * 14.0)));
		r = 0.62;
	} else if (parte == 2) {
		c = vec3(0.8, 0.78, 0.74);
		r = 0.25;
		brilho = 0.5;
	} else if (parte == 3) {
		c = vec3(0.06, 0.028, 0.012);
		r = 0.2;
	} else if (parte == 4) {
		c = vec3(0.006);
		r = 0.3;
	} else if (parte == 5) {
		c = pele.rgb * vec3(0.82, 0.55, 0.55);
		r = 0.5;
	} else if (parte == 6) {
		c = pele.rgb * vec3(0.3, 0.14, 0.13);
	} else if (parte == 7 || parte == 12) {
		c = cima.rgb;
		float m = 0.0;
		if (estampa == 1) {
			m = step(0.62, fract(p.y * 34.0));
		} else if (estampa == 2) {
			m = 0.3 * step(0.6, fract(p.x * 26.0)) + 0.3 * step(0.6, fract(p.y * 26.0));
		} else if (estampa == 3) {
			m = COLOR.b * step(1.24, p.y) * step(p.y, 1.32) * step(abs(p.x), 0.15);
		} else if (estampa == 4) {
			vec2 q = fract(p * 34.0 + vec2(0.5 * mod(floor(p.y * 34.0), 2.0), 0.0)) - 0.5;
			m = step(length(q), 0.19);
		}
		c = mix(c, segunda.rgb, m);
		if (parte == 12) {
			c *= 0.62;
		}
	} else if (parte == 8) {
		c = baixo.rgb;
	} else if (parte == 9) {
		c = calcado.rgb;
		r = 0.7;
	} else if (parte == 10) {
		c = mix(vec3(0.62), calcado.rgb, 0.35);
	} else if (parte == 11) {
		c = extra.rgb;
	} else if (parte == 13) {
		c = vec3(0.5, 0.47, 0.4);
		r = 0.35;
		METALLIC = 0.8;
	} else if (parte == 14) {
		c = vec3(0.72, 0.74, 0.66);
		r = 0.45;
	} else {
		c = vec3(0.78, 0.77, 0.73);
	}
	float sombra = mix(0.42, 1.0, COLOR.g);
	ALBEDO = c * sombra;
	AO = COLOR.g;
	ROUGHNESS = r;
	SPECULAR = brilho;
	if (!FRONT_FACING) {
		ALBEDO *= 0.45;
	}
}
