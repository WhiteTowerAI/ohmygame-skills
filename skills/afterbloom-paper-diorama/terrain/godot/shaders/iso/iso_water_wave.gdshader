shader_type canvas_item;
render_mode unshaded, blend_disabled;

// Anisotropic 2:1 isometric GPU shallow-water wave PDE with 4-slot continent multi-plate lookup
// and smooth 4 px bank + advancing ice-front sponge damping.
// Encodes height h in R and velocity v in G around exact RGBA8 byte 128 (zero quantization drift!).
// Up to 4 water plates intersecting the 512x288 camera window are sampled seamlessly at native 1:1
// pixel precision across every continent plate seam (and slot 0 alone handles legacy valley slabs).

uniform sampler2D prev_wave : filter_nearest, repeat_disable, hint_default_black;
uniform sampler2D trail_tex : filter_nearest, repeat_disable, hint_default_black;

// 4-slot water plate lookup:
//   plate_rects[i] = vec4(origin.x, origin.y, size.x, size.y) in world pixels
//   plate_meta[i]  = vec4(has_river_mask, has_ice_map, ice_max_dist, ice_dist_scale)
uniform int plate_count = 0;
uniform vec4 plate_rects[4];
uniform vec4 plate_meta[4];
uniform sampler2D river_mask_0 : filter_nearest, repeat_disable, hint_default_black;
uniform sampler2D river_mask_1 : filter_nearest, repeat_disable, hint_default_black;
uniform sampler2D river_mask_2 : filter_nearest, repeat_disable, hint_default_black;
uniform sampler2D river_mask_3 : filter_nearest, repeat_disable, hint_default_black;
uniform sampler2D ice_map_0 : filter_nearest, repeat_disable, hint_default_black;
uniform sampler2D ice_map_1 : filter_nearest, repeat_disable, hint_default_black;
uniform sampler2D ice_map_2 : filter_nearest, repeat_disable, hint_default_black;
uniform sampler2D ice_map_3 : filter_nearest, repeat_disable, hint_default_black;

uniform float has_trail = 0.0;
uniform vec2 sim_size = vec2(512.0, 288.0);
uniform vec2 sim_origin = vec2(0.0);
uniform vec2 scroll_px = vec2(0.0);

uniform float freeze_amount : hint_range(0.0, 1.0) = 0.0;
uniform float paused = 0.0;
uniform float ignore_prev = 0.0;
uniform float clear_all = 0.0;
uniform int water_rot_index = 0;
uniform float water_y_offset = 0.0;

const float ZERO_BYTE = 128.0 / 255.0;
const float HALF_SPAN = 127.0 / 255.0;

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

bool check_plate_open_water(int slot, vec2 wp, vec4 rect, vec4 meta) {
	vec2 psize = max(rect.zw, vec2(1.0));
	vec2 local = wp - rect.xy;
	if (local.x < 0.0 || local.y < 0.0 || local.x >= psize.x || local.y >= psize.y) {
		return false;
	}
	vec2 p_uv = (local + 0.5) / psize;
	if (meta.x > 0.5) {
		float rm_a = 0.0;
		if (slot == 0) {
			rm_a = texture(river_mask_0, p_uv).a;
		} else if (slot == 1) {
			rm_a = texture(river_mask_1, p_uv).a;
		} else if (slot == 2) {
			rm_a = texture(river_mask_2, p_uv).a;
		} else {
			rm_a = texture(river_mask_3, p_uv).a;
		}
		if (rm_a < 0.5) {
			return false;
		}
	}
	if (meta.y > 0.5 && freeze_amount > 0.001) {
		vec4 im = vec4(0.0);
		if (slot == 0) {
			im = texture(ice_map_0, p_uv);
		} else if (slot == 1) {
			im = texture(ice_map_1, p_uv);
		} else if (slot == 2) {
			im = texture(ice_map_2, p_uv);
		} else {
			im = texture(ice_map_3, p_uv);
		}
		float front = freeze_amount * (max(meta.z, 1.0) + 3.0);
		float d = round(im.r * 255.0) / max(meta.w, 0.25);
		if (im.a > 0.0 && d < front) {
			return false;
		}
	}
	return true;
}

bool is_open_water_world(vec2 wp) {
	int n = clamp(plate_count, 0, 4);
	if (n <= 0) {
		return false;
	}
	vec2 wp_mask = (water_rot_index == 0) ? wp : unrotate_iso_world(wp - vec2(0.0, water_y_offset), water_rot_index);
	if (n >= 1 && check_plate_open_water(0, wp_mask, plate_rects[0], plate_meta[0])) {
		return true;
	}
	if (n >= 2 && check_plate_open_water(1, wp_mask, plate_rects[1], plate_meta[1])) {
		return true;
	}
	if (n >= 3 && check_plate_open_water(2, wp_mask, plate_rects[2], plate_meta[2])) {
		return true;
	}
	if (n >= 4 && check_plate_open_water(3, wp_mask, plate_rects[3], plate_meta[3])) {
		return true;
	}
	return false;
}

