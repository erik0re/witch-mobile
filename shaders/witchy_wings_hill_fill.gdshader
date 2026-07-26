shader_type canvas_item;

// Hill fill. When use_peak_uv is set, U already maps light→peaks / dark→valleys
// via Polygon2D UV. Otherwise U is world-space with mirrored wrapping.

uniform sampler2D hill_tex : source_color, repeat_enable, filter_nearest;
uniform int fill_mode = 2;
uniform float repeat_w = 480.0;
uniform float tex_aspect = 0.6;
uniform float ridge_band_px = 110.0;
uniform float surface_y_approx = 420.0;
uniform vec4 deep_fill_color : source_color = vec4(0.22, 0.42, 0.26, 1.0);
uniform vec2 tex_size = vec2(500.0, 300.0);
uniform bool use_peak_uv = true;

varying vec2 world_xy;

float mirror_unit(float x) {
	float f = fract(x);
	float cell = floor(x);
	return mod(cell, 2.0) < 0.5 ? f : (1.0 - f);
}

void vertex() {
	world_xy = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	float rw = max(repeat_w, 1.0);
	float rh = max(rw * tex_aspect, 1.0);
	float u;
	float v_uv = 0.0;
	if (use_peak_uv) {
		// UV is in texture pixels from Polygon2D; U is already peak/valley aligned.
		u = UV.x / max(tex_size.x, 1.0);
		v_uv = UV.y / max(tex_size.y, 1.0);
	} else {
		u = mirror_unit(world_xy.x / rw);
	}
	float v = use_peak_uv ? v_uv : (world_xy.y / rh);
	vec4 sample_col = texture(hill_tex, vec2(u, v));

	if (fill_mode == 5) {
		float depth_v = use_peak_uv ? max(v_uv, 0.0) : max(world_xy.y - surface_y_approx, 0.0) / rh;
		sample_col = texture(hill_tex, vec2(u, pow(depth_v, 0.7)));
	} else if (fill_mode == 6) {
		float depth_v = use_peak_uv ? max(v_uv, 0.0) : max(world_xy.y - surface_y_approx, 0.0) / max(ridge_band_px / rh, 0.001);
		float band = 1.0 - smoothstep(0.0, 1.0, depth_v * (rh / max(ridge_band_px, 1.0)));
		vec4 ridge = texture(hill_tex, vec2(u, clamp(depth_v, 0.0, 0.999)));
		sample_col = mix(deep_fill_color, ridge, clamp(band, 0.0, 1.0));
	} else if (fill_mode == 7) {
		float depth_v = use_peak_uv ? max(v_uv, 0.0) : max(world_xy.y - surface_y_approx, 0.0) / rh;
		sample_col = texture(hill_tex, vec2(u, clamp(depth_v, 0.0, 0.999)));
	} else if (fill_mode == 8) {
		float depth_v = use_peak_uv ? max(v_uv, 0.0) : max(world_xy.y - surface_y_approx, 0.0) / rh;
		sample_col = texture(hill_tex, vec2(u, pow(depth_v, 0.55)));
	} else if (fill_mode == 9) {
		float depth_v = use_peak_uv ? max(v_uv, 0.0) : world_xy.y / rh;
		sample_col = texture(hill_tex, vec2(u + depth_v * 0.25, depth_v * 0.5));
	}

	COLOR = sample_col;
}
