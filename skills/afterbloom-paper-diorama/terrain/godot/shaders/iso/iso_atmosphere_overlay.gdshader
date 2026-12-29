shader_type canvas_item;
render_mode unshaded;

// Silky HD Rivervale + Reedlight atmosphere overlay (ZERO rectangular artifact on archival paper!):
//   1. Day & Golden Dusk: 4 silky diagonal warm-ivory volumetric sunbeams (~42 deg UL->LR) +
//      subtle dappled canopy trough contrast, strictly masked inside the dynamic floating
//      isometric diamond SDF (14x14, 18x18, 24x24, 28x28) so archival paper stays 100% spotless!
//   2. Dusk & Night: restrained jewel-like radial lantern glass cores & whisper-soft night aura
//      (subtly warmed during Cozy Rain; raindrop sprites & splashes render via native IsoRainFX)

uniform sampler2D island_clip_tex : filter_linear, hint_default_black;
uniform vec2 slab_half_extents = vec2(224.0, 112.0);
uniform bool aerial_perspective = false;
uniform float time_sec = 0.0;
uniform float dusk_amount : hint_range(0.0, 1.0) = 0.0;
uniform float night_amount : hint_range(0.0, 1.0) = 0.0;
uniform float rain_amount : hint_range(0.0, 1.0) = 0.0;
uniform float season_summer : hint_range(0.0, 1.0) = 0.0;
uniform float season_autumn : hint_range(0.0, 1.0) = 0.0;
uniform float season_winter : hint_range(0.0, 1.0) = 0.0;
uniform vec4 point_lights[8];
uniform int point_light_count = 0;

