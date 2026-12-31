shader_type spatial;
// Asfalto com toda a pintura calculada pela posição: uma chamada de desenho e linha nítida de longe.
// Vale para a malha do mapa.json: eixos a cada 120 m, avenidas (16 m) no eixo 0, demais ruas com 10 m.
uniform sampler2D ruido : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float noite = 0.0;
uniform vec3 cor_sodio : source_color = vec3(1.0, 0.706, 0.369);
uniform vec3 cor_led : source_color = vec3(0.86, 0.93, 1.0);
varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float linha(float x, float meia) {
	float w = max(fwidth(x), 0.0005);
	return (1.0 - smoothstep(meia - w * 0.5, meia + w * 0.5, abs(x))) * min(1.0, 2.0 * meia / w);
}

float trecho(float x, float a, float b) {
	return linha(x - (a + b) * 0.5, (b - a) * 0.5);
}

// u = distância ao eixo; s = distância à borda da transversal; c = coordenada ao longo; mao = +1 se este lado se aproxima do cruzamento.
vec2 pintura(float u, float s, float meia, float c, float mao) {
	float dentro = step(5.4, s);
	float av = step(6.0, meia);
	float amarela = mix(linha(u, 0.05) * smoothstep(0.0, 0.02, 0.5 - abs(fract(c / 4.0) - 0.5) - 0.18), linha(abs(u) - 0.13, 0.055), av) * dentro;
	// Perto do cruzamento a divisória fica contínua.
	amarela = max(amarela, linha(u, 0.05) * trecho(s, 5.4, 14.0) * (1.0 - av));
	float branca = av * linha(abs(u) - 5.75, 0.05) * dentro * step(8.0, s);
	float faixa = trecho(s, 2.4, 4.8) * linha(fract(u / 0.9 + 0.5) - 0.5, 0.27) * step(abs(u), meia - 0.45);
	float retencao = trecho(s, 5.0, 5.4) * step(0.12, u * mao) * step(abs(u), meia - 0.5);
	return vec2(max(max(branca, faixa), retencao), amarela);
}

void fragment() {
	// LED novo no Centro, sódio nos outros bairros.
	vec3 cor_poste = wp.x > -9.0 && wp.z < 9.0 ? cor_led : cor_sodio;
	vec2 p = wp.xz;
	vec2 i = clamp(round(p / 120.0), -2.0, 2.0);
	vec2 d = p - i * 120.0;
	vec2 a = abs(d);
	vec2 h = mix(vec2(5.0), vec2(8.0), vec2(equal(i, vec2(0.0))));
	bool vert = a.x < h.x;
	bool horiz = a.y < h.y;
	vec4 r1 = texture(ruido, p / 23.0);
	vec4 r2 = texture(ruido, p / 3.1);
	vec4 r3 = texture(ruido, p / 97.0);
	vec3 asfalto = vec3(0.042, 0.043, 0.045) * (0.72 + 0.4 * r1.r + 0.35 * r3.r) * (0.8 + 0.4 * r2.g);
	float aspero = 0.93 - 0.12 * r1.r;
	// Remendos retangulares.
	vec2 cel = floor(p / vec2(9.0, 7.0));
	vec4 sorte = textureLod(ruido, cel * vec2(0.137, 0.271), 0.0);
	vec2 f = fract(p / vec2(9.0, 7.0));
	float rem = step(0.62, sorte.a) * trecho(f.x, 0.1 + 0.2 * sorte.r, 0.55 + 0.3 * sorte.g) * trecho(f.y, 0.15, 0.4 + 0.5 * sorte.r);
	asfalto = mix(asfalto, asfalto * mix(0.62, 1.35, sorte.g), rem);
	// Trinca.
	asfalto *= 1.0 - 0.5 * r1.b * (1.0 - rem);
	vec3 cor = asfalto;
	vec2 tinta = vec2(0.0);
	float u = 0.0; float meia = 5.0;
	if (vert && !horiz) {
		u = d.x; meia = h.x;
		tinta = pintura(u, a.y - h.y, meia, p.y, sign(d.y));
	} else if (horiz && !vert) {
		u = d.y; meia = h.y;
		tinta = pintura(u, a.x - h.x, meia, p.x, -sign(d.x));
	}
	// Sarjeta de concreto junto à guia e marca escura de pneu.
	float beira = (vert && horiz) ? 9.0 : meia - abs(u);
	float sarjeta = (1.0 - smoothstep(0.38, 0.42, beira));
	cor = mix(cor, vec3(0.17, 0.165, 0.15) * (0.6 + 0.6 * r1.r), sarjeta);
	cor *= 1.0 - 0.35 * (1.0 - smoothstep(0.0, 0.22, beira));
	float gasto = smoothstep(0.18, 0.6, r2.r * 0.55 + r1.g * 0.35 + 0.18);
	cor = mix(cor, vec3(0.62, 0.61, 0.57) * (0.75 + 0.3 * r1.r), tinta.x * (0.35 + 0.6 * gasto));
	cor = mix(cor, vec3(0.62, 0.38, 0.045) * (0.75 + 0.3 * r1.r), tinta.y * (0.35 + 0.6 * gasto));
	ALBEDO = cor;
	ROUGHNESS = mix(aspero, 0.7, max(tinta.x, tinta.y));
	SPECULAR = 0.35;
	// Poça de luz dos postes (a cada 30 m, em 15, 45...). Perto da câmera quem ilumina são as luzes reais.
	if (noite > 0.01) {
		vec2 t = abs(fract(p / 30.0) - 0.5) * 30.0;
		float e = 0.0;
		if (vert) {
			float l = i.x == 0.0 ? abs(d.x) - 6.2 : d.x + 3.2;
			e += exp(-(l * l + t.y * t.y) / 34.0) * step(13.0, a.y);
		}
		if (horiz) {
			float l = i.y == 0.0 ? abs(d.y) - 6.2 : d.y + 3.2;
			e += exp(-(l * l + t.x * t.x) / 34.0) * step(13.0, a.x);
		}
		float longe = smoothstep(30.0, 50.0, distance(wp, CAMERA_POSITION_WORLD));
		EMISSION = cor * cor_poste * e * noite * longe * 9.0;
	}
}
