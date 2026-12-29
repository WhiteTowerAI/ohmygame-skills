shader_type canvas_item;
render_mode unshaded;

// Archival paper canvas backdrop for Afterbloom 2:1 Isometric Floating Diorama.
// Pure paper background with ZERO mountains:
//   - Day:   warm archival rice paper (#FBF7EA center -> #F4EDD9 radial edge)
//   - Dusk:  golden apricot paper (#F2DEC0 center -> #E6CEAA radial edge)
//   - Night: starry blueprint indigo (#1E2538 center -> #171D2E radial edge)
//            with crisp pixel-snapped cream stars and crescent moon in upper sky
//   - Cream Paper Lock (cream_paper_lock > 0.5): keeps warm cream paper even at Dusk/Night.

uniform float day_t : hint_range(0.0, 1.0) = 0.0;
uniform float dusk_amount : hint_range(0.0, 1.0) = 0.0;
uniform float night_amount : hint_range(0.0, 1.0) = 0.0;
uniform float cream_paper_lock : hint_range(0.0, 1.0) = 0.0;
uniform float time_sec = 0.0;
uniform vec2 viewport_size = vec2(1280.0, 720.0);
uniform float pixel_scale : hint_range(1.0, 4.0) = 2.0;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

vec2 hash22(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.xx + p3.yz) * p3.zy);
}

float star_mask(vec2 px, vec2 v_size, float t) {
	vec2 uv_px = (px + 0.5) / v_size;
	// Upper 58% sky margin only, keeping clear of corner ticks and top HUD titles.
	if (uv_px.y < 0.045 || uv_px.y > 0.58) {
		return 0.0;
	}
	if (uv_px.x < 0.04 || uv_px.x > 0.96) {
		return 0.0;
	}
	if (uv_px.y < 0.185 && uv_px.x < 0.30) {
		return 0.0;
	}
	if (uv_px.y < 0.195 && uv_px.x > 0.785) {
		return 0.0;
	}

	float cell_size = 20.0;
	vec2 cell = floor(px / cell_size);
	vec2 rnd = hash22(cell + vec2(17.0, 43.0));
	if (rnd.x < 0.45) {
		return 0.0;
	}

	vec2 star_pos = cell * cell_size + floor(vec2(3.0) + rnd * (cell_size - 6.0));
	vec2 d = abs(px - star_pos);
	float manhattan = d.x + d.y;

	float phase = hash12(cell + vec2(91.0, 13.0)) * 6.2831853;
	float speed = 0.85 + hash12(cell + vec2(5.0, 77.0)) * 1.15;
	float twinkle = 0.68 + 0.32 * sin(t * speed + phase);

	// Mix of crisp 1px dot stars and 3px plus-stars.
	float is_plus = step(0.76, rnd.y);
	float dot_hit = step(manhattan, 0.1);
	float arm_hit = step(manhattan, 1.1) * (1.0 - dot_hit);

	// Fade density gently near the lower sky margin.
	float horizon_fade = 1.0 - smoothstep(0.46, 0.58, uv_px.y);
	float shape = max(dot_hit, is_plus * arm_hit * 0.62);
	return shape * twinkle * horizon_fade;
}

vec2 crescent_moon_mask(vec2 px, vec2 v_size) {
	// Tucked cleanly in the unobstructed upper-right indigo sky pocket between island and clock.
	vec2 center = floor(v_size * vec2(0.74, 0.16));
	vec2 rel = px - center;

	float outer_r = 14.8;
	float inner_r = 12.6;
	vec2 cutout_offset = vec2(-5.4, -2.7);

	float d_outer = length(rel);
	float d_inner = length(rel - cutout_offset);

	float body = step(d_outer, outer_r) * step(inner_r, d_inner);
	// Soft inner rim cue on the lit crescent edge.
	float edge_shade = step(outer_r - 1.5, d_outer) * body;
	// Subtle nocturnal halo around crescent.
	float halo = (1.0 - smoothstep(outer_r - 1.0, outer_r + 14.0, d_outer)) * (1.0 - body);
	return vec2(body * (1.0 - 0.12 * edge_shade), halo);
}

