shader_type canvas_item;

uniform vec4 tint_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float outline_threshold : hint_range(0.0, 1.0) = 0.42;

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	if (tex.a < 0.01) {
		discard;
	}
	float luminance = dot(tex.rgb, vec3(0.299, 0.587, 0.114));
	if (luminance < outline_threshold) {
		COLOR = vec4(tex.rgb, tex.a);
	} else {
		COLOR.rgb = tint_color.rgb;
		COLOR.a = tex.a * tint_color.a;
	}
}
