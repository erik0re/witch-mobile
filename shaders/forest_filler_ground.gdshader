shader_type canvas_item;
render_mode unshaded;

/// Procedural forest filler: solid base, diagonal sin-wave stripes, seeded grass blades.

uniform vec4 base_color : source_color = vec4(0.3724, 0.682733, 0.387003, 1.0); // original #66bb6a, ~7% darker
uniform vec4 stripe_color : source_color = vec4(0.388235, 0.721569, 0.392157, 1.0); // #63b864
uniform vec4 grass_color_a : source_color = vec4(0.545098, 0.737255, 0.415686, 1.0); // #8bbc6a
uniform vec4 grass_color_b : source_color = vec4(0.388235, 0.721569, 0.392157, 1.0); // #63b864
uniform vec4 grass_color_c : source_color = vec4(0.364706, 0.721569, 0.462745, 1.0); // #5db876
/// Multiply fill color for top/left/right outline (1 = same as fill, lower = darker).
uniform float grass_outline_darken = 0.90;
/// Player interaction — push along movement, then spring/wobble wake (map-local px).
uniform vec2 player_world_pos = vec2(-99999.0, -99999.0);
uniform vec2 player_velocity = vec2(0.0);
uniform vec2 player_facing = vec2(1.0, 0.0);
uniform vec2 map_size_px = vec2(320.0, 384.0);
/// Extra pixels of filler drawn past the playable map (soft outer rim).
uniform float border_pad_px = 56.0;
/// Dirt / outside color beyond the grass (#897b5a).
uniform vec4 outer_color : source_color = vec4(0.537255, 0.482353, 0.352941, 0.72);
/// Multiplier applied to outer_color as distance grows past the grass rim (darker far edge).
uniform float outer_edge_darken = 0.04;
/// How quickly (in px past the grass rim) the outer color reaches full darken.
uniform float outer_darken_distance_px = 32.0;
/// Soft falloff width of the grass→outer blend (px). Keep modest so teeth stay crisp.
uniform float border_blur_px = 10.0;
/// Large-lobe rim warp (px) — bigger bites in the silhouette.
uniform float border_noise_amp = 14.0;
/// Tooth scale / amp on the map rim (lower scale = larger teeth).
uniform float border_tooth_scale = 0.28;
uniform float border_tooth_amp = 18.0;
/// Foot-contact radius in map pixels (~character feet / one tile).
uniform float sway_radius = 12.0;
uniform float sway_strength = 5.5;
/// Foot-wake spring: lower decay = longer settle; lower freq = slower swings.
uniform float wake_decay = 1.15;
uniform float wake_freq = 5.2;
uniform float wake_boost = 1.55;
/// Ambient wind gust: moving diagonal band with a few staggered lanes (map-local px).
uniform float wind_gust = 0.0;
uniform vec2 wind_dir = vec2(0.7071068, -0.7071068);
uniform float wind_front_along = 0.0;
uniform float wind_band = 48.0;
uniform float wind_strength = 2.4;
/// Perpendicular lane centers (across-axis) for broken wind segments.
uniform vec4 wind_lanes = vec4(-99999.0);
uniform float wind_lane_half = 16.0;
/// Wind wake behind the gust front (same feel as tree settle / foot wake).
uniform float wind_wake_decay = 1.05;
uniform float wind_wake_freq = 3.4;
uniform float wind_wake_boost = 1.35;

uniform float seed = 17.0;
/// World-space frequency of the diagonal stripe wave (lower = wider stripes).
uniform float stripe_freq = 0.014;
/// Fraction of each wave cycle painted as stripe (0..1). Keep under ~0.9 so base shows.
uniform float stripe_thickness = 0.55;
/// How wide the color blend is at each stripe edge (wave 0–1). Higher = softer.
uniform float stripe_edge_soft = 0.16;
/// Stripe direction in degrees from horizontal (18 ≈ flatter 2 o'clock, 0 = flat).
uniform float stripe_angle_deg = 18.0;
/// Extra sine bend so stripes curve instead of staying ruler-straight.
uniform float stripe_bend_freq = 0.028;
uniform float stripe_bend_amp = 1.35;
/// Jagged grass-like edge noise on stripe boundaries.
uniform float edge_noise_scale = 0.22;
uniform float edge_noise_amp = 0.14;
uniform float edge_noise_fine_scale = 0.55;
uniform float edge_noise_fine_amp = 0.07;
/// Cell size in pixels for grass blade placement.
uniform float grass_cell_px = 7.0;
/// Local density is lerped between min/max by low-frequency patch noise.
/// Both 0 = no procedural grass blades (base + stripes only).
uniform float grass_density_min = 0.00;
uniform float grass_density_max = 0.00;
/// Smaller = larger density patches (world-space noise scale).
uniform float grass_patch_scale = 0.018;
/// Higher = dense patches rarer (pow curve on patch noise).
uniform float grass_dense_rarity = 2.4;

