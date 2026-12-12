shader_type spatial;
render_mode cull_back;

#include "res://shaders/seasons.gdshaderinc"

// COLOR.r = tile kind / 3 (flat, rough, chasm, wall); COLOR.g = 1 inside farm fields.
uniform sampler2D territory : filter_linear; // r = player, g = enemy influence
uniform sampler2D detail_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform float time_s = 0.0;

varying vec3 w_pos;
varying float kind;
varying float field;

void vertex() {
	w_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	kind = COLOR.r * 3.0;
	field = COLOR.g;
}

vec3 ground_for(int s, float n, float n2, float rough_k, float fld) {
	if (s == 0) { // winter: snow with wind-scoured darker patches
		return mix(vec3(0.7, 0.73, 0.77), vec3(0.42, 0.45, 0.46), smoothstep(0.62, 0.8, n2) * 0.6 + rough_k * 0.3);
	} else if (s == 1) { // spring: fresh grass, mud, lingering snow
		vec3 c = mix(vec3(0.24, 0.34, 0.13), vec3(0.33, 0.42, 0.17), n);
		c = mix(c, vec3(0.3, 0.24, 0.16), smoothstep(0.55, 0.75, n2) * 0.7 + rough_k * 0.6);
		return mix(c, vec3(0.72, 0.74, 0.77), smoothstep(0.78, 0.86, n2 * 0.7 + n * 0.35));
	} else if (s == 2) { // summer: lush meadow and golden wheat fields
		vec3 c = mix(vec3(0.27, 0.36, 0.12), vec3(0.4, 0.44, 0.16), n);
		c = mix(c, vec3(0.62, 0.5, 0.24), fld);
		return mix(c, vec3(0.42, 0.33, 0.2), rough_k * 0.7);
	}
	// autumn: ochre grass, rust leaf litter
	vec3 c = mix(vec3(0.45, 0.33, 0.14), vec3(0.56, 0.36, 0.12), n);
	c = mix(c, vec3(0.42, 0.18, 0.08), smoothstep(0.6, 0.8, n2) * 0.6);
	return mix(c, vec3(0.35, 0.26, 0.17), rough_k * 0.7);
}

void fragment() {
	vec2 xz = w_pos.xz;
	vec4 sw = season_weights(xz);
	float n = s_fbm(xz * 0.35);
	float n2 = s_fbm(xz * 0.9 + 9.0);
	float rough_k = clamp(1.0 - abs(kind - 1.0), 0.0, 1.0);
	vec3 world_n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float slope = 1.0 - smoothstep(0.65, 0.9, world_n.y);

	vec3 col = vec3(0.0);
	for (int i = 0; i < 4; i++) col += ground_for(i, n, n2, rough_k, field) * sw[i];

	// rock faces on slopes and hills, snow-capped in winter
	vec3 rock = mix(vec3(0.33, 0.31, 0.28), vec3(0.46, 0.44, 0.4), s_noise(xz * 3.0 + w_pos.y * 4.0));
	rock *= 0.85 + 0.15 * sin(w_pos.y * 18.0 + s_noise(xz) * 3.0); // strata
	col = mix(col, rock, slope);
	float snow_cap = sw.x * smoothstep(0.55, 0.85, world_n.y);
	col = mix(col, vec3(0.72, 0.75, 0.79), snow_cap * step(0.4, w_pos.y));
	// wet dark banks around ponds
	col *= 1.0 - (1.0 - smoothstep(-0.7, -0.1, w_pos.y)) * 0.45;

	// team territory: soft tint and a crisp edge line
	vec4 terr = texture(territory, xz / map_size);
	float own = max(terr.r, terr.g);
	vec3 tint = vec3(0.2, 0.75, 1.0) * terr.r + vec3(1.0, 0.3, 0.2) * terr.g;
	float flat_k = smoothstep(0.8, 0.95, world_n.y);
	float edge = (1.0 - smoothstep(0.0, 0.06, abs(own - 0.45))) * flat_k;

	ALBEDO = col;
	ROUGHNESS = mix(0.95, 0.55, sw.x * (1.0 - slope)); // packed snow has a soft sheen
	NORMAL_MAP = texture(detail_normal, xz * 0.6).rgb;
	NORMAL_MAP_DEPTH = 0.6 + slope;
	EMISSION = tint * (0.04 + edge * 0.5);
}
