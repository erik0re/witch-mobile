shader_type canvas_item;
render_mode unshaded;

/// Procedural forest filler: solid base, diagonal sin-wave stripes, seeded grass blades.

uniform vec4 base_color : source_color = vec4(0.4, 0.733333, 0.415686, 1.0); // #66bb6a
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
/// Foot-contact radius in map pixels (~character feet / one tile).
uniform float sway_radius = 12.0;
uniform float sway_strength = 5.5;
/// Wake spring: higher decay = settles faster; higher freq = quicker wobble.
uniform float wake_decay = 3.4;
uniform float wake_freq = 13.0;
uniform float wake_boost = 1.2;

uniform float seed = 17.0;
/// World-space frequency of the diagonal stripe wave (lower = wider stripes).
uniform float stripe_freq = 0.014;
/// Fraction of each wave cycle painted as stripe (0..1). Keep under ~0.9 so base shows.
uniform float stripe_thickness = 0.55;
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
uniform float grass_density_min = 0.00;
uniform float grass_density_max = 1.0;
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

	float contact = 1.0 - smoothstep(sway_radius * 0.2, max(sway_radius, 1.0), d);
	/// While standing/walking on the blade: tip leans along movement.
	vec2 displace = fwd * contact * sway_strength;

	/// After the character passes: spring back and wobble out.
	float corridor = 1.0 - smoothstep(sway_radius * 0.4, sway_radius * 1.2, across);
	float behind = step(along, 0.0);
	float dist_behind = max(-along, 0.0);
	float t = min(dist_behind / max(spd, 18.0), 1.7);
	float phase = hash21(floor(base) + vec2(3.1, 7.7)) * 6.2831853;
	float envelope = behind * corridor * (1.0 - contact * 0.9) * exp(-wake_decay * t);
	float osc = sin(wake_freq * t + phase);
	displace += fwd * (envelope * osc * sway_strength * wake_boost);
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
	/// Map-local pixels (matches player.position). UV spans the full filler quad.
	world_xy = UV * map_size_px;
}

void fragment() {
	vec2 p = floor(world_xy);

	// Bands run at stripe_angle_deg from horizontal (y-down: 30° ≈ 2 o'clock).
	float angle = radians(stripe_angle_deg);
	float axis = p.x * sin(angle) + p.y * cos(angle);
	float bend = sin(p.x * stripe_bend_freq + seed * 0.31) * stripe_bend_amp
		+ sin(p.y * stripe_bend_freq * 0.85 + seed * 0.19) * (stripe_bend_amp * 0.55);

	// Two-octave noise warps the boundary so stripes look like ragged grass bands.
	float n_big = value_noise(p * edge_noise_scale + vec2(seed * 0.41, seed * 0.17)) * 2.0 - 1.0;
	float n_fine = value_noise(p * edge_noise_fine_scale + vec2(11.3, 7.9) + seed) * 2.0 - 1.0;
	float jagged = n_big * edge_noise_amp + n_fine * edge_noise_fine_amp;
	axis += jagged / max(stripe_freq, 0.001);

	float wave01 = 0.5 + 0.5 * sin(axis * stripe_freq + bend);
	// thickness = duty cycle. Cap so the base color always remains between bands.
	float duty = clamp(stripe_thickness, 0.0, 0.9);
	float edge = 1.0 - duty;
	// Hard step keeps pixel-art toothiness from the noise (soft edges would blur it away).
	float stripe_mask = step(edge, wave01);

	vec3 col = mix(base_color.rgb, stripe_color.rgb, stripe_mask);

	vec3 blade = blade_color_at(p);
	if (blade.r >= 0.0) {
		// Darker outline on exposed top / left / right edges; leave bottom soft.
		bool outline = !has_blade(p + vec2(0.0, -1.0))
			|| !has_blade(p + vec2(-1.0, 0.0))
			|| !has_blade(p + vec2(1.0, 0.0));
		col = outline ? blade * grass_outline_darken : blade;
	}

	COLOR = vec4(col, 1.0);
}
