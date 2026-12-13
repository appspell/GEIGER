shader_type spatial;
// Imported raster flake facing the camera, fading out when it
// drifts close to the lens so it never fills the screen as a white square.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec4 tint : source_color = vec4(0.95, 0.97, 1.0, 0.9);
uniform float near_fade = 3.0;
uniform sampler2D flake_texture : source_color, filter_linear_mipmap, repeat_disable;

varying float cam_dist;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	cam_dist = length((MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz);
}

void fragment() {
	vec4 flake = texture(flake_texture, UV);
	ALBEDO = tint.rgb * flake.rgb;
	ALPHA = tint.a * flake.a * smoothstep(near_fade * 0.4, near_fade, cam_dist);
}
