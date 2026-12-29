shader_type spatial;
render_mode unshaded;
// Superfície acesa; `energia` é por instância para cada sala ter o próprio interruptor.
instance uniform float energia = 1.0;

void fragment() {
	ALBEDO = pow(COLOR.rgb, vec3(2.2)) * mix(0.35, 1.7, energia);
}
