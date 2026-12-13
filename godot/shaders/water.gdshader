shader_type spatial;
render_mode cull_disabled;

#include "res://shaders/seasons.gdshaderinc"

uniform float time_s = 0.0;
// Reuse the generated wind-ripple snow maps for frost and small surface waves.
// Motion is UV advection; surface detail is always sampled from bitmaps.
uniform sampler2D frost_color : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D ripple_normal : hint_normal, filter_linear_mipmap, repeat_enable;

varying vec3 w_pos;

void vertex() {
	w_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	TANGENT = vec3(1.0, 0.0, 0.0);
	BINORMAL = vec3(0.0, 0.0, -1.0);
}

void fragment() {
	vec2 xz = w_pos.xz;
	vec4 sw = season_weights(xz);
	vec3 r1 = texture(ripple_normal, xz * 0.65 + vec2(time_s * 0.018, time_s * 0.009)).rgb;
	vec3 r2 = texture(ripple_normal, xz * 1.1 - vec2(time_s * 0.012, -time_s * 0.016)).rgb;
	// Open water except in winter, where ponds freeze under windblown frost.
	float ice = sw.x;
	vec3 water = vec3(0.07, 0.1, 0.1);
	vec3 icec = texture(frost_color, xz * 0.45).rgb * vec3(0.64, 0.76, 0.84);
	ALBEDO = mix(water, icec, ice);
	METALLIC = 0.0;
	ROUGHNESS = mix(0.16, 0.38, ice);
	SPECULAR = mix(0.9, 0.5, ice);
	NORMAL_MAP = mix(mix(r1, r2, 0.5), texture(ripple_normal, xz * 0.45).rgb, ice);
	NORMAL_MAP_DEPTH = mix(0.18, 0.3, ice);
}
