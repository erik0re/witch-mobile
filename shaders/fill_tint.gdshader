shader_type canvas_item;

uniform vec4 tint_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	COLOR.rgb = tint_color.rgb;
	COLOR.a = tex.a * tint_color.a;
}
