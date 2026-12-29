shader_type canvas_item;
render_mode unshaded;

// At the basin's sort depth, restore the already-lit surface for pixels
// that occlude distant props. Preserve the stock river, snow and shadows.
uniform sampler2D landscape : hint_screen_texture, repeat_disable, filter_nearest;

void fragment() {
	if (texture(TEXTURE, UV).a < 0.5) {
		discard;
	}
	COLOR = texture(landscape, SCREEN_UV);
}