varying vec2 world_xy;

float hash21(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	p3 += dot(p3, p3.yzx + 33.33 + seed * 0.17);
	return fract((p3.x + p3.y) * p3.z);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	// Smooth Hermite for soft lobes; pixel floor on world_xy still keeps a crunchy edge.
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float dist_to_segment(vec2 p, vec2 a, vec2 b) {
	vec2 pa = p - a;
	vec2 ba = b - a;
	float h = clamp(dot(pa, ba) / max(dot(ba, ba), 0.0001), 0.0, 1.0);
	return length(pa - ba * h);
}

float wind_lane_mask(float across) {
	float lane = 0.0;
	lane = max(lane, 1.0 - smoothstep(0.0, max(wind_lane_half, 1.0), abs(across - wind_lanes.x)));
	lane = max(lane, 1.0 - smoothstep(0.0, max(wind_lane_half, 1.0), abs(across - wind_lanes.y)));
	lane = max(lane, 1.0 - smoothstep(0.0, max(wind_lane_half, 1.0), abs(across - wind_lanes.z)));
	lane = max(lane, 1.0 - smoothstep(0.0, max(wind_lane_half, 1.0), abs(across - wind_lanes.w)));
	/// Keep a base wash across the whole front so wind isn't only thin strips.
	return max(lane, 0.45);
}

float wind_mask_at(vec2 base) {
	if (wind_gust <= 0.001) {
		return 0.0;
	}
	vec2 dir = length(wind_dir) > 0.001 ? normalize(wind_dir) : vec2(0.7071068, -0.7071068);
	vec2 perp = vec2(-dir.y, dir.x);
	float along = dot(base, dir);
	float across = dot(base, perp);
	/// Soft wide falloff so the breeze rolls instead of snapping.
	float band = 1.0 - smoothstep(0.0, max(wind_band, 1.0), abs(along - wind_front_along));
	band *= band;
	float flutter = 0.82 + 0.18 * sin(TIME * 3.6 + base.x * 0.08 + base.y * 0.06);
	return band * wind_lane_mask(across) * wind_gust * flutter;
}

/// Push in move direction on contact; behind the player, damped spring wobble.
vec2 blade_sway(vec2 base) {
	float spd = length(player_velocity);
	vec2 fwd = spd > 4.0 ? player_velocity / spd : player_facing;
	if (length(fwd) < 0.001) {
		fwd = vec2(1.0, 0.0);
	} else {
		fwd = normalize(fwd);
	}

	vec2 to_blade = base - player_world_pos;
	float d = length(to_blade);
	float along = dot(to_blade, fwd); /// >0 ahead of feet, <0 behind
	float across = abs(dot(to_blade, vec2(-fwd.y, fwd.x)));
	float phase = hash21(floor(base) + vec2(3.1, 7.7)) * 6.2831853;

	float contact = 1.0 - smoothstep(sway_radius * 0.2, max(sway_radius, 1.0), d);
	/// Contact lean plus a little ongoing flutter while feet are on the blade.
	float contact_flutter = sin(TIME * wake_freq * 0.85 + phase);
	vec2 displace = fwd * contact * sway_strength * (0.85 + 0.25 * contact_flutter);

	/// After the character passes: long decaying swings (tree-like settle).
	float corridor = 1.0 - smoothstep(sway_radius * 0.45, sway_radius * 1.45, across);
	float behind = step(along, 0.0);
	float dist_behind = max(-along, 0.0);
	float t = min(dist_behind / max(spd, 14.0), 3.4);
	float envelope = behind * corridor * (1.0 - contact * 0.85) * exp(-wake_decay * t);
	float osc = sin(wake_freq * t + phase);
	displace += fwd * (envelope * osc * sway_strength * wake_boost);

	/// Wind: lean with the front, then wobble back as it passes (same settle feel).
	if (wind_gust > 0.001) {
		vec2 wdir = length(wind_dir) > 0.001 ? normalize(wind_dir) : vec2(0.7071068, -0.7071068);
		vec2 wind_push = normalize(vec2(wdir.x, wdir.y * 0.35) + vec2(0.15, -0.05));
		float gust = wind_mask_at(base);
		float along_w = dot(base, wdir);
		float passed = max(wind_front_along - along_w, 0.0);
		float wake_t = min(passed / max(wind_band * 1.1, 1.0), 3.2);
		float wake_env = exp(-wind_wake_decay * wake_t) * wind_gust;
		wake_env *= smoothstep(0.0, wind_band * 0.25, passed);
		float wake_osc = sin(wind_wake_freq * wake_t * 6.2831853 + phase);
		/// Front lean + decaying opposite swings behind the front.
		displace += wind_push * gust * wind_strength;
		displace += wind_push * wake_env * wake_osc * wind_strength * wind_wake_boost;
	}
	return displace;
}

/// Returns blade fill color rgb, or (-1,-1,-1) if no blade covers q.
vec3 blade_color_at(vec2 q) {
	float coarse = max(grass_cell_px, 2.0);
	/// Patch noise from coarse cells so clumps stay coherent.
	float patch = value_noise(floor(q / coarse) * coarse * grass_patch_scale
		+ vec2(seed * 0.13, seed * 0.29));
	/// Squash highs so thick clumps are less common than sparse ground.
	patch = pow(clamp(patch, 0.0, 1.0), max(grass_dense_rarity, 1.0));
	float local_density = mix(grass_density_min, grass_density_max, patch);
	/// Peak patches use a finer grid so they pack more blades.
	float place_cell = mix(coarse, max(coarse * 0.36, 3.0), patch);
	vec2 center_id = floor(q / place_cell);
	// Blades lean/tall enough to spill into neighbors — check a 5×5 when packed tight.
	for (int oy = -2; oy <= 2; oy++) {
		for (int ox = -2; ox <= 2; ox++) {
			vec2 cell_id = center_id + vec2(float(ox), float(oy));
			if (hash21(cell_id) >= local_density) {
				continue;
			}
			float hx = hash21(cell_id + vec2(13.7, 2.1));
			float hy = hash21(cell_id + vec2(4.3, 19.9));
			vec2 base = (cell_id + vec2(hx, clamp(hy * 0.55 + 0.35, 0.15, 0.9))) * place_cell;
			float blade_h = 4.0 + hash21(cell_id + vec2(1.7, 8.2)) * 7.0;
			float tip_lean = (hash21(cell_id + vec2(6.4, 3.3)) - 0.5) * 4.8;
			vec2 tip = vec2(base.x + tip_lean, base.y - blade_h) + blade_sway(base);
			if (dist_to_segment(q + vec2(0.5, 0.5), base, tip) < 1.3) {
				float pick = hash21(cell_id + vec2(21.5, 11.2));
				if (pick < 0.333) {
					return grass_color_a.rgb;
				}
				if (pick < 0.666) {
					return grass_color_b.rgb;
				}
				return grass_color_c.rgb;
			}
		}
	}
	return vec3(-1.0);
}

bool has_blade(vec2 q) {
	return blade_color_at(q).r >= 0.0;
}

void vertex() {
	/// Map-local pixels (matches player.position). UV spans map + border pad.
	vec2 full = map_size_px + vec2(border_pad_px * 2.0);
	world_xy = UV * full - vec2(border_pad_px);
}

void fragment() {
	vec2 p = floor(world_xy);

	// Bands run at stripe_angle_deg from horizontal (y-down: 30° ≈ 2 o'clock).
	float angle = radians(stripe_angle_deg);
	float axis = world_xy.x * sin(angle) + world_xy.y * cos(angle);
	float bend = sin(world_xy.x * stripe_bend_freq + seed * 0.31) * stripe_bend_amp
		+ sin(world_xy.y * stripe_bend_freq * 0.85 + seed * 0.19) * (stripe_bend_amp * 0.55);

	// Two-octave noise warps the boundary so stripes look like ragged grass bands.
	float n_big = value_noise(world_xy * edge_noise_scale + vec2(seed * 0.41, seed * 0.17)) * 2.0 - 1.0;
	float n_fine = value_noise(world_xy * edge_noise_fine_scale + vec2(11.3, 7.9) + seed) * 2.0 - 1.0;
	float jagged = n_big * edge_noise_amp + n_fine * edge_noise_fine_amp;
	axis += jagged / max(stripe_freq, 0.001);

	float phase = axis * stripe_freq + bend;
	float wave01 = 0.5 + 0.5 * sin(phase);
	// thickness = duty cycle. Cap so the base color always remains between bands.
	float duty = clamp(stripe_thickness, 0.0, 0.9);
	float edge = 1.0 - duty;
	float soft = clamp(stripe_edge_soft, 0.0, 0.45);
	float stripe_mask = smoothstep(edge - soft, edge + soft, wave01);

	float alt_dark = mod(floor(phase / TAU), 2.0);
	vec3 dark_a = base_color.rgb;
	vec3 dark_b = base_color.rgb * 0.95;
	vec3 col = mix(mix(dark_a, dark_b, alt_dark), stripe_color.rgb, stripe_mask);

	/// Skip seeded grass blades when density is disabled (keeps base/stripes only).
	if (grass_density_max > 0.001) {
		vec3 blade = blade_color_at(p);
		if (blade.r >= 0.0) {
			// Darker outline on exposed top / left / right edges; leave bottom soft.
			bool outline = !has_blade(p + vec2(0.0, -1.0))
				|| !has_blade(p + vec2(-1.0, 0.0))
				|| !has_blade(p + vec2(1.0, 0.0));
			col = outline ? blade * grass_outline_darken : blade;
		}
	}

	/// Soft noisy rim: grass → outer dirt (#897b5a), slightly translucent.
	vec2 half_map = map_size_px * 0.5;
	vec2 d_box = abs(world_xy - half_map) - half_map;
	float sd = max(d_box.x, d_box.y); /// <0 inside map, >0 outside
	/// Extra high-frequency octaves for small grass-strip-like teeth.
	float n_tooth = value_noise(p * border_tooth_scale + vec2(seed * 0.63, 19.7)) * 2.0 - 1.0;
	float n_tooth2 = value_noise(p * (border_tooth_scale * 2.1) + vec2(3.1, seed * 0.29)) * 2.0 - 1.0;
	float rim_n = n_big * border_noise_amp
		+ n_fine * (border_noise_amp * 0.55)
		+ n_tooth * border_tooth_amp
		+ n_tooth2 * (border_tooth_amp * 0.45);
	sd += rim_n;
	float blur = max(border_blur_px, 0.001);
	/// Fairly hard falloff so the bigger teeth stay obvious.
	float outer_m = smoothstep(-blur, blur * 0.25, sd);
	outer_m = clamp(outer_m, 0.0, 1.0);
	/// Darken soon after leaving the grass so the fade stays in camera view.
	float darken_span = max(outer_darken_distance_px, 1.0);
	float deep = smoothstep(-blur * 0.35, darken_span, sd);
	deep = clamp(deep, 0.0, 1.0);
	vec3 out_near = outer_color.rgb;
	vec3 out_far = outer_color.rgb * clamp(outer_edge_darken, 0.0, 1.0);
	vec3 out_rgb = mix(out_near, out_far, deep);
	float out_a = clamp(outer_color.a, 0.0, 1.0);
	/// Far rim goes fully opaque so it matches the hub backdrop color.
	float rim_a = mix(out_a, 1.0, deep);
	vec3 blended = mix(col, out_rgb, outer_m * mix(out_a, 1.0, deep * 0.5));
	float alpha = mix(1.0, rim_a, outer_m);
	COLOR = vec4(blended, alpha);
}
