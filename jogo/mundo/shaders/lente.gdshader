shader_type spatial;
render_mode unshaded, shadows_disabled;
// Lente acesa do semáforo. INSTANCE_CUSTOM.rgb = cor; preto = apagada.
varying flat vec3 cor;

void vertex() {
	cor = INSTANCE_CUSTOM.rgb;
}

void fragment() {
	ALBEDO = cor * (0.75 + 0.5 * smoothstep(0.5, 0.0, distance(UV, vec2(0.5))));
}