void fragment() {
	vec2 safe_vp = max(viewport_size, vec2(1.0));
	vec2 uv = UV;

	// Support either explicit dusk_amount/night_amount OR unified day_t (0=Day, 0.5=Dusk, 1=Night).
	// When explicit dusk_amount or night_amount is active, use them directly so Dawn transitions
	// (night_amount -> 0 while dusk_amount ~0.62..0.72) never suffer a single-frame auto_dusk spike.
	bool has_explicit = (dusk_amount > 0.0001 || night_amount > 0.0001);
	float auto_dusk = clamp(1.0 - abs(day_t - 0.5) * 2.0, 0.0, 1.0) * smoothstep(0.0, 0.02, day_t) * (1.0 - smoothstep(0.98, 1.0, day_t));
	float auto_night = clamp((day_t - 0.5) * 2.0, 0.0, 1.0);
	float eff_dusk = clamp(has_explicit ? dusk_amount : auto_dusk, 0.0, 1.0);
	float eff_night = clamp(has_explicit ? night_amount : auto_night, 0.0, 1.0);

	float lock_inv = 1.0 - clamp(cream_paper_lock, 0.0, 1.0);
	float paper_dusk = eff_dusk * lock_inv;
	float paper_night = eff_night * lock_inv;

	// Palette-locked archival paper gradients.
	vec3 day_center = vec3(0.9843, 0.9686, 0.9176);   // #FBF7EA
	vec3 day_edge   = vec3(0.9569, 0.9294, 0.8510);   // #F4EDD9

	vec3 dusk_center = vec3(0.9490, 0.8706, 0.7529);  // #F2DEC0
	vec3 dusk_edge   = vec3(0.9020, 0.8078, 0.6667);  // #E6CEAA

	vec3 night_center = vec3(0.1176, 0.1451, 0.2196); // #1E2538
	vec3 night_edge   = vec3(0.0902, 0.1137, 0.1804); // #171D2E

	vec2 aspect_uv = (uv - vec2(0.5)) * vec2(safe_vp.x / max(safe_vp.y, 1.0), 1.0);
	float radial = clamp(length(aspect_uv) * 1.15, 0.0, 1.0);
	float vig = smoothstep(0.18, 1.0, radial);

	vec3 col = mix(day_center, day_edge, vig);
	if (paper_dusk > 0.001) {
		col = mix(col, mix(dusk_center, dusk_edge, vig), paper_dusk);
	}
	if (paper_night > 0.001) {
		col = mix(col, mix(night_center, night_edge, vig), paper_night);
	}

	// Subtle woven archival rice-paper grain (gentle horizontal + vertical fiber + fine tooth).
	vec2 frag_px = uv * safe_vp;
	float h_fiber = sin(frag_px.y * 0.75 + sin(frag_px.x * 0.06) * 1.4) * 0.5 + 0.5;
	float v_fiber = sin(frag_px.x * 0.55 + cos(frag_px.y * 0.05) * 1.2) * 0.5 + 0.5;
	float tooth = hash12(floor(frag_px * 0.5)) - 0.5;
	float grain = ((h_fiber * 0.55 + v_fiber * 0.45) - 0.5) * 0.011 + tooth * 0.012;
	float grain_scale = mix(1.0, 0.55, paper_night);
	col += vec3(grain * grain_scale, grain * grain_scale * 0.94, grain * grain_scale * 0.82);

	// Starry Indigo Blueprint Night: crisp pixel-snapped cream stars + delicate crescent moon.
	float night_sky = smoothstep(0.15, 0.85, paper_night);
	if (night_sky > 0.001) {
		float p_scale = max(1.0, floor(pixel_scale + 0.5));
		vec2 v_size = floor(safe_vp / p_scale);
		vec2 px = floor(frag_px / p_scale);

		vec3 cream_star = vec3(0.9843, 0.9569, 0.8627); // #FBF4DC
		vec3 moon_warm  = vec3(0.9922, 0.9647, 0.8706); // warm luminous cream

		vec2 moon = crescent_moon_mask(px, v_size);
		float star = star_mask(px, v_size, time_sec);

		// Keep stars from overlapping inside the moon halo core.
		star *= (1.0 - step(0.25, moon.y));

		col += moon_warm * (moon.y * 0.065 * night_sky);
		col = mix(col, cream_star, clamp(star * night_sky, 0.0, 1.0));
		col = mix(col, moon_warm, clamp(moon.x * night_sky, 0.0, 1.0));
	}

	COLOR = vec4(clamp(col, 0.0, 1.0), 1.0);
}
