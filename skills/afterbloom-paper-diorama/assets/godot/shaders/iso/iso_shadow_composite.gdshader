shader_type canvas_item;
render_mode unshaded;

// Original Reedlight + Rivervale clipped dual cast-shadow composite shader.
// Renders crisp cool slate-indigo (#202A44) directional Day/Dusk pixel-true silhouette shadows
// across meadow, cobblestones, AND river surfaces, plus deep radial Night lantern shadows,
// strictly clipped to diorama_island_clip.png (legacy 28x28) OR continent diamond bounds (96x96)
// with ZERO spill onto archival cream paper and ZERO double-darkening overlap!
// Step 14C: preserves 100% crisp pixel-true silhouette quantization & opacity while gently
// cooling Day cast shadows toward winter slate-blue when season_winter > 0.

uniform sampler2D shadow_tex : filter_nearest, hint_default_transparent;
uniform sampler2D island_clip_tex : filter_nearest, hint_default_black;
uniform float dusk_amount : hint_range(0.0, 1.0) = 0.0;
uniform float night_amount : hint_range(0.0, 1.0) = 0.0;
uniform float rain_amount : hint_range(0.0, 1.0) = 0.0;
uniform float season_winter : hint_range(0.0, 1.0) = 0.0;
uniform float use_island_clip : hint_range(0.0, 1.0) = 1.0;
uniform vec2 shadow_world_origin = vec2(0.0, 0.0);
uniform vec2 shadow_world_size = vec2(1024.0, 576.0);
uniform float continent_grid_size = 96.0;

void fragment() {
	if (use_island_clip > 0.5) {
		float island_mask = texture(island_clip_tex, UV).a;
		if (island_mask < 0.5) {
			discard;
		}
	} else {
		vec2 wp = shadow_world_origin + UV * shadow_world_size;
		float half_span = (continent_grid_size - 1.0) * 0.5;
		float dx = wp.x / 16.0;
		float dy = wp.y / 8.0 + 2.0 * half_span;
		float rx = 0.5 * (dy + dx);
		float rz = 0.5 * (dy - dx);
		if (rx > continent_grid_size - 0.15 || rz > continent_grid_size - 0.15 || rx < -4.5 || rz < -4.5) {
			discard;
		}
	}

	vec4 sh = texture(shadow_tex, UV);
	float density = clamp(sh.a, 0.0, 1.0);
	if (density < 0.01) {
		discard;
	}

	float dusk_w = clamp(dusk_amount, 0.0, 1.0);
	float night_w = clamp(night_amount, 0.0, 1.0);
	float rain_w = clamp(rain_amount, 0.0, 1.0);

	// Crisp Pixel-Art Silhouette Quantization: snap directional sunlight silhouette coverage
	// so gables, chimneys, branches, and villager limbs have razor-crisp pixel-art steps
	// with uniform merged opacity (zero ugly double-alpha blotches).
	if (night_w < 0.5) {
		density = (density >= 0.45) ? 1.0 : ((density >= 0.18) ? floor(density * 3.0 + 0.5) / 3.0 : 0.0);
		if (density < 0.01) {
			discard;
		}
	}

	// Crisp cool slate-indigo shadow tint (#202A44 Day, subtly cooled toward slate-blue in Winter
	// -> twilight plum Dusk -> deep radial Night).
	vec3 col_day = vec3(0.070, 0.146, 0.297);
	col_day = mix(col_day, vec3(0.16, 0.24, 0.39), clamp(season_winter, 0.0, 1.0) * 0.60);
	vec3 col_dusk = vec3(0.105, 0.099, 0.315);  // twilight plum-indigo
	vec3 col_night = vec3(0.0392, 0.0549, 0.1176); // deep Rivervale radial shadow indigo

	vec3 shadow_col = mix(col_day, col_dusk, dusk_w);
	shadow_col = mix(shadow_col, col_night, night_w);

	// Grounded unmistakable cast shadow opacity: 0.41 Day (0.23 Rain) -> 0.49 Dusk -> 0.58 radial Night.
	float day_op = mix(0.41, 0.23, rain_w);
	float dusk_op = mix(0.49, 0.29, rain_w);
	float night_op = 0.58;

	float target_opacity = mix(day_op, dusk_op, dusk_w);
	target_opacity = mix(target_opacity, night_op, night_w);

	COLOR = vec4(shadow_col, clamp(density * target_opacity, 0.0, 0.72));
}
