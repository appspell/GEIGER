shader_type spatial;
render_mode cull_disabled;

#include "res://shaders/seasons.gdshaderinc"

uniform float time_s = 0.0;

varying vec3 w_pos;

void vertex() {
	w_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 xz = w_pos.xz;
	vec4 sw = season_weights(xz);
	float r1 = s_noise(xz * 3.0 + vec2(time_s * 0.25, time_s * 0.1));
	float r2 = s_noise(xz * 7.0 - vec2(time_s * 0.4, -time_s * 0.2));
	vec3 n_tan = normalize(vec3((r1 - 0.5) * 0.6 + (r2 - 0.5) * 0.3, (r2 - 0.5) * 0.6, 1.0));
	// open water everywhere except winter, where ponds freeze to cracked ice
	float ice = sw.x;
	float cracks = smoothstep(0.02, 0.0, abs(s_noise(xz * 2.5) - 0.5)) * 0.6;
	vec3 water = vec3(0.07, 0.1, 0.1);
	vec3 icec = mix(vec3(0.68, 0.78, 0.84), vec3(0.45, 0.55, 0.62), cracks + s_noise(xz * 1.3) * 0.3);
	ALBEDO = mix(water, icec, ice);
	METALLIC = 0.0;
	ROUGHNESS = mix(0.04, 0.25, ice);
	SPECULAR = mix(0.9, 0.5, ice);
	NORMAL_MAP = mix(n_tan * 0.5 + 0.5, vec3(0.5, 0.5, 1.0), ice);
}
