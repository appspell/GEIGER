shader_type spatial;
render_mode cull_back;
#include "res://shaders/seasons.gdshaderinc"

// Surface detail comes only from imported generated bitmap layers.
// Biome weights remain shared with placement; no shader-generated surface noise.
uniform sampler2D territory : filter_linear;
uniform sampler2DArray ground_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray ground_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform float time_s = 0.0;
varying vec3 w_pos;
varying float kind;
varying float field;

void vertex() {
	w_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	kind = COLOR.r * 3.0;
	field = COLOR.g;
	// X/Z UV frame, required for correct tangent-space normal maps.
	TANGENT = normalize(vec3(1.0, -NORMAL.x / max(NORMAL.y, 0.05), 0.0));
	BINORMAL = normalize(cross(NORMAL, TANGENT));
}

void fragment() {
	vec2 uv = w_pos.xz * 0.45;
	vec4 sw = season_weights(w_pos.xz);
	vec3 grass = texture(ground_color, vec3(uv, 0.0)).rgb;
	vec3 leaves = texture(ground_color, vec3(uv, 1.0)).rgb;
	vec3 snow = texture(ground_color, vec3(uv, 2.0)).rgb;
	vec3 world_n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float slope = 1.0 - smoothstep(0.5, 0.88, world_n.y);
	vec3 weights = pow(abs(world_n), vec3(4.0));
	weights /= max(0.001, weights.x + weights.y + weights.z);
	vec3 rock = texture(ground_color, vec3(w_pos.zy * 0.35, 3.0)).rgb * weights.x
		+ texture(ground_color, vec3(w_pos.xz * 0.35, 3.0)).rgb * weights.y
		+ texture(ground_color, vec3(w_pos.xy * 0.35, 3.0)).rgb * weights.z;
	float rough_tile = clamp(1.0 - abs(kind - 1.0), 0.0, 1.0) * 0.38;
	vec3 spring = grass * vec3(0.62, 0.87, 0.55);
	vec3 meadow = mix(grass * vec3(0.88, 0.86, 0.66), leaves * vec3(0.95, 0.88, 0.65), field * 0.65);
	vec3 color = snow * sw.x + spring * sw.y + meadow * sw.z + leaves * sw.w;
	color = mix(color, rock, max(slope, rough_tile));
	float cap = max(smoothstep(5.5, 7.0, w_pos.y), sw.x * 0.7) * smoothstep(0.6, 0.9, world_n.y);
	color = mix(color, snow, cap);
	float wet = 1.0 - smoothstep(-0.6, 0.15, w_pos.y);
	color *= mix(1.0, 0.6, wet);
	vec3 detail = texture(ground_normal, vec3(uv, 0.0)).rgb * (sw.y + sw.z)
		+ texture(ground_normal, vec3(uv, 1.0)).rgb * sw.w
		+ texture(ground_normal, vec3(uv, 2.0)).rgb * sw.x;
	NORMAL_MAP = detail;
	NORMAL_MAP_DEPTH = mix(0.45, 0.12, slope);
	vec4 terr = texture(territory, w_pos.xz / map_size);
	float own = max(terr.r, terr.g);
	float edge = (1.0 - smoothstep(0.0, 0.035, abs(own - 0.45))) * smoothstep(0.8, 0.95, world_n.y);
	ALBEDO = color;
	ROUGHNESS = mix(mix(0.92, 0.65, sw.x), 0.4, wet);
	EMISSION = (vec3(0.2, 0.65, 0.9) * terr.r + vec3(0.9, 0.25, 0.13) * terr.g) * edge * 0.2;
}
