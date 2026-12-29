shader_type canvas_item;
render_mode unshaded, blend_disabled;

// Single-pass GPU ping-pong trail updater supporting up to 512 simultaneous Gaussian dots per frame.
// Reads previous trail texture shifted by integer camera scroll, fades by fade_step, stamps all
// active brushes from the 512x2 RGBA32F brush_tex, and writes:
//   R = accumulated trail depth (0..1) for snow footprints and cart wheel ruts
//   G = exact new-paint delta max(0, R - faded) for triggering water wave impulses (>= 0.22)

uniform sampler2D prev_tex : filter_nearest, repeat_disable, hint_default_black;
uniform sampler2D brush_tex : filter_nearest, repeat_disable, hint_default_black;
uniform int dot_count = 0;
uniform vec2 canvas_size = vec2(512.0, 288.0);
uniform vec2 scroll_px = vec2(0.0);
uniform float fade_step = 0.0117647; // 3.0 / 255.0
uniform float ignore_prev = 0.0;
uniform float clear_all = 0.0;

void fragment() {
	if (clear_all > 0.5) {
		COLOR = vec4(0.0, 0.0, 0.0, 1.0);
	} else {
		vec2 csize = max(canvas_size, vec2(1.0));
		vec2 px = floor(UV * csize);

		float prev_r = 0.0;
		if (ignore_prev < 0.5) {
			vec2 prev_px = px + scroll_px;
			if (prev_px.x >= 0.0 && prev_px.y >= 0.0 && prev_px.x < csize.x && prev_px.y < csize.y) {
				prev_r = texture(prev_tex, (prev_px + 0.5) / csize).r;
			}
		}

		float faded = max(0.0, prev_r - fade_step);
		float c = faded;

		int n = clamp(dot_count, 0, 512);
		for (int i = 0; i < 512; i++) {
			if (i >= n) {
				break;
			}
			vec4 d0 = texelFetch(brush_tex, ivec2(i, 0), 0);
			float dx = px.x - d0.x;
			float dy = px.y - d0.y;
			float rx = max(d0.z, 0.5);
			float ry = max(d0.w, 0.5);
			if (abs(dx) > rx * 2.5 || abs(dy) > ry * 2.5) {
				continue;
			}
			float peak = texelFetch(brush_tex, ivec2(i, 1), 0).r;
			vec2 dd = vec2(dx / rx, dy / ry);
			float val = peak * exp(-dot(dd, dd));
			c = max(c, val);
		}

		float fresh = max(0.0, c - faded);
		COLOR = vec4(clamp(c, 0.0, 1.0), clamp(fresh, 0.0, 1.0), 0.0, 1.0);
	}
}
