shader_type canvas_item;
render_mode unshaded, blend_mix;

/// Lava surface overlay: UV warp + shimmer only.
/// Avoids hint_screen_texture — screen-reading shaders fight clip_contents /
/// modulate fades and can make lava look invisible after floor transitions.

uniform float wave_speed : hint_range(0.0, 5.0) = 1.35;
uniform float wave_strength : hint_range(0.0, 0.08) = 0.018;
uniform vec4 lava_tint : source_color = vec4(1.0, 0.42, 0.1, 0.18);
uniform float shimmer_strength : hint_range(0.0, 0.5) = 0.18;

void fragment() {
	vec2 wave = vec2(
		sin((UV.y * 22.0) + (TIME * wave_speed)) * wave_strength,
		cos((UV.x * 17.0) + (TIME * wave_speed * 0.82)) * wave_strength
	);
	vec4 tex = texture(TEXTURE, clamp(UV + wave, vec2(0.0), vec2(1.0)));
	if (tex.a < 0.01) {
		discard;
	}
	float shimmer = 0.5 + 0.5 * sin((TIME * 3.4) + (UV.x * 24.0) + (UV.y * 14.0));
	vec3 color = mix(tex.rgb, lava_tint.rgb, lava_tint.a * shimmer * shimmer_strength);
	COLOR = vec4(color, tex.a);
}