vec2 sample_prev_hv(vec2 p, vec2 ssize) {
	if (ignore_prev > 0.5 || p.x < 0.0 || p.y < 0.0 || p.x >= ssize.x || p.y >= ssize.y) {
		return vec2(0.0);
	}
	vec2 raw = texture(prev_wave, (p + 0.5) / ssize).rg;
	return clamp((raw - vec2(ZERO_BYTE)) / HALF_SPAN, vec2(-1.0), vec2(1.0));
}

void fragment() {
	if (clear_all > 0.5) {
		COLOR = vec4(ZERO_BYTE, ZERO_BYTE, 0.0, 1.0);
	} else {
		vec2 ssize = max(sim_size, vec2(1.0));
		vec2 px = floor(UV * ssize);
		vec2 wp = sim_origin + px;

		// Enforce strict zero on land OR frozen ice.
		if (!is_open_water_world(wp)) {
			COLOR = vec4(ZERO_BYTE, ZERO_BYTE, 0.0, 1.0);
		} else {
			vec2 prev_px = px + scroll_px;
			vec2 hv = sample_prev_hv(prev_px, ssize);
			float h = hv.x;
			float v = hv.y;

			if (paused > 0.5) {
				COLOR = vec4(ZERO_BYTE + HALF_SPAN * clamp(h, -1.0, 1.0), ZERO_BYTE + HALF_SPAN * clamp(v, -1.0, 1.0), 0.0, 1.0);
			} else {
				// 4 px smooth boundary sponge soak (0.92..0.985) near banks AND active ice front.
				float soak = 1.0;
				for (int r = 1; r <= 4; r++) {
					float rf = float(r);
					if (!is_open_water_world(wp + vec2(rf, 0.0)) ||
						!is_open_water_world(wp - vec2(rf, 0.0)) ||
						!is_open_water_world(wp + vec2(0.0, rf)) ||
						!is_open_water_world(wp - vec2(0.0, rf))) {
						soak = mix(0.92, 0.985, (rf - 1.0) / 3.0);
						break;
					}
				}

				float h_prev = h;
				float v_prev = v;

				float hL = sample_prev_hv(prev_px + vec2(-1.0, 0.0), ssize).x;
				float hR = sample_prev_hv(prev_px + vec2(1.0, 0.0), ssize).x;
				float hU = sample_prev_hv(prev_px + vec2(0.0, -1.0), ssize).x;
				float hD = sample_prev_hv(prev_px + vec2(0.0, 1.0), ssize).x;
				float hUL = sample_prev_hv(prev_px + vec2(-1.0, -1.0), ssize).x;
				float hUR = sample_prev_hv(prev_px + vec2(1.0, -1.0), ssize).x;
				float hDL = sample_prev_hv(prev_px + vec2(-1.0, 1.0), ssize).x;
				float hDR = sample_prev_hv(prev_px + vec2(1.0, 1.0), ssize).x;

				// True 2:1 anisotropic 9-point stencil strictly from prev_wave:
				// A = 0.32 + 2*0.020 = 0.36, B = 0.050 + 2*0.020 = 0.090 -> sqrt(A/B) = 2.00:1 exact!
				// Small restoring term (-0.014 * h_prev) clears the 2D Huygens tail back to calm zero inside rings.
				float lap_x = hL + hR - 2.0 * h_prev;
				float lap_y = hU + hD - 2.0 * h_prev;
				float lap_d = hUL + hUR + hDL + hDR - 4.0 * h_prev;

				v = (v_prev + 0.32 * lap_x + 0.050 * lap_y + 0.020 * lap_d - 0.014 * h_prev) * (0.980 * soak);
				h = (h_prev + 0.5 * v) * soak;

				// Gentle 4% cardinal smoothing kills Nyquist checkerboard without blunting 1 px ring contours.
				float h_card = (hL + hR + hU + hD) * 0.25;
				h = mix(h, h_card, 0.04);

				// Inject fresh trail splash impulse STRICTLY AFTER the Laplacian step (zero DC momentum leak!).
				// Boosts water-only sub-snow impulses (0.22..0.35, below snow dent_shallow) to full crisp ripples.
				if (has_trail > 0.5) {
					float g_imp = texture(trail_tex, (px + 0.5) / ssize).g;
					if (g_imp >= 0.22) {
						float eff_imp = (g_imp < 0.35) ? min(1.0, g_imp * 2.4) : g_imp;
						h = clamp(h - eff_imp * 0.65, -1.0, 1.0);
					}
				}

				// Snap micro-epsilon silence to exact neutral byte 128.
				if (abs(h) < 0.002 && abs(v) < 0.002) {
					h = 0.0;
					v = 0.0;
				}

				float out_r = ZERO_BYTE + HALF_SPAN * clamp(h, -1.0, 1.0);
				float out_g = ZERO_BYTE + HALF_SPAN * clamp(v, -1.0, 1.0);
				COLOR = vec4(out_r, out_g, 0.0, 1.0);
			}
		}
	}
}
