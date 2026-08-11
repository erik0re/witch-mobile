shader_type canvas_item;
// 1px nearest-neighbor outline from texture alpha.
// outline_only: draw just the rim (for silhouette twins behind a layered stack).

uniform vec4 outline_color : source_color = vec4(0.16, 0.09, 0.04, 1.0);
uniform float alpha_threshold : hint_range(0.0, 1.0) = 0.1;
uniform bool outline_only = true;

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	float a = tex.a;
	vec2 px = TEXTURE_PIXEL_SIZE;
	float neighbor = max(
		max(
			texture(TEXTURE, UV + vec2(0.0, -px.y)).a,
			texture(TEXTURE, UV + vec2(0.0, px.y)).a
		),
		max(
			texture(TEXTURE, UV + vec2(-px.x, 0.0)).a,
			texture(TEXTURE, UV + vec2(px.x, 0.0)).a
		)
	);
	bool is_outline = a < alpha_threshold && neighbor >= alpha_threshold;
	if (outline_only) {
		if (is_outline) {
			COLOR = outline_color;
		} else {
			discard;
		}
	} else if (is_outline) {
		COLOR = outline_color;
	} else {
		COLOR = tex;
	}
}
