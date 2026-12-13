shader_type spatial;
// Camera-facing health bar drawn on one quad, always on top of the scene.
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, shadows_disabled;

instance uniform float hp : hint_range(0.0, 1.0) = 1.0;
instance uniform vec4 fill : source_color = vec4(0.2, 0.85, 1.0, 1.0);

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	vec2 uv = UV;
	float edge = step(0.06, uv.y) * step(uv.y, 0.94) * step(0.015, uv.x) * step(uv.x, 0.985);
	vec3 bg = vec3(0.04, 0.05, 0.05);
	vec3 col = mix(bg, fill.rgb, step(uv.x, hp) * edge);
	ALBEDO = col;
	ALPHA = 0.92;
}
