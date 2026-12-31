shader_type spatial;
// Calçadas, guias e miolo dos quarteirões. UV.x = tipo de piso (ver Piso em chao.gd), COLOR = cor base.
uniform sampler2D ruido : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float noite = 0.0;
uniform vec3 cor_sodio : source_color = vec3(1.0, 0.706, 0.369);
uniform vec3 cor_led : source_color = vec3(0.86, 0.93, 1.0);
varying vec3 wp;
varying flat float tipo;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	tipo = UV.x;
}

float junta(float x, float passo, float meia) {
	float f = abs(fract(x / passo) - 0.5) * passo;
	float w = max(fwidth(x), 0.0005);
	return smoothstep(passo * 0.5 - meia - w, passo * 0.5 - meia + w, f) * min(1.0, 2.0 * meia / w);
}

void fragment() {
	// LED novo no Centro, sódio nos outros bairros.
	vec3 cor_poste = wp.x > -9.0 && wp.z < 9.0 ? cor_led : cor_sodio;
	vec2 p = wp.xz;
	int k = int(tipo + 0.5);
	vec4 r1 = texture(ruido, p / 11.0);
	vec4 r2 = texture(ruido, p / 1.7);
	vec4 r3 = texture(ruido, p / 71.0);
	vec3 base = COLOR.rgb;
	float asp = 0.92;
	// Cada dono faz a sua calçada: tom muda por trecho de frente.
	vec2 cel = floor(p / 8.0);
	vec4 dono = textureLod(ruido, cel * vec2(0.173, 0.311), 0.0);
	if (k == 0 || k == 1 || k == 2) {
		int modo = k;
		if (dono.a > 0.7) modo = 0;
		base *= 0.78 + 0.45 * dono.g;
		if (modo == 0) {
			base *= 1.0 - 0.45 * max(junta(p.x, 1.5, 0.008), junta(p.y, 1.5, 0.008));
			base *= 1.0 - 0.45 * r1.b;
		} else if (modo == 1) {
			// Piso paulista: ladrilho de 20 cm preto, branco e meio a meio.
			vec2 c = floor(p / 0.2);
			vec2 f = fract(p / 0.2);
			float m = mod(c.x + 2.0 * mod(c.y, 2.0), 4.0);
			float preto = m < 1.0 ? 1.0 : (m < 2.0 ? step(f.x, f.y) : 0.0);
			float perto = 1.0 - smoothstep(0.03, 0.09, fwidth(p.x) + fwidth(p.y));
			preto = mix(0.36, preto, perto);
			base = mix(base * 1.15, vec3(0.055), preto * 0.85);
			base *= 1.0 - 0.3 * perto * max(junta(p.x, 0.2, 0.003), junta(p.y, 0.2, 0.003));
		} else {
			// Pedra portuguesa: grão miúdo com ondas escuras.
			vec4 g = texture(ruido, p / 0.55);
			float onda = smoothstep(-0.08, 0.08, sin(p.x * 2.1 + sin(p.y * 2.1) * 1.4) - 0.55);
			base = mix(base * 1.12, vec3(0.09), onda * 0.7) * (0.72 + 0.5 * g.a);
		}
	} else if (k == 3) {
		base *= 0.55 + 0.9 * r2.r * (0.6 + 0.6 * r1.r);
		base = mix(base, vec3(0.2, 0.14, 0.085), smoothstep(0.62, 0.85, r1.g * 0.5 + r3.r * 0.55));
		asp = 1.0;
	} else if (k == 4) {
		base *= 0.65 + 0.5 * r2.r + 0.25 * r1.g;
		base = mix(base, vec3(0.12, 0.15, 0.055) * (0.6 + r2.r), smoothstep(0.5, 0.72, r1.r * 0.6 + r3.g * 0.45));
		asp = 1.0;
	} else if (k == 5) {
		base *= 1.0 - 0.35 * max(junta(p.x, 3.0, 0.01), junta(p.y, 3.0, 0.01));
		base *= 1.0 - 0.4 * r1.b;
	} else {
		base *= 0.8 + 0.3 * r2.g;
	}
	base *= 0.72 + 0.3 * r1.r + 0.22 * r3.r;
	ALBEDO = base;
	ROUGHNESS = asp;
	SPECULAR = 0.3;
	if (noite > 0.01 && k != 3 && k != 4) {
		vec2 i = clamp(round(p / 120.0), -2.0, 2.0);
		vec2 d = p - i * 120.0;
		vec2 h = mix(vec2(5.0), vec2(8.0), vec2(equal(i, vec2(0.0))));
		vec2 t = abs(fract(p / 30.0) - 0.5) * 30.0;
		vec2 l = mix(d + 3.2, abs(d) - 6.2, vec2(equal(i, vec2(0.0))));
		float e = exp(-(l.x * l.x + t.y * t.y) / 34.0) * step(13.0, abs(d.y)) + exp(-(l.y * l.y + t.x * t.x) / 34.0) * step(13.0, abs(d.x));
		float longe = smoothstep(30.0, 50.0, distance(wp, CAMERA_POSITION_WORLD));
		EMISSION = base * cor_poste * e * noite * longe * 9.0;
	}
}
