shader_type spatial;
// Material único do kit da cidade. UV.x = superfície, UV.y = sorteio da peça (janela), COLOR = cor própria.
// INSTANCE_CUSTOM.rgb = cor da parede deste prédio, .a = semente.
// 0 cor própria | 1 parede pintada | 2 portão e esquadria | 3 vidro de janela | 4 tijolo à vista | 5 telha
// 6 lâmpada de rua | 7 metal | 8 letreiro | 9 fio | 10 loja aberta | 11 concreto aparente
// 12 luz forte na cor própria (cobertura do posto, refletor, cruz da farmácia)
uniform sampler2D ruido : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float noite = 0.0;
uniform float janelas = 0.0;
uniform vec3 cor_sodio : source_color = vec3(1.0, 0.706, 0.369);
uniform vec3 cor_led : source_color = vec3(0.86, 0.93, 1.0);
varying vec3 wp;
varying vec3 wn;
varying flat float tipo;
varying flat float sorte;
varying flat vec4 inst;

void vertex() {
	tipo = floor(UV.x + 0.5);
	sorte = UV.y;
	inst = INSTANCE_CUSTOM;
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	if (tipo == 9.0) {
		// Fio fino nunca fica menor que um pixel: engorda com a distância em vez de piscar.
		VERTEX += NORMAL * distance(wp, CAMERA_POSITION_WORLD) * 0.00045;
	}
}

float h1(vec2 v) {
	return fract(sin(dot(v, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	// LED novo no Centro, sódio nos outros bairros.
	vec3 cor_poste = wp.x > -9.0 && wp.z < 9.0 ? cor_led : cor_sodio;
	int k = int(tipo);
	vec2 uv = abs(wn.y) > 0.7 ? wp.xz : (abs(wn.x) > abs(wn.z) ? wp.zy : wp.xy);
	vec4 r1 = texture(ruido, uv / 7.0 + inst.a);
	vec3 cor = COLOR.rgb;
	float asp = 0.85;
	float met = 0.0;
	float esp = 0.4;
	vec3 emite = vec3(0.0);
	if (k == 1) {
		cor = inst.rgb;
		if (abs(wn.y) < 0.5) {
			// Escorrido vertical e barrado de sujeira junto ao chão.
			float esc = texture(ruido, vec2(uv.x / 2.3 + inst.a, uv.y / 26.0)).r;
			cor *= 1.0 - 0.2 * smoothstep(0.5, 0.9, esc);
			float pe = smoothstep(1.3, 0.0, wp.y - 0.15 + (r1.r - 0.5) * 1.2);
			cor = mix(cor, cor * vec3(0.55, 0.5, 0.44), pe * 0.55);
		}
		cor *= 0.84 + 0.3 * r1.r;
		asp = 0.94;
	} else if (k == 2) {
		float s = fract(inst.a * 7.13);
		cor = s < 0.25 ? vec3(0.028, 0.068, 0.042) : (s < 0.5 ? vec3(0.105, 0.024, 0.02) : (s < 0.72 ? vec3(0.024, 0.027, 0.031) : (s < 0.88 ? vec3(0.42, 0.41, 0.39) : vec3(0.05, 0.085, 0.13))));
		cor *= 0.8 + 0.35 * r1.r;
		asp = 0.55;
	} else if (k == 3) {
		cor = vec3(0.028, 0.034, 0.04);
		asp = 0.1;
		esp = 0.75;
		float a = h1(vec2(sorte * 91.7, inst.a * 53.1));
		if (a < janelas) {
			float b = fract(a * 91.0);
			vec3 luz = b < 0.55 ? vec3(1.0, 0.72, 0.4) : (b < 0.85 ? vec3(0.95, 0.93, 0.84) : vec3(0.45, 0.6, 1.0));
			emite = luz * (0.55 + 0.6 * fract(a * 377.0)) * (0.7 + 0.5 * r1.r);
		}
	} else if (k == 4) {
		// Bloco baiano: 29 x 19 cm com junta de massa.
		vec2 b = uv / vec2(0.3, 0.2);
		b.x += 0.5 * mod(floor(b.y), 2.0);
		vec2 f = abs(fract(b) - 0.5);
		float w = clamp(fwidth(uv.x) + fwidth(uv.y), 0.0, 1.0);
		float massa = max(smoothstep(0.455 - w, 0.475 + w, f.x), smoothstep(0.43 - w, 0.46 + w, f.y)) * (1.0 - smoothstep(0.05, 0.2, w));
		vec3 t = vec3(0.31, 0.128, 0.072) * (0.75 + 0.5 * h1(floor(b)));
		cor = mix(t, vec3(0.33, 0.31, 0.28), max(massa, 0.18));
		cor *= 0.72 + 0.45 * r1.r;
		asp = 0.97;
	} else if (k == 5) {
		vec2 q = abs(wn.x) > abs(wn.z) ? wp.zx : wp.xz;
		float onda = 0.5 + 0.5 * cos(q.x * 6.28318 / 0.22);
		float perto = 1.0 - smoothstep(0.03, 0.12, fwidth(q.x));
		float fiada = fract(q.y / 0.34);
		cor *= mix(0.72, 0.45 + 0.62 * onda, perto) * mix(1.0, 0.8 + 0.25 * fiada, perto);
		cor *= 0.7 + 0.55 * r1.r * (0.7 + 0.6 * r1.g);
		asp = 0.95;
	} else if (k == 6) {
		emite = cor_poste * 7.0 * noite;
	} else if (k == 7) {
		met = 0.55;
		asp = 0.5;
		cor *= 0.8 + 0.3 * r1.r;
	} else if (k == 8) {
		asp = 0.5;
		emite = cor * 0.9 * noite;
	} else if (k == 9) {
		asp = 0.8;
	} else if (k == 10) {
		cor *= 0.8 + 0.3 * r1.r;
		emite = cor * vec3(1.0, 0.86, 0.66) * 1.6 * noite * step(0.35, fract(inst.a * 13.7) + 0.35);
	} else if (k == 11) {
		cor = vec3(0.34, 0.325, 0.3) * (0.7 + 0.5 * r1.r) * (1.0 - 0.3 * r1.b);
		asp = 0.95;
	} else if (k == 12) {
		asp = 0.35;
		emite = cor * 4.0 * noite;
	} else {
		cor *= 0.86 + 0.22 * r1.r;
	}
	ALBEDO = cor;
	ROUGHNESS = asp;
	METALLIC = met;
	SPECULAR = esp;
	EMISSION = emite;
}
