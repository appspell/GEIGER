// Shared four-season biome blending. Each map corner has a season:
// x = player corner (low x, high z), y = enemy corner (high x, low z),
// z = top-left corner, w = bottom-right corner. Seasons: 0 winter, 1 spring, 2 summer, 3 autumn.
uniform vec4 corner_season = vec4(2.0, 0.0, 1.0, 3.0);
uniform vec2 map_size = vec2(64.0, 64.0);

float s_hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float s_noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(s_hash(i), s_hash(i + vec2(1, 0)), f.x), mix(s_hash(i + vec2(0, 1)), s_hash(i + vec2(1, 1)), f.x), f.y);
}
float s_fbm(vec2 p) { return s_noise(p) * 0.55 + s_noise(p * 2.1) * 0.3 + s_noise(p * 4.3) * 0.15; }

// Weight of each season (winter, spring, summer, autumn) at a world position.
vec4 season_weights(vec2 xz) {
	vec2 uv = xz / map_size;
	// wobble the borders so they read as natural ecotones, not straight lines
	uv += (vec2(s_fbm(xz * 0.07), s_fbm(xz * 0.07 + 17.0)) - 0.5) * 0.22;
	uv = clamp(uv, 0.0, 1.0);
	vec4 cw = vec4((1.0 - uv.x) * uv.y, uv.x * (1.0 - uv.y), (1.0 - uv.x) * (1.0 - uv.y), uv.x * uv.y);
	cw = pow(cw, vec4(3.0));
	cw /= max(1e-4, cw.x + cw.y + cw.z + cw.w);
	vec4 sw = vec4(0.0);
	for (int i = 0; i < 4; i++) {
		int s = int(corner_season[i] + 0.5);
		sw[s] += cw[i];
	}
	return sw;
}
