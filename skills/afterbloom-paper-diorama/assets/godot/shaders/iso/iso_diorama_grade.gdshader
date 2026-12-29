shader_type canvas_item;
render_mode unshaded;

// Original Reedlight + Rivervale editorial normal-mapped multi-light 2:1 isometric pixel shader
// extended with Step 14C staged pixel-art snow replacement, winter cooling, and top-left sunlit
// trail snow dents (footprints & cart wheel ruts).
// 100% backward-compatible with Stage 0 iso_diorama_sample.tscn when has_snow_map < 0.5,
// has_trail < 0.5, snow_stage == 0, winter_cool <= 0.001, and season_winter <= 0.001.

uniform float dusk_amount : hint_range(0.0, 1.0) = 0.0;
uniform float night_amount : hint_range(0.0, 1.0) = 0.0;
uniform float rain_amount : hint_range(0.0, 1.0) = 0.0;
uniform float season_summer : hint_range(0.0, 1.0) = 0.0;
uniform float season_autumn : hint_range(0.0, 1.0) = 0.0;
uniform float season_winter : hint_range(0.0, 1.0) = 0.0;
uniform float hover_highlight : hint_range(0.0, 1.0) = 0.0;
uniform float ghost_mode : hint_range(0.0, 1.0) = 0.0;
uniform vec4 ghost_tint : source_color = vec4(0.84, 0.96, 0.78, 0.62);

uniform sampler2D emit_tex : filter_nearest, hint_default_black;
uniform float has_emit : hint_range(0.0, 1.0) = 0.0;
uniform sampler2D normal_tex : filter_nearest, hint_default_black;
// Architecture uses authored stone, rolled metal and bronze palette ramps.
uniform bool architectural_finish = false;
uniform bool foliage_finish = false;
uniform bool ground_finish = false;
uniform float has_normal : hint_range(0.0, 1.0) = 0.0;
uniform float flip_normal_x : hint_range(0.0, 1.0) = 0.0;

uniform vec3 sun_dir = vec3(-0.60, 0.72, 0.35);
uniform vec4 point_lights[8];
uniform int point_light_count = 0;

// Dynamic gusting wind sway & crown micro-flutter uniforms (all default to 0.0 / calm so static
// buildings, terrain, bridges, stumps, deposits, and Stage 0 diorama have 0% change & zero overhead).
uniform float wind_strength : hint_range(0.0, 1.0) = 0.0;
uniform float wind_gust : hint_range(0.0, 1.0) = 0.0;
uniform vec2 wind_dir_screen = vec2(0.92, 0.39);
uniform float wind_wave_phase = 0.0;
uniform float wind_sway_amp : hint_range(0.0, 12.0) = 0.0;
uniform vec2 wind_uv_y_range = vec2(0.0, 1.0);
uniform float wind_smoke_mode : hint_range(0.0, 1.0) = 0.0;
uniform float wind_flutter_amp : hint_range(0.0, 2.5) = 0.0;
uniform float wind_cell_px_w : hint_range(0.0, 256.0) = 0.0;

// Staged pixel-art snow uniforms (all default off for 100% Stage 0 & Spring/Summer/Autumn parity).
uniform sampler2D snow_map : filter_nearest, hint_default_black;
uniform float has_snow_map : hint_range(0.0, 1.0) = 0.0;
uniform int snow_stage = 0;
uniform float winter_cool : hint_range(0.0, 1.0) = 0.0;
uniform vec3 snow_tones[5];
// Optional rotation-aware world-space snow_map lookup for rotated legacy valley terrain (rot_index 1..3).
uniform float snow_world_remap : hint_range(0.0, 1.0) = 0.0;
uniform int snow_rot_index = 0;
uniform vec2 snow_world_origin = vec2(0.0);
uniform vec2 snow_world_size = vec2(512.0, 320.0);

// Optional auxiliary UV remap for split-tree clump sprites sharing an atlas normal/cap map.
uniform float aux_atlas_slots = 0.0;
uniform vec2 aux_uv_scale = vec2(1.0, 1.0);
uniform vec2 aux_uv_offset = vec2(0.0, 0.0);

// World-anchored GPU ping-pong trail snow-dent uniforms (default off; enabled strictly on ground).
uniform sampler2D trail_tex : filter_nearest, repeat_disable, hint_default_black;
uniform float has_trail : hint_range(0.0, 1.0) = 0.0;
uniform float trail_snow_dents_enabled : hint_range(0.0, 1.0) = 1.0;
uniform vec2 trail_origin = vec2(0.0);
uniform vec2 trail_size = vec2(512.0, 288.0);
uniform int dent_shallow = 90;
uniform int dent_deep = 166;

