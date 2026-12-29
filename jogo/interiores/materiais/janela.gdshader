shader_type spatial;
render_mode unshaded;
// Vista falsa da rua: mistura dia e noite; interior.gd ajusta `claridade` pelo Relogio.
uniform sampler2D dia : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D noite : source_color, filter_linear_mipmap, repeat_enable;
uniform float claridade : hint_range(0.0, 1.0) = 1.0;
uniform vec3 tom : source_color = vec3(1.0);

void fragment() {
	ALBEDO = mix(texture(noite, UV).rgb * 0.8, texture(dia, UV).rgb * tom * 1.15, claridade);
}