varying vec2 v_world_pos;

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	float dusk_w = clamp(dusk_amount, 0.0, 1.0);
	float night_w = clamp(night_amount, 0.0, 1.0);
	float rain_w = clamp(rain_amount, 0.0, 1.0);

	// Exact analytic floating island diamond SDF valid for ALL 4 rotations & expanding slab tiers:
	//   14x14=(224,112), 18x18=(288,144), 24x24=(384,192), 28x28=(448,224).
	// Soft ~4 px feather inside the island boundary guarantees ZERO rectangular or ghost-diamond
	// artifact on the archival cream/apricot paper margin at any rotation or zoom level!
	float half_w = max(slab_half_extents.x, 16.0);
	float half_h = max(slab_half_extents.y, 8.0);
	float diamond_sdf = abs(v_world_pos.x) / half_w + abs(v_world_pos.y) / half_h;
	float edge_feather = clamp(4.25 / half_h, 0.016, 0.055);
	float strict_island = 1.0 - smoothstep(1.0 - edge_feather, 1.000, diamond_sdf);

	// Soft radial envelope for night lantern blooms (zero hard bounding-box edge!).
	float bloom_env = 1.0 - smoothstep(0.92, 1.12, diamond_sdf);
	if (strict_island <= 0.005 && bloom_env <= 0.005) {
		discard;
	}

	vec3 accum_rgb = vec3(0.0);
	float accum_alpha = 0.0;

	// 1. Silky Diagonal Volumetric Sunbeams (~42 deg UL->LR) strictly clipped inside the island diamond!
	float sun_vis = (1.0 - night_w) * (1.0 - rain_w * 0.85);
	if (aerial_perspective && strict_island > 0.005) {
		// Pixel centres stay attached to the map. Only the optical distance
		// follows the camera. At town scale the rear canopy recedes a little.
		vec2 p = floor(v_world_pos) + 0.5;
		float back = 1.0 - smoothstep(-0.15,0.55,SCREEN_UV.y);
		float wash = 0.5+0.5*sin(dot(p,vec2(0.011,0.019))+time_sec*0.080
			+ 0.62*sin(dot(p,vec2(-0.015,0.024))-time_sec*0.057));
		float lane = dot(p,vec2(-0.68,0.73)) + 6.0*sin(time_sec*0.12);
		float cloud = 0.50 + 0.28*sin(lane*0.021) + 0.22*sin(lane*0.044+0.6*wash);
		float gaps = smoothstep(0.35,0.94,cloud+0.12*wash);
		float rays = gaps * (0.76+0.16*sin(lane*0.179)+0.08*sin(lane*0.40));
		vec3 shade = mix(vec3(0.065,0.24,0.32),vec3(0.13,0.105,0.35),dusk_w);
		vec3 shaft = mix(vec3(1.0,0.955,0.73),vec3(1.0,0.65,0.34),dusk_w);
		vec3 air = mix(vec3(0.74,0.88,0.86),vec3(0.98,0.62,0.52),dusk_w);
		air = mix(air,vec3(0.68,0.78,0.85),rain_w);
		air = mix(air,vec3(0.29,0.39,0.60),night_w);
		float veil = back * (0.235 + rain_w*0.17 + 0.075*dusk_w + 0.05*season_winter)
			* (0.73+0.34*wash);
		float lit = sun_vis*(0.16+0.095*dusk_w)*rays*(0.64+0.36*wash);
		float cool = sun_vis*(0.115+0.075*dusk_w)*(1.0-gaps)*(1.0-0.47*season_winter);
		accum_rgb = (air*veil + shaft*lit + shade*cool)*strict_island;
		accum_alpha = (veil+lit+cool)*strict_island;
	} else if (sun_vis > 0.01 && strict_island > 0.005) {
		float slab_scale = max(half_w / 224.0, 0.5);
		const vec2 ray_dir = vec2(0.741053, 0.671447);
		const vec2 perp_dir = vec2(-0.67, 0.74);
		float perp = dot(v_world_pos, perp_dir);
		float along = dot(v_world_pos, ray_dir);
		float inv_slab = 1.0 / slab_scale;
		float perp_scaled = perp * inv_slab;
		float along_scaled = along * inv_slab;

		float breathe = sin(time_sec * 0.55) * 4.0;
		// 4 crisp, silky golden shafts scaling proportionally across 14x14..28x28 valley slabs.
		float t1 = (perp_scaled + 112.0 + breathe * 0.6) * (1.0 / 21.0);
		float t2 = (perp_scaled + 20.0 - breathe * 0.5) * (1.0 / 26.0);
		float t3 = (perp_scaled - 68.0 + breathe * 0.7) * (1.0 / 22.0);
		float t4 = (perp_scaled - 144.0 - breathe * 0.4) * (1.0 / 20.0);
		float b1 = exp(-(t1 * t1)) * 0.86;
		float b2 = exp(-(t2 * t2)) * 1.00;
		float b3 = exp(-(t3 * t3)) * 0.92;
		float b4 = exp(-(t4 * t4)) * 0.74;

		float fine_shafts = 0.86 + 0.14 * sin(perp * (0.22 / sqrt(slab_scale)) + time_sec * 0.35);
		float length_grad = smoothstep(235.0, -145.0, along_scaled);
		float beam_raw = clamp((b1 + b2 + b3 + b4) * fine_shafts, 0.0, 1.0);
		float beam_mask = beam_raw * length_grad * strict_island;

		vec3 col_day = vec3(1.0, 0.9686, 0.8667);   // #FFF7DD warm editorial ivory-gold
		vec3 col_dusk = vec3(1.0, 0.8157, 0.5333);  // #FFD088 golden apricot shaft
		vec3 beam_col = mix(col_day, col_dusk, dusk_w);
		if (season_summer > 0.001) {
			beam_col = mix(beam_col, vec3(1.0, 0.955, 0.79), clamp(season_summer, 0.0, 1.0) * 0.28);
		}
		if (season_autumn > 0.001) {
			beam_col = mix(beam_col, vec3(1.0, 0.86, 0.58), clamp(season_autumn, 0.0, 1.0) * 0.52);
		}
		if (season_winter > 0.001) {
			beam_col = mix(beam_col, vec3(0.94, 0.96, 1.0), clamp(season_winter, 0.0, 1.0) * 0.50);
		}
		float beam_strength = mix(0.21, 0.28, dusk_w) * sun_vis;

		float ba = beam_mask * beam_strength;
		accum_rgb += beam_col * ba;
		accum_alpha += ba;

		// Whisper-subtle dappled cool canopy shade strictly INSIDE the island diamond troughs.
		float trough_mask = (1.0 - smoothstep(0.14, 0.64, beam_raw)) * strict_island * sun_vis;
		float shade_a = trough_mask * mix(0.048, 0.068, dusk_w);
		vec3 shade_col = mix(vec3(0.14, 0.20, 0.30), vec3(0.20, 0.14, 0.28), dusk_w);
		accum_rgb += shade_col * shade_a;
		accum_alpha += shade_a;
	}

	// 2. Restrained Jewel-Like Radial Lantern Glass Bloom Halos (Dusk & Night, soft-knee capped).
	// Cozy Rain gently warms and enriches lantern glass halos without overexposure.
	float bloom_vis = clamp(dusk_w * 0.36 + night_w * 0.96, 0.0, 1.0) * (1.0 + rain_w * 0.14);
	if (bloom_vis > 0.01 && bloom_env > 0.005) {
		int count = clamp(point_light_count, 0, 8);
		vec3 bloom_rgb_raw = vec3(0.0);
		float bloom_a_raw = 0.0;
		for (int i = 0; i < 8; i++) {
			if (i >= count) {
				break;
			}
			vec4 pl = point_lights[i];
			if (pl.w <= 0.01) {
				continue;
			}
			vec2 bulb_pos = pl.xy + vec2(0.0, -7.0);
			vec2 d = v_world_pos - bulb_pos;
			vec2 d_iso = vec2(d.x, d.y * 1.15);
			float dist_sq = dot(d_iso, d_iso);
			float rad = max(pl.z, 24.0) * 1.15;
			if (dist_sq > rad * rad) {
				continue;
			}
			float flicker = 0.96 + 0.04 * sin(time_sec * 5.2 + float(i) * 1.9);
			float gain = min(pl.w, 1.15) * bloom_vis * flicker * bloom_env;

			float core = exp(-dist_sq * (1.0 / 56.25)) * 0.16;
			float mid = exp(-dist_sq * (1.0 / 361.0)) * 0.078;
			float outer = exp(-dist_sq * (1.0 / 1296.0)) * (0.026 + rain_w * 0.006);

			vec3 c_core = vec3(1.0, 0.9412, 0.7216);  // #FFF0B8
			vec3 c_mid = mix(vec3(1.0, 0.7216, 0.3608), vec3(1.0, 0.7804, 0.4235), rain_w * 0.35);   // #FFB85C warmed in rain
			vec3 c_outer = mix(vec3(0.98, 0.48, 0.20), vec3(1.00, 0.56, 0.24), rain_w * 0.35);       // #FA7A33 warmed in rain

			bloom_rgb_raw += (c_core * core + c_mid * mid + c_outer * outer) * gain;
			bloom_a_raw += (core + mid + outer) * gain;
		}
		if (bloom_a_raw > 0.002) {
			float bloom_a = bloom_a_raw / (1.0 + bloom_a_raw * 2.6);
			vec3 bloom_col = bloom_rgb_raw / max(bloom_a_raw, 0.0001);
			accum_rgb += bloom_col * bloom_a;
			accum_alpha += bloom_a;
		}
	}

	if (accum_alpha < 0.002) {
		discard;
	}

	vec3 final_rgb = accum_rgb / max(accum_alpha, 0.0001);
	COLOR = vec4(clamp(final_rgb, 0.0, 1.0), clamp(accum_alpha, 0.0, 0.72));
}