varying vec4 v_modulate;
varying vec2 v_world_pos;
varying vec2 v_anchor_world;
varying float v_norm_y;

vec3 get_snow_tone(int idx) {
	int k = clamp(idx, 0, 4);
	// Use caller-provided snow_tones if initialized; otherwise Afterbloom archival frost ramp (zero #FFFFFF).
	if (snow_tones[4].r + snow_tones[4].g + snow_tones[4].b > 0.01) {
		return snow_tones[k];
	}
	if (k == 0) {
		return vec3(0.4824, 0.5608, 0.6510); // #7B8FA6
	} else if (k == 1) {
		return vec3(0.6471, 0.7255, 0.8000); // #A5B9CC
	} else if (k == 2) {
		return vec3(0.7922, 0.8549, 0.8941); // #CADAE4
	} else if (k == 3) {
		return vec3(0.8941, 0.9255, 0.9412); // #E4ECF0
	}
	return vec3(0.9569, 0.9608, 0.9412);     // #F4F5F0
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

float sample_trail_lvl(vec2 tp) {
	if (tp.x < 0.0 || tp.y < 0.0 || tp.x >= trail_size.x || tp.y >= trail_size.y) {
		return 0.0;
	}
	return texture(trail_tex, (tp + 0.5) / max(trail_size, vec2(1.0))).r * 255.0;
}

void vertex() {
	v_modulate = COLOR;
	vec2 anchor_world = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xy;
	float uv_span = max(0.0001, wind_uv_y_range.y - wind_uv_y_range.x);
	float norm_y = clamp((UV.y - wind_uv_y_range.x) / uv_span, 0.0, 1.0);
	v_anchor_world = anchor_world;
	v_norm_y = norm_y;

	// Only smoke can deform as a continuous plume. Plant vertices stay
	// on their original pixel grid in calm air and in a full gust.
	if (wind_smoke_mode > 0.5 && wind_sway_amp > 0.001 && wind_strength > 0.001) {
		float top_w = 1.0 - norm_y;
		vec2 wdir = normalize(wind_dir_screen + vec2(0.0001, 0.0));
		float spatial_phase = dot(anchor_world, wdir) * 0.022 - wind_wave_phase;
		float smoke_wave = 0.75 + 0.25 * sin(spatial_phase * 1.3);
		float curl = (1.0 - smoothstep(0.0,0.20,abs(wdir.x))) * 0.14 * sin(spatial_phase * 1.7 + anchor_world.y * 0.04);
		VERTEX.x += wind_strength * wind_sway_amp * smoke_wave * (wdir.x + curl) * top_w;
		VERTEX.y += wind_strength * wind_sway_amp * 0.22 * (0.4 + 0.6 * max(0.0,wdir.y)) * top_w;
	}
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	// The shared reed and flower materials use flipped atlas regions.
	// Read the horizontal orientation before divergent branches and discard.
	bool reversed_spray = foliage_finish && wind_cell_px_w > 0.0 && dFdx(UV.x) < 0.0;
	vec2 sample_uv = UV;
	vec4 base = texture(TEXTURE, UV);
	if (base.a < 0.01) {
		discard;
	}
	// Tiny sprays use a pair of actual neighbouring texels. Swap a highlight
	// across a fold, never pull transparency into a leaf or a flower stem.
	if (wind_sway_amp > 0.0 && wind_smoke_mode < 0.5 && wind_strength > 0.035 && wind_cell_px_w > 1.0) {
		vec2 texel = floor(UV / TEXTURE_PIXEL_SIZE);
		float height = 1.0 - smoothstep(0.54, 0.82, v_norm_y);
		float edge = mod(texel.x,wind_cell_px_w);
		float dx = mod(edge,2.0) < 1.0 ? 1.0 : -1.0;
		float power = wind_strength * height * (1.0 - season_winter * 0.65);
		vec2 group = floor(texel * vec2(0.5,0.25));
		float field = dot(v_anchor_world,wind_dir_screen) * 0.022 - wind_wave_phase;
		float turn = sin(field * (3.1 + wind_flutter_amp) + 1.39*group.x + 2.6*group.y);
		if (turn > 1.0 - 0.38*power && edge+dx >= 0.0 && edge+dx < wind_cell_px_w) {
			vec2 other_uv = (texel + vec2(dx+0.5,0.5)) * TEXTURE_PIXEL_SIZE;
			vec4 other = texture(TEXTURE,other_uv);
			float leaf_green = min(base.g-base.r,other.g-other.r);
			if (other.a > 0.99 && leaf_green > -0.01 && abs(base.g-other.g) > 0.065) {
				sample_uv = other_uv;
				base = other;
			}
		}
	}

	vec2 aux_uv = sample_uv;
	if (aux_atlas_slots > 0.5) {
		aux_uv = vec2(fract(sample_uv.x * aux_atlas_slots), sample_uv.y);
	}
	aux_uv = aux_uv * aux_uv_scale + aux_uv_offset;

	vec3 raw_albedo = base.rgb;
	float raw_luma = dot(raw_albedo, vec3(0.299, 0.587, 0.114));
	// Protect ink outlines while allowing subtle velvety hue-integration (zero harsh sticker-black).
	float outline_protect = smoothstep(0.15, 0.32, raw_luma);

	// Refined Original Reedlight editorial chroma calibration (~17% quieter than raw cartoon hues).
	vec3 albedo = mix(vec3(raw_luma), raw_albedo, 0.83);
	// Slight warm ivory parchment harmony on pale plaster & sunlit stone without washing shadows.
	albedo *= mix(vec3(0.98, 0.98, 0.99), vec3(1.015, 1.00, 0.965), smoothstep(0.42, 0.88, raw_luma));
	float luma = dot(albedo, vec3(0.299, 0.587, 0.114));

	// Subtle 4-season editorial albedo grading (100% bypassed when Spring = all 0.0).
	float summer_w = clamp(season_summer, 0.0, 1.0);
	float autumn_w = clamp(season_autumn, 0.0, 1.0);
	float winter_w = clamp(season_winter, 0.0, 1.0);
	if (summer_w > 0.001) {
		// Whisper-warm sunlit vibrancy (+3% warmth) without touching archival ink outlines.
		vec3 sum_col = mix(vec3(luma), albedo, 1.05) * vec3(1.03, 1.012, 0.97);
		albedo = mix(albedo, sum_col, summer_w * outline_protect);
		luma = dot(albedo, vec3(0.299, 0.587, 0.114));
	}
	if (autumn_w > 0.001) {
		// Shift meadow & canopy greens gently toward rich golden amber-ochre & warm russet
		// while preserving terracotta roofs (r > g) and ink outlines untouched.
		float green_dom = clamp((albedo.g - max(albedo.r, albedo.b)) * 3.8, 0.0, 1.0);
		float sage_dom = clamp((albedo.g - albedo.b * 0.92) * 2.1, 0.0, 1.0) * clamp(1.0 - max(0.0, albedo.r - albedo.g) * 3.8, 0.0, 1.0);
		float foliage_mask = clamp(max(green_dom, sage_dom * 0.72), 0.0, 1.0) * outline_protect;
		vec3 russet_gold = vec3(
			albedo.g * 1.22 + albedo.r * 0.20,
			albedo.g * 0.84 + albedo.r * 0.11,
			albedo.b * 0.54
		);
		vec3 aut_col = mix(albedo * vec3(1.02, 0.99, 0.94), russet_gold, foliage_mask * 0.84);
		albedo = mix(albedo, aut_col, autumn_w * outline_protect);
		luma = dot(albedo, vec3(0.299, 0.587, 0.114));
	}
	if (winter_w > 0.001) {
		// Crisp frosted pale ivory-slate chill on meadow grass & cool winter daylight air.
		float winter_green = clamp((albedo.g - max(albedo.r, albedo.b)) * 3.2 + max(0.0, albedo.g - albedo.b) * 0.55, 0.0, 1.0)
			* clamp(1.0 - max(0.0, albedo.r - albedo.g) * 3.4, 0.0, 1.0);
		vec3 frosted_meadow = mix(albedo, vec3(luma * 0.94 + 0.15, luma * 0.98 + 0.17, luma * 1.04 + 0.21), 0.54 * winter_green);
		vec3 win_col = mix(vec3(luma), frosted_meadow, 0.85) * vec3(0.955, 0.985, 1.045);
		albedo = mix(albedo, win_col, winter_w * outline_protect);
		luma = dot(albedo, vec3(0.299, 0.587, 0.114));
	}

	// Pre-lighting Winter Cool air chill & subtle desaturation (ink-protected; 0% when winter_cool == 0).
	float wc = clamp(winter_cool, 0.0, 1.0);
	if (wc > 0.001) {
		vec3 w_grey = vec3(luma);
		vec3 cooled = (albedo * (1.0 - 0.35 * wc) + w_grey * (0.35 * wc)) * (1.0 + wc * vec3(-0.12, -0.05, 0.10));
		albedo = mix(albedo, clamp(cooled, 0.0, 1.0), outline_protect);
		luma = dot(albedo, vec3(0.299, 0.587, 0.114));
	}

	// Pre-lighting Staged Pixel-Art Snow Replacement + Sunlit Top-Left Snow Footprints & Cart Ruts.
	// Strictly gated on outline_protect > 0.25 (preserves archival ink outlines) and non-emissive pixels.
	bool is_snow_px = false;
	bool sampled_emit = false;
	vec4 em_cached = vec4(0.0);
	if (has_snow_map > 0.5 && snow_stage > 0 && outline_protect > 0.25) {
		vec4 sm = vec4(0.0);
		if (snow_world_remap > 0.5) {
			vec2 wp0 = unrotate_iso_world(v_world_pos, snow_rot_index);
			vec2 snow_uv = (wp0 - snow_world_origin) / max(snow_world_size, vec2(1.0));
			if (snow_uv.x >= 0.0 && snow_uv.y >= 0.0 && snow_uv.x <= 1.0 && snow_uv.y <= 1.0) {
				sm = texture(snow_map, snow_uv);
			}
		} else {
			sm = texture(snow_map, aux_uv);
		}
		int st = int(round(sm.r * 255.0));
		if (st > 0 && st <= snow_stage) {
			bool is_emit_px = false;
			if (has_emit > 0.5) {
				em_cached = texture(emit_tex, aux_uv);
				sampled_emit = true;
				if (em_cached.a > 0.05 && max(em_cached.r, max(em_cached.g, em_cached.b)) > 0.04) {
					is_emit_px = true;
				}
			}
			if (!is_emit_px) {
				is_snow_px = true;
				int tone_k = clamp(int(round(sm.g * 255.0)), 0, 4);

				// Trail snow dents: shadowed top/left inner wall + compressed floor + pale sunlit bottom-right lip.
				if (has_trail > 0.5 && trail_snow_dents_enabled > 0.5) {
					vec2 wp = floor(v_world_pos);
					vec2 tp = wp - trail_origin;
					if (tp.x >= 0.0 && tp.y >= 0.0 && tp.x < trail_size.x && tp.y < trail_size.y) {
						float sh = float(dent_shallow) - 0.5;
						float dp = float(dent_deep) - 0.5;
						vec2 inv_ts = 1.0 / max(trail_size, vec2(1.0));
						float c_here = texture(trail_tex, (tp + 0.5) * inv_ts).r * 255.0;
						float c_up = (tp.y >= 1.0) ? texture(trail_tex, (tp + vec2(0.5, -0.5)) * inv_ts).r * 255.0 : 0.0;
						float c_lf = (tp.x >= 1.0) ? texture(trail_tex, (tp + vec2(-0.5, 0.5)) * inv_ts).r * 255.0 : 0.0;

						if (c_here >= dp) {
							bool tl_wall = (c_up < dp || c_lf < dp);
							tone_k = max(tone_k - (tl_wall ? 3 : 2), 0);
						} else if (c_here >= sh) {
							bool tl_wall = (c_up < sh || c_lf < sh);
							tone_k = max(tone_k - (tl_wall ? 2 : 1), 0);
						} else if (c_up >= sh || c_lf >= sh) {
							tone_k = min(tone_k + 1, 4);
						}
					}
				}

				albedo = get_snow_tone(tone_k);
				luma = dot(albedo, vec3(0.299, 0.587, 0.114));
			}
		}
	}

	// Decode tangent normal (+X right, +Y UP, +Z toward viewer).
	vec3 N = vec3(0.0, 0.35, 0.93);
	if (has_normal > 0.5) {
		vec4 n_tex = texture(normal_tex, aux_uv);
		if (n_tex.a > 0.05) {
			vec3 decoded = n_tex.rgb * 2.0 - 1.0;
			if (flip_normal_x > 0.5 || reversed_spray) {
				decoded.x = -decoded.x;
			}
			float len_n = length(decoded);
			if (len_n > 0.01) {
				N = decoded / len_n;
			}
		}
	}

	float dusk_w = clamp(dusk_amount, 0.0, 1.0);
	float night_w = clamp(night_amount, 0.0, 1.0);
	float rain_w = clamp(rain_amount, 0.0, 1.0);

	vec3 L_sun = normalize(sun_dir);
	float sun_dot = dot(N, L_sun);
	float ndotl_raw = clamp(sun_dot, 0.0, 1.0);
	float ndotl = clamp(sun_dot * 0.5 + 0.5, 0.0, 1.0);

	// 1. Original Reedlight Editorial Day: warm paper-ivory sunlight + dusty slate-sage shadow relief.
	float day_relief = mix(0.83, 1.07, ndotl);
	vec3 day_tint = mix(vec3(0.89, 0.93, 0.99), vec3(1.025, 1.00, 0.955), smoothstep(0.30, 0.90, ndotl));
	vec3 day_rgb = albedo * mix(vec3(1.0), day_tint * day_relief, 0.28 + 0.72 * outline_protect);
	// Soften harsh near-black outlines gently toward velvety warm-umber archival ink.
	vec3 day_soft_ink = mix(raw_albedo, vec3(0.22, 0.18, 0.17), 0.22);
	day_rgb = mix(day_soft_ink, day_rgb, outline_protect);

	vec3 rgb = day_rgb;

	// 2. Architectural Dusk (Reedlight shop-lighting.jpg): cool plum-indigo shadow vs terracotta-gold sun.
	if (dusk_w > 0.001) {
		vec3 dusk_sun_col = vec3(1.22, 0.86, 0.56);
		vec3 dusk_amb_col = vec3(0.36, 0.34, 0.50);
		float dusk_lit = smoothstep(0.24, 0.84, ndotl);
		vec3 dusk_grade = mix(dusk_amb_col, dusk_sun_col, dusk_lit);
		vec3 dusk_rgb = albedo * dusk_grade + vec3(0.032, 0.014, 0.003) * ndotl_raw * outline_protect;
		vec3 dusk_ink = mix(raw_albedo * vec3(0.62, 0.55, 0.68), vec3(0.16, 0.14, 0.22), 0.30);
		dusk_rgb = mix(dusk_ink, dusk_rgb, outline_protect);
		rgb = mix(rgb, dusk_rgb, dusk_w);
	}

	// 3. Starry Night Chiaroscuro: deep cool slate-indigo ambient + upper-right moonlight rim.
	if (night_w > 0.001) {
		vec3 cool_albedo = mix(albedo, vec3(luma), 0.18);
		vec3 night_amb = vec3(0.21, 0.27, 0.44);
		const vec3 L_moon = vec3(0.421192, 0.722044, 0.551561);
		float moon_ndotl = clamp(dot(N, L_moon), 0.0, 1.0);
		vec3 moon_rim = vec3(0.15, 0.21, 0.33) * moon_ndotl * outline_protect;
		vec3 night_rgb = cool_albedo * (night_amb + moon_rim);
		// Deep cool slate-ink outlines (#192030) melt cleanly into starry night silhouettes.
		vec3 night_ink = mix(raw_albedo * vec3(0.26, 0.31, 0.45), vec3(0.098, 0.125, 0.188), 0.42);
		night_rgb = mix(night_ink, night_rgb, outline_protect);
		rgb = mix(rgb, night_rgb, night_w);
	}

	// Read the original palette before seasonal tinting. Specular light is
	// quantised to the exposed edges in the normal map, never the whole roof.
	// Broad leaf planes scatter most of the rain sheen. The highlights
	// painted onto individual shoots remain visible under overcast light.
	// Preserve the stepped albedo shapes. Light-facing grass moves towards
	// straw, while the shaded and wet slopes take on a cooler sky colour.
	if (ground_finish && !is_snow_px) {
		float green = smoothstep(0.075, 0.24, raw_albedo.g - raw_albedo.b)
			* (1.0 - smoothstep(0.0, 0.08, raw_albedo.r - raw_albedo.g));
		float meadow = green * (1.0 - winter_w) * (1.0 - autumn_w * 0.73);
		float seed = smoothstep(0.46, 0.97, raw_luma);
		vec3 grass = mix(vec3(0.36,0.55,0.34), vec3(0.83,0.87,0.48), seed);
		grass *= mix(vec3(1.0),vec3(1.10,0.99,0.88),summer_w);
		vec3 evening = mix(vec3(0.41,0.40,0.39), vec3(0.96,0.72,0.43), seed);
		vec3 moon = mix(vec3(0.10,0.17,0.26),vec3(0.31,0.43,0.48),seed);
		vec3 field = mix(mix(grass,evening,dusk_w),moon,night_w);
		rgb = mix(rgb,field * (0.965+ndotl*0.04),meadow * 0.84 * outline_protect);
	}
	if ((architectural_finish || foliage_finish) && !is_snow_px) {
		float light = smoothstep(-0.12,0.86,sun_dot);
		float leaf = foliage_finish ? 1.0 : 0.0;
		vec3 sky_fill = mix(vec3(0.78,0.90,1.08),vec3(0.70,0.96,1.08),leaf);
		vec3 sun = mix(vec3(1.055,1.02,0.94),vec3(1.02,1.08,0.91),leaf);
		// Slate roofs reflect the cool sky under rain. The rough plaster
		// underneath the eaves stays warm enough to read against its shadow.
		vec3 lit = rgb * mix(sky_fill,sun,light);
		vec3 bounce = albedo * vec3(0.58,0.62,0.85) + vec3(0.052,0.046,0.10);
		lit = mix(lit,bounce,dusk_w*(1.0-light*0.98)*0.68);
		rgb = mix(rgb,lit,(1.0-night_w)*outline_protect);
	}
	float wet_response = (foliage_finish || ground_finish) && !is_snow_px ? 0.34 : 1.0;
	if (architectural_finish && !is_snow_px && outline_protect > 0.25) {
		ivec3 key = ivec3(round(raw_albedo*255.0));
		int swatch = key.r*65536 + key.g*256 + key.b;
		bool steel = swatch==0x56616E || swatch==0x82909E || swatch==0xB8C4CF || swatch==0x464A57;
		bool copper = swatch==0xC4733B || swatch==0xE6A364;
		bool glass = swatch==0x627D8C || swatch==0x7AA7BF;
		bool stone = swatch==0x8A7E6B || swatch==0x9E937B || swatch==0xC2B79E ||
			swatch==0xD6CCB6 || swatch==0xEAE3D0 || swatch==0xEFE9D8 ||
			swatch==0xBFB092 || swatch==0xDFD2B6 || swatch==0xF3EAD6;
		bool timber = swatch==0x603F26 || swatch==0x784F28 || swatch==0x9E6E35 ||
			swatch==0xC6934B || swatch==0xE0B46C;
		bool tile = swatch==0x8C3A28 || swatch==0xA34730 || swatch==0xA95439 ||
			swatch==0xC85F40 || swatch==0xDF7B57;
		// A recessed joint receives less sky beneath its lip. Only shade
		// vertical structural faces. Ignore transparent neighbours, glass
		// and emissive panes, and keep the cap and blueprint paths clear.
		if ((stone || timber || tile) && N.y < 0.50 && has_normal > 0.5 && aux_atlas_slots < 0.5) {
			vec2 above = aux_uv - vec2(0.0, TEXTURE_PIXEL_SIZE.y * 2.0);
			vec4 lip = texture(normal_tex, max(above,vec2(0.0)));
			float ceiling = lip.a*smoothstep(0.67,0.90,lip.g)*step(0.0,above.y);
			float diffuse_sky = (1.0 - 0.50*night_w)*(1.0 - 0.27*rain_w);
			rgb *= vec3(1.0)-vec3(0.15,0.13,0.085)*ceiling*diffuse_sky;
		}
		if (timber || tile) {
			float diffuse = smoothstep(-0.34,0.95,sun_dot);
			rgb *= mix(vec3(0.84,0.86,0.93),vec3(1.04,1.01,0.97),diffuse);
			rgb *= 1.0 - rain_w * (timber ? 0.11 : 0.08);
			wet_response = timber ? 0.23 : 0.4;
		} else if (stone) {
			// The pores of cut stone absorb light on rainy days. Sky fill
			// cools the sheltered wall while the sun catches upper edges.
			float incidence = smoothstep(-0.05,0.96,sun_dot);
			vec3 diffuse = mix(vec3(0.82,0.87,0.96),vec3(1.02,1.00,0.97),incidence);
			rgb *= mix(diffuse,vec3(0.96),night_w);
			rgb *= 1.0 - rain_w*0.085;
			wet_response = 0.19;
		} else if (steel || copper || glass) {
			vec3 half_dir = normalize(L_sun + vec3(0.0,0.0,1.0));
			float focus = pow(max(dot(N,half_dir),0.0),steel ? 48.0 : 68.0);
			float glint = floor(focus*4.0 + 0.32)/4.0;
			vec3 sky_light = mix(vec3(0.77,0.89,1.0),vec3(1.0,0.69,0.37),dusk_w);
			sky_light = mix(sky_light,vec3(0.36,0.53,0.84),night_w);
			vec3 finish = copper ? vec3(1.0,0.71,0.39) : vec3(0.86,0.97,1.0);
			float sky = smoothstep(0.06,0.53,N.y);
			rgb *= mix(0.82,1.04,sky);
			rgb += finish*sky_light*(0.09*sky + glint*0.30*(1.0-rain_w*0.74));
			// A small cold return on slanted glass during showers.
			float highlight = smoothstep(0.68,0.96,N.y+0.21*N.z);
			rgb += sky_light * highlight * rain_w * (glass ? 0.082 : 0.039);
			wet_response = 0.54;
		}
	}

	// 4. Cozy Rain moody overcast darkening + wet roof/cobble specular sheen.
	if (rain_w > 0.001) {
		vec3 rain_grade = mix(vec3(0.79, 0.84, 0.94), vec3(0.75, 0.79, 0.91), night_w);
		rgb = mix(rgb, rgb * rain_grade, rain_w * (0.45 + 0.55 * outline_protect));
		const vec3 L_wet = vec3(-0.319002, 0.717755, 0.618067);
		float wet_ndotl = clamp(dot(N, L_wet), 0.0, 1.0);
		float w2 = wet_ndotl * wet_ndotl;
		float wet_spec = (w2 * w2 * w2) * 0.14 * rain_w * outline_protect;
		vec3 wet_col = mix(vec3(0.86, 0.93, 1.0), vec3(0.40, 0.52, 0.76), night_w);
		rgb += wet_col * wet_spec * wet_response;
	}

	// 4b. Winter delicate frost rim along upward normals (skipped where snow_map already placed crisp snow).
	if (winter_w > 0.001 && !is_snow_px) {
		float frost_rim = smoothstep(0.45, 0.88, N.y) * outline_protect;
		vec3 frost_col = mix(vec3(0.90, 0.94, 0.99), vec3(0.54, 0.66, 0.84), night_w);
		frost_col = mix(frost_col, vec3(0.86, 0.84, 0.93), dusk_w * 0.45);
		rgb = mix(rgb, mix(rgb, frost_col, 0.44), frost_rim * winter_w);
	}

	// 5. Real-Time Normal-Mapped Multi-Point Warm Honey-Amber Lantern Illumination.
	// In Winter/Snow (winter_warm_gate > 0), smoothly activates scalar max-channel soft-knee + Night
	// cold-moonlight suppression so lantern pools over pale snow stay rich honey-amber (R > G > B, zero clip)
	// while keeping 100% bit-exact parity for Stage 0 and Spring/Summer/Autumn!
	int count = clamp(point_light_count, 0, 8);
	if (count > 0) {
		float winter_warm_gate = clamp(max(max(winter_w, wc), (is_snow_px || snow_stage > 0) ? 1.0 : 0.0), 0.0, 1.0);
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
			vec2 d = v_world_pos - lp;
			vec2 d_iso = vec2(d.x, d.y * 1.46);
			float dist_sq = dot(d_iso, d_iso);
			if (dist_sq >= radius * radius) {
				continue;
			}
			float dist = sqrt(dist_sq);
			float norm_d = clamp(1.0 - dist / radius, 0.0, 1.0);
			float att = norm_d * norm_d * (1.60 - 0.60 * norm_d);

			vec3 L = normalize(vec3(lp.x - v_world_pos.x, -(lp.y - v_world_pos.y) + 18.0, 26.0));
			float p_ndotl = mix(0.42, 1.0, clamp(dot(N, L) * 0.65 + 0.35, 0.0, 1.0));

			float s1 = smoothstep(0.0, 0.46, att);
			float s2 = smoothstep(0.54, 0.94, att);
			vec3 lcol;
			if (winter_warm_gate >= 0.999) {
				lcol = mix(vec3(0.95, 0.38, 0.06), vec3(1.00, 0.64, 0.14), s1);
				lcol = mix(lcol, vec3(1.00, 0.80, 0.28), s2);
			} else {
				vec3 lcol_base = mix(vec3(0.88, 0.43, 0.16), vec3(1.00, 0.722, 0.329), s1);
				lcol_base = mix(lcol_base, vec3(1.00, 0.91, 0.62), s2);
				lcol = lcol_base;
				if (winter_warm_gate > 0.001) {
					vec3 lcol_win = mix(vec3(0.95, 0.38, 0.06), vec3(1.00, 0.64, 0.14), s1);
					lcol_win = mix(lcol_win, vec3(1.00, 0.80, 0.28), s2);
					lcol = mix(lcol_base, lcol_win, winter_warm_gate);
				}
			}

			light_accum += lcol * (att * p_ndotl * intensity);
		}

		float max_l = max(light_accum.r, max(light_accum.g, light_accum.b));
		if (max_l > 0.001) {
			float ink_gate = mix(0.26, 1.0, outline_protect);
			vec3 lc_base = light_accum / (vec3(1.0) + light_accum * 0.80);
			vec3 light_compressed = lc_base;
			float lamp_gain = 1.24 + 0.16 * dusk_w;
			vec3 warm_lift = vec3(0.044, 0.025, 0.008);

			if (winter_warm_gate > 0.001) {
				vec3 lc_scalar = light_accum / (1.0 + max_l * 0.72);
				light_compressed = mix(lc_base, lc_scalar, winter_warm_gate);
				if (night_w > 0.01) {
					float warm_pool = clamp(max_l / (1.0 + max_l * 0.72), 0.0, 1.0);
					float cool_suppress = smoothstep(0.04, 0.48, warm_pool) * 0.88 * night_w * outline_protect * winter_warm_gate;
					rgb = mix(rgb, rgb * vec3(1.14, 0.86, 0.42), cool_suppress);
				}
				float snow_gain = is_snow_px ? mix(0.96, 1.18, night_w) : 1.24;
				lamp_gain = mix(1.24, snow_gain, winter_warm_gate);
				warm_lift = mix(warm_lift, vec3(0.075, 0.038, 0.006), winter_warm_gate);
			}

			rgb += albedo * light_compressed * (lamp_gain * ink_gate);
			rgb += light_compressed * warm_lift * (outline_protect * outline_protect);
			if (rain_w > 0.01) {
				float wl = clamp(N.y * 0.68 + N.z * 0.72, 0.0, 1.0);
				float wl2 = wl * wl;
				float wet_lamp = (wl2 * wl2 * wl) * rain_w * outline_protect;
				rgb += light_compressed * (wet_lamp * 0.13 * wet_response);
			}
		}
	}

	// 6. Emissive glowing windows, BAKERY sign, Chapel stained glass, and lantern glass bulbs.
	//    Mullion-guarded & soft-shouldered so dark architectural ink stays crisp and Dusk/Night
	//    panes glow warm honey-amber without clipping into flat white (AB-026).
	if (has_emit > 0.5) {
		float emit_gain = clamp(dusk_w * (architectural_finish ? 0.60 : 0.42) + night_w * 1.04 + rain_w * 0.12 * (1.0 - night_w), 0.0, 1.08);
		if (emit_gain > 0.001) {
			vec4 em = sampled_emit ? em_cached : texture(emit_tex, aux_uv);
			// Let warm interiors bounce off the reveal, not the dark frame.
			// Sample on the same vertical strip to avoid cross-frame light.
			if (architectural_finish && em.a < 0.01 && outline_protect > 0.30 && !is_snow_px) {
				vec2 d = vec2(0.0, TEXTURE_PIXEL_SIZE.y*2.0);
				float aperture = texture(emit_tex,clamp(aux_uv-d,vec2(0.0),vec2(1.0))).a;
				aperture += texture(emit_tex,clamp(aux_uv+d,vec2(0.0),vec2(1.0))).a*0.55;
				rgb += vec3(0.14,0.068,0.018)*min(1.0,aperture)*outline_protect*emit_gain;
			}
			float mullion_guard = mix(0.22, 1.0, outline_protect);
			float em_mask = em.a * step(0.02, max(em.r, max(em.g, em.b))) * mullion_guard;
			if (em_mask > 0.01) {
				vec3 em_lit = em.rgb * emit_gain;
				float em_peak = max(em_lit.r, max(em_lit.g, em_lit.b));
				vec3 em_soft = em_lit / (1.0 + max(0.0, em_peak - 0.84) * 0.65);
				float replace_w = clamp(emit_gain * 0.78, 0.0, 0.88) * em_mask;
				rgb = rgb * (1.0 - replace_w) + em_soft * em_mask;
			}
		}
	}

	// Compress only the shoulder, keeping the hue of illuminated plaster and panes.
	if (architectural_finish) {
		float peak = max(rgb.r,max(rgb.g,rgb.b));
		float excess = max(peak-0.86,0.0);
		rgb *= (0.86 + excess/(1.0+excess*7.5)) / max(peak,0.86);
	}

	// 7. Gentle warm hover highlight on inspected or hovered buildings/props.
	if (hover_highlight > 0.001) {
		vec3 lift = vec3(0.13, 0.11, 0.07) * outline_protect;
		rgb = mix(rgb, rgb + lift, clamp(hover_highlight, 0.0, 1.0));
	}

	float out_alpha = base.a * v_modulate.a;

	// 8. Crisp translucent placement blueprint preview (valid cream-green or invalid terracotta).
	if (ghost_mode > 0.5) {
		vec3 tinted = mix(rgb * ghost_tint.rgb * 1.10, ghost_tint.rgb, 0.34);
		rgb = mix(rgb, tinted, outline_protect * 0.85 + 0.15);
		out_alpha = base.a * ghost_tint.a * v_modulate.a;
	}

	COLOR = vec4(clamp(rgb * v_modulate.rgb, 0.0, 1.0), clamp(out_alpha, 0.0, 1.0));
}
