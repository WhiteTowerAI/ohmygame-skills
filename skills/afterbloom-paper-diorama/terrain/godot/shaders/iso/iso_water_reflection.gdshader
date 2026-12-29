shader_type canvas_item;
render_mode unshaded;

// Original Reedlight + Rivervale serene cerulean water & deep glassy pixel reflections shader
// extended with Step 14C shore-inward crystal ice freeze and 2:1 GPU wave ripple ring contours.
// 100% backward-compatible with Stage 0 iso_diorama_sample.tscn when has_ice_map < 0.5 and has_wave < 0.5.

uniform sampler2D river_mask : filter_nearest, hint_default_black;
uniform sampler2D sediment_tex : filter_linear, repeat_disable, hint_default_black;
uniform bool has_sediment = false;
uniform int sediment_rotation = 0;
uniform float sediment_lift = 0.0;
uniform sampler2D reflection_tex : filter_nearest, hint_default_transparent;
uniform vec2 canvas_size = vec2(512.0, 320.0);
uniform float time_sec = 0.0;
uniform float dusk_amount : hint_range(0.0, 1.0) = 0.0;
uniform float night_amount : hint_range(0.0, 1.0) = 0.0;
uniform float rain_amount : hint_range(0.0, 1.0) = 0.0;
uniform vec4 point_lights[8];
uniform int point_light_count = 0;
uniform vec4 water_shimmer_anchors[4];
uniform int water_shimmer_count = 0;

// Dynamic gusting wind water ripple uniforms (default 0.0 so calm water stays serene Reedlight mirror).
uniform float wind_strength : hint_range(0.0, 1.0) = 0.0;
uniform vec2 wind_dir = vec2(0.92, 0.39);
uniform float wind_wave_phase = 0.0;

// Shore-inward ice freeze uniforms (default off for 100% Stage 0 & unfrozen parity).
uniform sampler2D ice_map : filter_nearest, hint_default_black;
uniform float has_ice_map : hint_range(0.0, 1.0) = 0.0;
uniform float freeze_amount : hint_range(0.0, 1.0) = 0.0;
uniform float ice_max_dist = 52.0;
uniform float ice_dist_scale = 4.0;
uniform int ice_snow_stage = 0;
uniform vec3 ice_tones[5];

// GPU 2:1 wave simulation uniforms (IsoWaterWaveSim ping-pong output; default off).
uniform sampler2D wave_tex : filter_nearest, repeat_disable, hint_default_black;
uniform float has_wave : hint_range(0.0, 1.0) = 0.0;
uniform vec2 wave_origin = vec2(0.0);
uniform vec2 wave_size = vec2(512.0, 288.0);

// Optional rotation-aware water/ice lookup (all default off for 100% Stage 0 & rot_index == 0 parity).
uniform int water_rot_index = 0;
uniform float water_world_remap : hint_range(0.0, 1.0) = 0.0;
uniform vec2 water_world_origin = vec2(0.0);
uniform vec2 water_world_size = vec2(512.0, 320.0);
uniform float water_logical_mode : hint_range(0.0, 1.0) = 0.0;
uniform vec2 water_grid_size = vec2(96.0, 96.0);
uniform float water_y_offset = 0.0;
uniform float has_reflection : hint_range(0.0, 1.0) = 1.0;

// When provided, sample a single world-aligned mirror across neighbouring
// water plates. The Valley's original reflection texture uses local UVs.
uniform vec4 mirror_region = vec4(0.0);
uniform bool local_river_optics = false;
varying vec2 v_world_pos;

const float WAVE_ZERO = 128.0 / 255.0;
const float WAVE_HALF = 127.0 / 255.0;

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

