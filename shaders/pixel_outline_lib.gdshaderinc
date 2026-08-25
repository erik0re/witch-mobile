// Shared 1px rim helpers. Darken the neighboring texel instead of a flat black stroke.

vec4 outline_best_neighbor(sampler2D src, vec2 uv, vec2 px) {
	vec4 up = texture(src, uv + vec2(0.0, -px.y));
	vec4 down = texture(src, uv + vec2(0.0, px.y));
	vec4 left = texture(src, uv + vec2(-px.x, 0.0));
	vec4 right = texture(src, uv + vec2(px.x, 0.0));
	vec4 best = up;
	if (down.a > best.a) {
		best = down;
	}
	if (left.a > best.a) {
		best = left;
	}
	if (right.a > best.a) {
		best = right;
	}
	return best;
}

float outline_min_neighbor_alpha(sampler2D src, vec2 uv, vec2 px) {
	float up = texture(src, uv + vec2(0.0, -px.y)).a;
	float down = texture(src, uv + vec2(0.0, px.y)).a;
	float left = texture(src, uv + vec2(-px.x, 0.0)).a;
	float right = texture(src, uv + vec2(px.x, 0.0)).a;
	return min(min(up, down), min(left, right));
}

vec4 soften_outline(vec4 neighbor, vec4 tint, float shade, float mix_amt) {
	vec3 rim = mix(neighbor.rgb * shade, tint.rgb, mix_amt);
	return vec4(rim, tint.a);
}