float smooth_noise_2d(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash12(i);
	float b = hash12(i + vec2(1.0, 0.0));
	float c = hash12(i + vec2(0.0, 1.0));
	float d = hash12(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

vec3 get_ice_tone(int idx) {
	int k = clamp(idx, 0, 4);
	// Use caller-provided ice_tones if initialized; otherwise Afterbloom cerulean-crystal ramp (zero #FFFFFF).
	if (ice_tones[4].r + ice_tones[4].g + ice_tones[4].b > 0.01) {
		return ice_tones[k];
	}
	if (k == 0) {
		return vec3(0.2314, 0.4275, 0.5333); // #3B6D88
	} else if (k == 1) {
		return vec3(0.3451, 0.5608, 0.6588); // #588FA8
	} else if (k == 2) {
		return vec3(0.5176, 0.7176, 0.7961); // #84B7CB
	} else if (k == 3) {
		return vec3(0.7216, 0.8627, 0.9098); // #B8DCE8
	}
	return vec3(0.8941, 0.9490, 0.9608);     // #E4F2F5
}

vec2 unrotate_iso_world(vec2 wp, int rot_idx) {
	if (rot_idx == 1) {
		return vec2(wp.y * 2.0, -wp.x * 0.5);
	} else if (rot_idx == 2) {
		return vec2(-wp.x, -wp.y);
	} else if (rot_idx == 3) {
		return vec2(-wp.y * 2.0, wp.x * 0.5);
	}
	return wp;
}

vec2 world_to_rotated_mask_uv(vec2 wp_screen) {
	vec2 wp0 = unrotate_iso_world(wp_screen - vec2(0.0, water_y_offset), water_rot_index);
	if (water_logical_mode > 0.5) {
		float u = wp0.x / 16.0;
		float v = wp0.y / 8.0;
		float dx = 0.5 * (v + u);
		float dz = 0.5 * (v - u);
		vec2 gsize = max(water_grid_size, vec2(1.0));
		vec2 c = (gsize - vec2(1.0)) * 0.5;
		return vec2(dx + c.x + 0.5, dz + c.y + 0.5) / gsize;
	}
	return (wp0 - water_world_origin) / max(water_world_size, vec2(1.0));
}

bool is_open_water_uv(vec2 uv, float front, float dist_scale_safe) {
	if (uv.x < 0.0 || uv.y < 0.0 || uv.x > 1.0 || uv.y > 1.0) {
		return false;
	}
	if (texture(river_mask, uv).a < 0.5) {
		return false;
	}
	vec4 n = texture(ice_map, uv);
	return n.a > 0.0 && !(round(n.r * 255.0) / dist_scale_safe < front);
}

bool is_water_at_world(vec2 wp_screen) {
	vec2 m_uv = world_to_rotated_mask_uv(wp_screen);
	if (m_uv.x < 0.0 || m_uv.y < 0.0 || m_uv.x > 1.0 || m_uv.y > 1.0) {
		return false;
	}
	return texture(river_mask, m_uv).a >= 0.5;
}

bool is_open_water_world(vec2 wp_screen, float front, float dist_scale_safe) {
	return is_open_water_uv(world_to_rotated_mask_uv(wp_screen), front, dist_scale_safe);
}

float fetch_ice_dist_texel(vec2 ti, vec2 map_sz, vec2 inv_sz, float dist_scale_safe) {
	if (ti.x < 0.0 || ti.y < 0.0 || ti.x >= map_sz.x || ti.y >= map_sz.y) {
		return 0.0;
	}
	vec4 s = texture(ice_map, (ti + 0.5) * inv_sz);
	if (s.a < 0.5) {
		return 0.0;
	}
	return round(s.r * 255.0) / dist_scale_safe;
}

float sample_logical_ice_dist_smooth(vec2 m_uv, float dist_scale_safe) {
	vec2 map_sz = max(vec2(textureSize(ice_map, 0)), vec2(1.0));
	vec2 inv_sz = 1.0 / map_sz;
	vec2 tc = m_uv * map_sz - 0.5;
	vec2 f = fract(tc);
	vec2 base = floor(tc);
	float d00 = fetch_ice_dist_texel(base, map_sz, inv_sz, dist_scale_safe);
	float d10 = fetch_ice_dist_texel(base + vec2(1.0, 0.0), map_sz, inv_sz, dist_scale_safe);
	float d01 = fetch_ice_dist_texel(base + vec2(0.0, 1.0), map_sz, inv_sz, dist_scale_safe);
	float d11 = fetch_ice_dist_texel(base + vec2(1.0, 1.0), map_sz, inv_sz, dist_scale_safe);
	return mix(mix(d00, d10, f.x), mix(d01, d11, f.x), f.y);
}

float eval_logical_organic_dist(vec2 wp_screen, float dist_scale_safe) {
	vec2 m_uv = world_to_rotated_mask_uv(wp_screen);
	float d_sm = sample_logical_ice_dist_smooth(m_uv, dist_scale_safe);
	vec2 p0 = floor(unrotate_iso_world(wp_screen - vec2(0.0, water_y_offset), water_rot_index));
	float w_med = smooth_noise_2d(p0 * 0.14 + vec2(11.3, 7.1)) * 2.0 - 1.0;
	float w_fine = smooth_noise_2d(p0 * 0.36 + vec2(29.7, 43.2)) * 2.0 - 1.0;
	return max(0.1, d_sm + w_med * 1.9 + w_fine * 0.9);
}

bool is_logical_open_water_world(vec2 wp_screen, float front, float dist_scale_safe) {
	if (!is_water_at_world(wp_screen)) {
		return false;
	}
	return eval_logical_organic_dist(wp_screen, dist_scale_safe) >= front;
}

float sample_wave_h(vec2 wp) {
	vec2 lp = wp - wave_origin;
	if (lp.x < 0.0 || lp.y < 0.0 || lp.x >= wave_size.x || lp.y >= wave_size.y) {
		return 0.0;
	}
	float r = texture(wave_tex, (lp + 0.5) / max(wave_size, vec2(1.0))).r;
	return clamp((r - WAVE_ZERO) / WAVE_HALF, -1.0, 1.0);
}

vec3 eval_point_lights(vec2 wp) {
	int count = clamp(point_light_count, 0, 8);
	if (count <= 0) {
		return vec3(0.0);
	}
	vec3 light_accum = vec3(0.0);
	for (int i = 0; i < 8; i++) {
		if (i >= count) {
			break;
		}
		vec4 pl = point_lights[i];
		float intensity = pl.w;
		if (intensity <= 0.001) {
			continue;
		}
		vec2 lp = pl.xy;
		float radius = max(pl.z, 1.0);
		vec2 d = wp - lp;
		vec2 d_iso = vec2(d.x, d.y * 1.46);
		float dist_sq = dot(d_iso, d_iso);
		if (dist_sq >= radius * radius) {
			continue;
		}
		float dist = sqrt(dist_sq);
		float norm_d = clamp(1.0 - dist / radius, 0.0, 1.0);
		float att = norm_d * norm_d * (1.60 - 0.60 * norm_d);
		vec3 lcol = mix(vec3(0.95, 0.38, 0.06), vec3(1.00, 0.64, 0.14), smoothstep(0.0, 0.46, att));
		lcol = mix(lcol, vec3(1.00, 0.80, 0.28), smoothstep(0.54, 0.94, att));
		light_accum += lcol * (att * intensity);
	}
	float max_l = max(light_accum.r, max(light_accum.g, light_accum.b));
	return light_accum / (1.0 + max_l * 0.72);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec2 tex_size = max(canvas_size, vec2(16.0, 16.0));
	bool use_rotated = (water_world_remap > 0.5 || water_logical_mode > 0.5);
	vec2 mask_uv = UV;
	if (use_rotated) {
		if (water_logical_mode > 0.5 && texture(TEXTURE, UV).a < 0.5) {
			discard;
		}
		mask_uv = world_to_rotated_mask_uv(v_world_pos);
		if (mask_uv.x < 0.0 || mask_uv.y < 0.0 || mask_uv.x > 1.0 || mask_uv.y > 1.0) {
			discard;
		}
	}
	vec4 m_sample = texture(river_mask, mask_uv);
	if (m_sample.a < 0.5) {
		discard;
	}

	// Run surface motion in world pixels. UV restarts on every slab.
	// Mask sampling always stays in that slab's local coordinates.
	bool live_water = mirror_region.z > 0.0 || local_river_optics;
	vec2 mask_px = floor(UV * tex_size);
	vec2 px = (use_rotated || live_water) ? floor(v_world_pos) : mask_px;
	vec2 inv_tex = 1.0 / tex_size;
	float dusk_w = clamp(dusk_amount, 0.0, 1.0);
	float night_w = clamp(night_amount, 0.0, 1.0);
	float rain_w = clamp(rain_amount, 0.0, 1.0);
	float wind_w = clamp(wind_strength, 0.0, 1.0);

	// Check shore-inward ice freeze front (completely bypassed when has_ice_map < 0.5 or freeze_amount <= 0.001).
	vec4 im = vec4(0.0);
	float dist_scale_safe = 1.0;
	float front = 0.0;
	float d_ice = 0.0;
	float d_smooth_log = 0.0;
	vec2 p0_log = vec2(0.0);
	bool is_frozen = false;
	if (has_ice_map > 0.5 && freeze_amount > 0.001) {
		dist_scale_safe = max(ice_dist_scale, 0.25);
		front = freeze_amount * (ice_max_dist + 3.0);
		if (water_logical_mode > 0.5) {
			p0_log = floor(unrotate_iso_world(v_world_pos - vec2(0.0, water_y_offset), water_rot_index));
			d_smooth_log = sample_logical_ice_dist_smooth(mask_uv, dist_scale_safe);
			float w_med = smooth_noise_2d(p0_log * 0.14 + vec2(11.3, 7.1)) * 2.0 - 1.0;
			float w_fine = smooth_noise_2d(p0_log * 0.36 + vec2(29.7, 43.2)) * 2.0 - 1.0;
			d_ice = max(0.1, d_smooth_log + w_med * 1.9 + w_fine * 0.9);
			is_frozen = (d_ice < front);
		} else {
			im = texture(ice_map, mask_uv);
			d_ice = round(im.r * 255.0) / dist_scale_safe;
			is_frozen = (im.a > 0.0 && d_ice < front);
		}
	}

	// =========================================================================
	// BRANCH A: FROZEN CRYSTAL ICE (Zero ripples, zero wind crests, motionless under-ice reflections)
	// =========================================================================
	if (is_frozen) {
		int k = 2;
		bool is_glare = false;
		bool is_crack = false;
		bool has_drift = false;
		if (water_logical_mode > 0.5) {
			float depth_norm = clamp(d_smooth_log / max(ice_max_dist, 12.0), 0.0, 1.0);
			float facet_n = smooth_noise_2d(p0_log * 0.18 + vec2(3.7, 19.4)) * 0.65 + hash12(p0_log + vec2(5.1, 13.7)) * 0.35;
			float tone_v = mix(3.15, 1.25, smoothstep(0.05, 0.72, depth_norm)) + (facet_n - 0.5) * 1.10;
			k = clamp(int(round(tone_v)), 1, 3);

			float big_n = smooth_noise_2d(p0_log * 0.12 + vec2(41.2, 17.8));
			float fine_n = hash12(p0_log + vec2(73.1, 29.4));
			float drift_score = 0.55 * depth_norm + 0.35 * big_n + 0.10 * fine_n;
			int ss = (drift_score < 0.20) ? 1 : ((drift_score < 0.38) ? 2 : ((drift_score < 0.58) ? 3 : 0));
			has_drift = (ss > 0 && ss <= ice_snow_stage);

			float sl = p0_log.x - 2.0 * p0_log.y;
			is_glare = (d_smooth_log > 3.0) && (mod(sl, 48.0) < 1.8 || mod(sl + 6.0, 48.0) < 0.9);

			if (freeze_amount > 0.80 && d_smooth_log > 5.0) {
				float crack_n = abs(smooth_noise_2d(p0_log * 0.22 + vec2(61.3, 83.7)) - 0.5);
				float crack_thresh = 0.016 * clamp((freeze_amount - 0.80) / 0.20, 0.0, 1.0);
				is_crack = (crack_n < crack_thresh) && (smooth_noise_2d(p0_log * 0.06 + vec2(17.0, 91.0)) > 0.52);
			}
		} else {
			k = clamp(int(round(im.g * 255.0)), 0, 4);
			int b_val = int(round(im.b * 255.0));
			int a_val = int(round(im.a * 255.0));
			is_glare = (b_val >= 128);
			is_crack = (a_val < 255 && freeze_amount > 0.80 && (freeze_amount - 0.80) / 0.20 >= (float(a_val) - 200.0) / 50.0);
			int ss = b_val % 128;
			has_drift = (ss > 0 && ss <= ice_snow_stage);
		}

		vec3 col = get_ice_tone(k);
		vec3 up_col = get_ice_tone(min(k + 1, 4));

		// Apply precedence strictly: drift > crack > glare > freeze rim > base tone.
		// Skips the 4-neighbor open-water rim fetches whenever glare, crack, or drift overrides col.
		if (has_drift) {
			col = mix(up_col, vec3(0.9176, 0.9373, 0.9373), 0.68);
		} else if (is_crack) {
			col = get_ice_tone(1);
		} else if (is_glare) {
			col = up_col;
		} else if (freeze_amount < 0.98 && d_ice > 1.5) {
			bool near_open = false;
			if (water_logical_mode > 0.5) {
				near_open =
					is_logical_open_water_world(v_world_pos + vec2(1.0, 0.0), front, dist_scale_safe) ||
					is_logical_open_water_world(v_world_pos + vec2(-1.0, 0.0), front, dist_scale_safe) ||
					is_logical_open_water_world(v_world_pos + vec2(0.0, 1.0), front, dist_scale_safe) ||
					is_logical_open_water_world(v_world_pos + vec2(0.0, -1.0), front, dist_scale_safe);
			} else if (use_rotated) {
				near_open =
					is_open_water_world(v_world_pos + vec2(1.0, 0.0), front, dist_scale_safe) ||
					is_open_water_world(v_world_pos + vec2(-1.0, 0.0), front, dist_scale_safe) ||
					is_open_water_world(v_world_pos + vec2(0.0, 1.0), front, dist_scale_safe) ||
					is_open_water_world(v_world_pos + vec2(0.0, -1.0), front, dist_scale_safe);
			} else {
				near_open =
					is_open_water_uv(UV + vec2(inv_tex.x, 0.0), front, dist_scale_safe) ||
					is_open_water_uv(UV - vec2(inv_tex.x, 0.0), front, dist_scale_safe) ||
					is_open_water_uv(UV + vec2(0.0, inv_tex.y), front, dist_scale_safe) ||
					is_open_water_uv(UV - vec2(0.0, inv_tex.y), front, dist_scale_safe);
			}
			if (near_open) {
				col = get_ice_tone(4);
			}
		}

		// Faint motionless under-ice reflection (wave_px == 0.0, sampled at un-waved UV).
		if (!is_crack && has_reflection > 0.5) {
			vec2 ice_uv = mirror_region.z > 0.0 ? (v_world_pos - mirror_region.xy) / mirror_region.zw : UV;
			vec4 refl_still = texture(reflection_tex, clamp(ice_uv,vec2(0.0),vec2(1.0)));
			if (refl_still.a > 0.08) {
				float r_lum = dot(refl_still.rgb, vec3(0.299, 0.587, 0.114));
				vec3 under_refl = mix(vec3(r_lum), refl_still.rgb, 0.45) * vec3(0.45, 0.62, 0.78);
				float under_w = (has_drift ? 0.08 : 0.24) * refl_still.a;
				col = mix(col, under_refl, under_w);
			}
		}

		// Day / Dusk / Night / Rain atmospheric grading for frozen ice.
		vec3 lit_ice = col * vec3(0.985, 1.00, 1.01);
		if (dusk_w > 0.001) {
			vec3 ice_dusk = col * mix(vec3(0.68, 0.56, 0.70), vec3(1.12, 0.82, 0.64), has_drift ? 0.72 : 0.56);
			lit_ice = mix(lit_ice, ice_dusk, dusk_w);
		}
		if (night_w > 0.001) {
			vec3 ice_night = col * mix(vec3(0.28, 0.38, 0.58), vec3(0.36, 0.47, 0.68), is_glare ? 0.85 : 0.40);
			lit_ice = mix(lit_ice, ice_night, night_w);
		}
		if (rain_w > 0.001) {
			lit_ice = mix(lit_ice, lit_ice * vec3(0.84, 0.89, 0.96), rain_w * 0.42);
		}

		// Warm honey-amber lantern pools illuminating frozen ice & shore snowdrifts at Dusk/Night.
		if (point_light_count > 0) {
			vec3 lamp = eval_point_lights(v_world_pos);
			float lamp_mag = max(lamp.r, max(lamp.g, lamp.b));
			if (lamp_mag > 0.001) {
				if (night_w > 0.01) {
					float cool_suppress = smoothstep(0.04, 0.45, lamp_mag) * 0.88 * night_w;
					lit_ice = mix(lit_ice, lit_ice * vec3(1.14, 0.86, 0.42), cool_suppress);
				}
				float ice_luma = dot(col, vec3(0.299, 0.587, 0.114));
				vec3 warm_ice_refl = mix(col, vec3(ice_luma), has_drift ? 0.35 : 0.72);
				float sheen = has_drift ? 1.15 : (is_glare ? 1.44 : 1.28);
				lit_ice += warm_ice_refl * lamp * sheen + lamp * vec3(0.24, 0.13, 0.025);
			}
		}

		float ice_alpha = has_drift ? 0.97 : 0.92;
		COLOR = vec4(clamp(lit_ice, 0.0, 1.0), ice_alpha);
	} else {
		// =========================================================================
		// BRANCH B: UNFROZEN OPEN WATER (Original Reedlight Water + Reflections + GPU Wave Sim)
		// =========================================================================

		// Coherent travelling wind-gust envelope across the river (exact 0.0 in calm water).
		vec2 wdir = vec2(0.92, 0.39);
		float w_gust = 0.0;
		if (wind_w > 0.01) {
			wdir = normalize(wind_dir + vec2(0.0001, 0.0));
			w_gust = clamp(wind_w * (0.68 + 0.32 * sin(dot(v_world_pos, wdir) * 0.025 - wind_wave_phase)), 0.0, 1.0);
		}

		// Sample 2:1 GPU wave simulation at this pixel + 4 cardinal neighbors only when contour threshold can trigger.
		float h_wave = 0.0;
		float h_l = 0.0;
		float h_r = 0.0;
		float h_u = 0.0;
		float h_d = 0.0;
		bool wave_contour_cand = false;
		if (has_wave > 0.5) {
			vec2 wp = floor(v_world_pos);
			h_wave = sample_wave_h(wp);
			if (h_wave > 0.032 || h_wave < -0.024) {
				wave_contour_cand = true;
				h_l = sample_wave_h(wp + vec2(-1.0, 0.0));
				h_r = sample_wave_h(wp + vec2(1.0, 0.0));
				h_u = sample_wave_h(wp + vec2(0.0, -1.0));
				h_d = sample_wave_h(wp + vec2(0.0, 1.0));
			}
		}

		// The baked distance-to-shore field is continuous across slab borders.
		// Here it estimates optical depth only. Ice still owns the liquid mask.
		float bank_distance = 96.0;
		if (live_water && has_ice_map > 0.5 && water_logical_mode < 0.5) {
			vec4 bed = freeze_amount > 0.001 ? im : texture(ice_map, mask_uv);
			bank_distance = bed.r * (255.0 / max(0.25, ice_dist_scale));
		}
		// Vary the width of the underwater shelf, keeping the contact edge fixed.
		float shelf = 0.5+0.5*sin(px.x*0.046 + 1.6*sin(px.y*0.11)+px.y*0.033);
		float shoal = 1.0 - smoothstep(0.0,16.0+17.0*shelf,bank_distance);
		float channel = smoothstep(18.0,92.0,bank_distance);

		// 1. Crisp 1 px pixel-snapped horizontal sine-wave distortion sampling live flipped reflections.
		float base_wave_amp = mix(1.05, 1.65, rain_w);
		float wave_amp = mix(base_wave_amp, max(base_wave_amp, 2.15), w_gust);
		float wave_phase = px.y * 0.55 + time_sec * 2.8 + sin(px.x * 0.07) * 1.1;
		if (w_gust > 0.01) {
			wave_phase += wind_wave_phase * 0.95 * w_gust + px.y * 0.14 * w_gust;
		}
		float wave_disp = sin(wave_phase) * wave_amp;
		if (has_wave > 0.5) {
			wave_disp += clamp(h_wave * 6.0, -2.0, 2.0);
		}
		float wave_px = round(wave_disp);
		vec4 refl = vec4(0.0);
		bool bank_mirror = live_water && has_reflection > 0.5;
		float glancing = 0.0;
		float surface = 0.0;
		if (bank_mirror) {
			// Each ripple has a wider crest than trough. Wind shears the
			// shorter ripples while longer waves keep their direction.
			vec2 p = floor(v_world_pos);
			float clock = time_sec;
			float drift = sin(0.071*p.x + 0.107*p.y + clock*0.83);
			float swell = sin(0.032*p.x + 0.48*p.y + 1.34*drift - clock*1.66);
			float crest = sin(1.59*p.y - 0.056*p.x + drift + clock*2.34 + w_gust*wind_wave_phase);
			float cross_wave = sin(0.89*p.y + 0.113*p.x + 0.65*swell - clock*1.42);
			surface = 0.56*swell + 0.29*crest + 0.15*cross_wave;
			glancing = smoothstep(0.45,0.98,crest*0.61 + cross_wave*0.32 + swell*0.21 + 0.18*drift);
			vec2 tilt = vec2(surface*2.85 + 0.83*drift, 1.80*crest + 1.04*cross_wave + swell*0.61);
			tilt *= (0.55 + 0.56*w_gust + 0.45*rain_w) * (1.0-0.55*shoal);
			tilt += clamp(vec2(h_l-h_r,h_u-h_d)*13.0,vec2(-3.0),vec2(3.0));
			vec2 extent = local_river_optics ? tex_size : mirror_region.zw;
			vec2 image_px = local_river_optics ? floor(UV*tex_size) : p - mirror_region.xy;
			vec2 uv1 = (image_px + round(tilt) + 0.5) / extent;
			if (all(greaterThan(uv1,vec2(0.0))) && all(lessThan(uv1,vec2(1.0)))) {
				refl = texture(reflection_tex,uv1);
				// Grazing facets pick up a neighbouring row. Warm lamps trail
				// further than dark objects, but do not turn into solid bars.
				vec4 neighbour = texture(reflection_tex,uv1 + vec2(0.0,sign(crest)*2.0)/extent);
				refl = mix(refl,neighbour,0.18 + 0.12*abs(cross_wave));
				if (night_w+dusk_w>0.02) {
					vec4 upstream = texture(reflection_tex,uv1 - vec2(0.0,4.0)/extent);
					float warm = smoothstep(0.25,0.64,upstream.r-upstream.b)*upstream.a;
					refl = mix(refl,upstream,warm*(night_w+0.4*dusk_w)*(0.55+0.27*surface));
				}
			}
		} else if (has_reflection > 0.5) {
			vec2 refl_px = floor(UV * tex_size);
			vec2 refl_uv = clamp((refl_px + vec2(wave_px, 0.0) + 0.5) * inv_tex, vec2(0.001), vec2(0.999));
			refl = texture(reflection_tex, refl_uv);
		}

		// Detect shallow shore margin (within 3 px of either riverbank) and northern earthen bank
		// overhang shadow lip (1-3 px below north edge) in a single merged pass with early-out.
		float shore_prox = 0.0;
		float bank_above = 0.0;
		for (int s = 1; s <= 3; s++) {
			float sf = float(s);
			bool hit_up = false;
			if (use_rotated) {
				hit_up = !is_water_at_world(v_world_pos + vec2(0.0, -sf));
			} else {
				vec2 u_up = clamp((mask_px + vec2(0.0, -sf) + 0.5) * inv_tex, vec2(0.001), vec2(0.999));
				hit_up = texture(river_mask, u_up).a < 0.5;
			}
			if (hit_up && bank_above == 0.0) {
				bank_above = 1.0 - float(s - 1) * 0.30;
			}
			if (shore_prox == 0.0) {
				if (hit_up) {
					shore_prox = 1.0 - (sf - 1.0) * 0.32;
				} else if (use_rotated) {
					if (!is_water_at_world(v_world_pos + vec2(0.0, sf)) ||
						!is_water_at_world(v_world_pos + vec2(-sf, 0.0)) ||
						!is_water_at_world(v_world_pos + vec2(sf, 0.0))) {
						shore_prox = 1.0 - (sf - 1.0) * 0.32;
					}
				} else {
					vec2 u_dn = clamp((mask_px + vec2(0.0, sf) + 0.5) * inv_tex, vec2(0.001), vec2(0.999));
					vec2 u_lf = clamp((mask_px + vec2(-sf, 0.0) + 0.5) * inv_tex, vec2(0.001), vec2(0.999));
					vec2 u_rt = clamp((mask_px + vec2(sf, 0.0) + 0.5) * inv_tex, vec2(0.001), vec2(0.999));
					if (texture(river_mask, u_dn).a < 0.5 ||
						texture(river_mask, u_lf).a < 0.5 ||
						texture(river_mask, u_rt).a < 0.5) {
						shore_prox = 1.0 - (sf - 1.0) * 0.32;
					}
				}
			}
			if (shore_prox > 0.0 && bank_above > 0.0) {
				break;
			}
		}

		// 2. Reedlight-calibrated open water & shallow shore palette (Day cerulean / Dusk rose / Night midnight).
		vec3 water_day_open = vec3(0.4039, 0.5647, 0.6902);    // #6790B0 serene cerulean
		vec3 water_day_shore = vec3(0.5843, 0.7451, 0.7255);   // #95BEB9 misty pale shore
		vec3 water_day = mix(water_day_open, water_day_shore, shore_prox * 0.72);

		vec3 water_dusk = vec3(0.5608, 0.3804, 0.3451);        // #8F6158 dusty rose-terracotta sky reflection
		vec3 water_night = vec3(0.1020, 0.1804, 0.2980);       // #1A2E4C velvety midnight-cerulean

		vec3 water_col = mix(water_day, water_dusk, dusk_w);
		water_col = mix(water_col, water_night, night_w);
		water_col = mix(water_col, water_col * vec3(0.82, 0.88, 0.96), rain_w * 0.50);

		// Soft glassy bank-lip shade along overhanging northern edge.
		vec3 bank_tint = mix(vec3(0.16, 0.33, 0.48), vec3(0.05, 0.09, 0.18), night_w);
		bank_tint = mix(bank_tint, vec3(0.19, 0.14, 0.22), dusk_w);
		water_col = mix(water_col, bank_tint, bank_above * 0.36);

		// Translucent enough to reveal sandy riverbed pebbles & underwater koi cleanly.
		float base_alpha = mix(0.56, 0.44, shore_prox * 0.8);
		base_alpha = mix(base_alpha, 0.64, dusk_w);
		base_alpha = mix(base_alpha, 0.74, night_w);
		base_alpha = mix(base_alpha, min(0.84, base_alpha + 0.06), rain_w);

		if (live_water) {
			// Broken shallows, then a quiet blue-green reach and a cooler deep run.
			vec3 shoal_col = mix(vec3(0.32,0.66,0.58),vec3(0.80,0.54,0.41),dusk_w);
			vec3 reach_col = mix(vec3(0.135,0.47,0.54),vec3(0.37,0.32,0.48),dusk_w);
			vec3 deep_col = mix(vec3(0.095,0.26,0.405),vec3(0.16,0.18,0.35),dusk_w);
			vec3 body = mix(mix(reach_col,deep_col,channel),shoal_col,shoal);
			vec3 dark = mix(vec3(0.06,0.14,0.28),vec3(0.14,0.32,0.39),shoal);
			body = mix(body,dark,night_w);
			body = mix(body,body*vec3(0.88,0.91,1.01)+vec3(0.04,0.025,0.02),rain_w);
			water_col = mix(body,bank_tint,bank_above*0.68);
			base_alpha = mix(0.83,0.48,shoal*0.64+shore_prox*0.36);
			base_alpha += (1.0-base_alpha)*(rain_w*0.15 + night_w*0.31);
		}

		// Suspended sediment dims the bed. Sky, ripples, lanterns and
		// the original bank reflections are composited afterwards.
		if (has_sediment) {
			vec2 pos = unrotate_iso_world(floor(v_world_pos) - vec2(0.0, sediment_lift), sediment_rotation);
			vec2 cell = vec2(pos.x / 32.0 + pos.y / 16.0, pos.y / 16.0 - pos.x / 32.0);
			vec2 uv = vec2(0.5) + cell / vec2(textureSize(sediment_tex, 0));
			float silt = clamp(texture(sediment_tex, uv).r, 0.0, 1.0);
			float haze = floor(0.5 + smoothstep(0.04, 0.94, silt) * 15.0) / 15.0;
			vec3 clay = mix(vec3(0.45,0.43,0.30),vec3(0.19,0.22,0.23),night_w);
			clay = mix(clay, vec3(0.50,0.32,0.24), dusk_w * 0.45);
			water_col = mix(water_col,clay,haze*0.76);
			base_alpha = mix(base_alpha,0.91,haze);
		}
		vec3 out_rgb = water_col;
		float out_alpha = base_alpha;

		// 3. Deep High-Contrast Glassy Flipped Sprite Reflections (Reedlight water-and-reflections.jpg!).
		if (bank_mirror) {
			vec3 sky = mix(vec3(0.66,0.85,0.88),vec3(1.0,0.73,0.51),dusk_w);
			sky = mix(sky,vec3(0.38,0.56,0.71),night_w);
			vec3 deep = mix(vec3(0.14,0.34,0.45),vec3(0.19,0.18,0.27),dusk_w);
			deep = mix(deep,vec3(0.04,0.11,0.20),night_w);
			out_rgb = mix(out_rgb,deep,(0.12-surface*0.10)*(1.0-shoal));
			if (refl.a > 0.08) {
				// Let the water colour through even on the darkest undersides.
				vec3 reflected = refl.rgb * vec3(0.84,0.92,0.96);
				float lamp = smoothstep(0.19,0.55,refl.r-refl.b)*smoothstep(0.54,0.92,refl.r);
				reflected = mix(reflected,vec3(1.0,0.73,0.38),lamp*0.78);
				float keep = (0.77 - 0.39*glancing - 0.15*rain_w + 0.09*surface);
				vec3 water_body = mix(deep,reflected,0.83);
				out_rgb = mix(out_rgb,water_body,clamp(refl.a*(keep+0.25*lamp),0.0,0.94));
				out_alpha = mix(base_alpha,0.90,refl.a*0.91);
			}
			// Light catches short, separated edges of the wave approaching the bank.
			float break_up = sin(px.x*0.14 + px.y*0.19 - time_sec*0.84) + 0.65*surface;
			float wash = 1.0 - smoothstep(0.45,1.9,abs(bank_distance-3.4-1.7*surface));
			float froth = wash*smoothstep(0.35,1.16,break_up)*(0.27+0.41*w_gust);
			float facet = smoothstep(0.11,0.98,glancing)*(0.26+0.07*w_gust);
			float seam = 1.0-smoothstep(0.8,2.8,abs(bank_distance-7.0-2.0*surface));
			float sparkle = seam*smoothstep(0.71,1.24,break_up)*0.32;
			float scatter = (facet+froth+sparkle)*(1.0-0.59*bank_above)*(1.0-0.49*rain_w);
			out_rgb = mix(out_rgb,sky,clamp(scatter,0.0,0.91));
			out_alpha = mix(out_alpha,0.92,min(scatter,1.0));
		} else if (refl.a > 0.08) {
			float r_lum = dot(refl.rgb, vec3(0.299, 0.587, 0.114));
			vec3 refl_day_base = mix(vec3(r_lum), refl.rgb, 0.65) * vec3(0.46, 0.58, 0.72);
			vec3 refl_day = mix(refl_day_base, vec3(0.1373, 0.2941, 0.4471), 0.46); // #234B72
			vec3 refl_dusk = mix(refl.rgb * vec3(0.30, 0.24, 0.38), vec3(0.11, 0.09, 0.17), 0.54);
			vec3 refl_night = mix(refl.rgb * vec3(0.32, 0.40, 0.58), vec3(0.05, 0.09, 0.18), 0.50);

			vec3 refl_col = mix(refl_day, refl_dusk, dusk_w);
			refl_col = mix(refl_col, refl_night, night_w);

			float warmth = clamp((refl.r - refl.b * 0.78) * smoothstep(0.48, 0.88, max(refl.r, refl.g)), 0.0, 1.0);
			float warm_boost = warmth * clamp(dusk_w * 0.68 + night_w * 1.10, 0.0, 1.10);
			refl_col = mix(refl_col, refl.rgb * vec3(1.06, 0.94, 0.72), clamp(warm_boost, 0.0, 0.90));

			float ripple_scan = 0.88 + 0.12 * sin(px.y * 1.50 + time_sec * 3.4);
			if (w_gust > 0.01) {
				ripple_scan = mix(ripple_scan, 0.80 + 0.20 * sin(px.y * 1.85 + time_sec * 3.4 + wind_wave_phase * 1.1), w_gust * 0.75);
			}
			float refl_mix = mix(0.84, 0.86, dusk_w);
			refl_mix = mix(refl_mix, 0.76, night_w);
			refl_mix = clamp(refl_mix * refl.a * ripple_scan + warm_boost * 0.14, 0.0, 0.92);

			out_rgb = mix(out_rgb, refl_col, refl_mix);
			float target_refl_a = clamp(0.82 * refl.a + warm_boost * 0.12, base_alpha, 0.90);
			out_alpha = max(out_alpha, target_refl_a);
		}

		// 3b. Crisp 1 px pixel-snapped wind-driven water surface ripples & shimmering wave crests.
		if (w_gust > 0.06) {
			float r_str = smoothstep(0.06, 0.78, w_gust);
			vec2 scroll_px = floor(wdir * (wind_wave_phase * 5.5));
			vec2 rp = px - scroll_px;
			float band_y = floor(rp.y / 5.0);
			float row_stagger = floor(hash12(vec2(band_y, 7.3)) * 9.0);
			float cell_x = floor((rp.x + row_stagger) / 12.0);
			vec2 cell_id = vec2(cell_x, band_y);
			vec2 r_rnd = hash22(cell_id + vec2(17.0, 43.0));

			vec2 cell_px = vec2(cell_x * 12.0 - row_stagger + 6.0, band_y * 5.0 + 2.5) + scroll_px;
			float band_wave = 0.5 + 0.5 * sin(dot(cell_px, wdir) * 0.065 - wind_wave_phase * 1.6 + r_rnd.x * 2.2);
			float spawn_thresh = mix(0.82, 0.24, r_str * (0.60 + 0.40 * band_wave));
			if (r_rnd.x > spawn_thresh) {
				float local_x = mod(rp.x + row_stagger, 12.0);
				float local_y = mod(rp.y, 5.0);
				float dash_y = floor(1.0 + r_rnd.y * 3.0);
				float dash_len = 3.0 + floor(fract(r_rnd.x * 7.13) * 5.0); // 3..7 px wide
				float dash_x = floor(1.0 + fract(r_rnd.y * 5.37) * (11.0 - dash_len));
				float r_pulse = 0.72 + 0.28 * sin(wind_wave_phase * 2.4 + time_sec * 2.2 + r_rnd.x * 19.0);
				float bank_damp = live_water ? 0.71 - shoal * 0.35 : 1.0 - bank_above * 0.45;

				if (abs(local_y - dash_y) < 0.5 && local_x >= dash_x && local_x < dash_x + dash_len) {
					float is_tip = step(local_x, dash_x + 0.5) + step(dash_x + dash_len - 1.5, local_x);
					float tip_w = mix(1.0, 0.74, clamp(is_tip, 0.0, 1.0));
					vec3 crest_col = mix(vec3(0.92, 0.97, 0.99), vec3(0.98, 0.82, 0.68), dusk_w);
					crest_col = mix(crest_col, vec3(0.50, 0.68, 0.90), night_w);
					float crest_gain = mix(0.78, 0.62, dusk_w);
					crest_gain = mix(crest_gain, 0.48, night_w);
					float crest_a = clamp(r_str * r_pulse * tip_w * crest_gain * (1.0 - rain_w * 0.16) * bank_damp, 0.0, 0.78);
					out_rgb = mix(out_rgb, crest_col, crest_a);
					out_alpha = clamp(out_alpha + crest_a * 0.28, 0.0, 0.96);
				} else if (dash_len >= 3.5 && abs(local_y - (dash_y + 1.0)) < 0.5 && local_x >= dash_x + 1.0 && local_x < dash_x + dash_len - 1.0) {
					vec3 trough_col = mix(vec3(0.24, 0.42, 0.58), vec3(0.24, 0.15, 0.24), dusk_w);
					trough_col = mix(trough_col, vec3(0.06, 0.11, 0.22), night_w);
					float trough_gain = mix(0.36, 0.30, dusk_w);
					trough_gain = mix(trough_gain, 0.22, night_w);
					float trough_a = clamp(r_str * r_pulse * trough_gain * bank_damp, 0.0, 0.36);
					out_rgb = mix(out_rgb, trough_col, trough_a);
					out_alpha = clamp(out_alpha + trough_a * 0.14, 0.0, 0.95);
				}
			}
		}

		// 3c. Crisp 1 px 2:1 GPU Wave Simulation outer ring contours (crest > 0.032, trough < -0.024).
		if (wave_contour_cand) {
			bool is_crest = (h_wave > 0.032) && (h_l <= 0.032 || h_r <= 0.032 || h_u <= 0.032 || h_d <= 0.032);
			bool is_trough = (h_wave < -0.024) && (h_l >= -0.024 || h_r >= -0.024 || h_u >= -0.024 || h_d >= -0.024);
			if (is_crest) {
				float w_amt = clamp((h_wave - 0.032) / 0.11, 0.52, 1.0);
				vec3 w_crest = mix(vec3(0.8941, 0.9490, 0.9608), vec3(0.98, 0.84, 0.68), dusk_w);
				w_crest = mix(w_crest, vec3(0.54, 0.72, 0.92), night_w);
				float w_a = clamp(w_amt * mix(0.88, 0.68, night_w), 0.0, 0.90);
				out_rgb = mix(out_rgb, w_crest, w_a);
				out_alpha = clamp(out_alpha + w_a * 0.30, 0.0, 0.96);
			} else if (is_trough) {
				float w_amt = clamp((-h_wave - 0.024) / 0.10, 0.40, 1.0);
				vec3 w_trough = mix(vec3(0.18, 0.36, 0.52), vec3(0.22, 0.13, 0.22), dusk_w);
				w_trough = mix(w_trough, vec3(0.05, 0.09, 0.19), night_w);
				float w_a = clamp(w_amt * 0.58, 0.0, 0.62);
				out_rgb = mix(out_rgb, w_trough, w_a);
				out_alpha = clamp(out_alpha + w_a * 0.16, 0.0, 0.95);
			}
		}

		// 4. Living Tapered Vertical Golden Shimmer Pillars in Night & Dusk Open Water!
		float shimmer_vis = clamp(dusk_w * 0.34 + night_w * 1.0, 0.0, 1.0);
		if (shimmer_vis > 0.02 && water_shimmer_count > 0) {
			int scount = clamp(water_shimmer_count, 0, 4);
			vec3 shimmer_accum = vec3(0.0);
			for (int i = 0; i < 4; i++) {
				if (i >= scount) {
					break;
				}
				vec4 an = water_shimmer_anchors[i];
				if (an.w <= 0.01) {
					continue;
				}
				float sigma = max(an.z, 6.0);
				float sway_mag = mix(1.6, 2.4, w_gust);
				float row_sway = round(sin(px.y * 0.62 + time_sec * 3.0 + wind_wave_phase * 0.65 * w_gust + float(i) * 2.1) * sway_mag);
				float dx = (v_world_pos.x - an.x) + row_sway;
				float dy = v_world_pos.y - an.y;
				float taper = mix(1.0, 0.55, clamp(dy / 56.0, 0.0, 1.0));
				float eff_sig = sigma * taper;
				float x_fall = exp(-(dx * dx) / (2.0 * eff_sig * eff_sig));
				float y_fall = smoothstep(-4.0, 6.0, dy) * (1.0 - smoothstep(14.0, 60.0, dy));
				float strength = x_fall * y_fall * an.w * shimmer_vis;
				if (strength > 0.02) {
					float row_osc = sin(px.y * 2.15 + time_sec * 3.6 + float(i) * 1.7) * 0.5 + 0.5;
					float dash_seg = floor((px.x + round(sin(px.y * 0.8 + time_sec * 2.4) * 2.0)) / 3.0);
					float seg_rnd = hash12(vec2(dash_seg, px.y + float(i) * 19.0));
					float is_dash = step(0.42, row_osc * 0.65 + seg_rnd * 0.42) * step(0.20, x_fall);
					float is_core = step(0.64, row_osc * 0.72 + x_fall * 0.36) * smoothstep(0.42, 0.92, x_fall);
					vec3 g_col = mix(vec3(0.95, 0.60, 0.22), vec3(1.00, 0.90, 0.56), is_core);
					shimmer_accum += g_col * (strength * is_dash * (0.62 + 0.48 * is_core));
				}
			}
			shimmer_accum = shimmer_accum / (vec3(1.0) + shimmer_accum * 0.95);
			float s_mag = clamp(max(shimmer_accum.r, max(shimmer_accum.g, shimmer_accum.b)), 0.0, 1.0);
			if (s_mag > 0.01) {
				out_rgb = clamp(out_rgb + shimmer_accum * 0.92, 0.0, 1.0);
				out_alpha = clamp(out_alpha + s_mag * 0.22, 0.0, 0.94);
			}
		}

		// Subtle shore-lantern warm kiss on open water when Step 14C ice/wave maps are active
		// (gated so Stage 0 iso_diorama_sample.tscn remains 100% bit-exact!).
		if ((has_ice_map > 0.5 || has_wave > 0.5) && (dusk_w + night_w > 0.05) && point_light_count > 0) {
			vec3 water_lamp = eval_point_lights(v_world_pos);
			if (max(water_lamp.r, max(water_lamp.g, water_lamp.b)) > 0.001) {
				out_rgb = clamp(out_rgb + water_lamp * vec3(0.26, 0.20, 0.12), 0.0, 1.0);
			}
		}

		// 5. Delicate moving 1 px sunlit water surface glints (muted editorial white-cerulean).
		float flow_x = px.x - floor(time_sec * 4.2);
		float flow_y = px.y + floor(time_sec * 2.0);
		vec2 glint_cell = floor(vec2(flow_x / 20.0, flow_y / 10.0));
		vec2 g_rnd = hash22(glint_cell + vec2(31.0, 19.0));
		if (g_rnd.x > 0.72) {
			vec2 local_g = vec2(mod(flow_x, 20.0), mod(flow_y, 10.0));
			vec2 g_pos = floor(vec2(3.0 + g_rnd.x * 10.0, 2.0 + g_rnd.y * 5.0));
			float g_len = 2.0 + floor(g_rnd.y * 3.0);
			if (abs(local_g.y - g_pos.y) < 0.5 && local_g.x >= g_pos.x && local_g.x < g_pos.x + g_len) {
				float twinkle = 0.55 + 0.45 * sin(time_sec * 3.0 + g_rnd.x * 12.0);
				vec3 glint_col = mix(vec3(0.84, 0.93, 0.96), vec3(0.96, 0.80, 0.68), dusk_w);
				glint_col = mix(glint_col, vec3(0.46, 0.62, 0.84), night_w);
				float glint_a = mix(0.36, 0.22, night_w) * twinkle * (1.0 - rain_w * 0.5);
				out_rgb = mix(out_rgb, glint_col, glint_a);
				out_alpha = clamp(out_alpha + glint_a * 0.14, 0.0, 0.95);
			}
		}

		COLOR = vec4(clamp(out_rgb, 0.0, 1.0), clamp(out_alpha, 0.0, 1.0));
	}
}
