shader_type spatial;
render_mode diffuse_lambert_wrap;

// Tree crowns. COLOR (multimesh instance colour) is the leaf colour for the season;
// conifers in winter get snow on their upward-facing needles.
uniform sampler2D surface_color : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D surface_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D snow_color : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D snow_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform float time_s = 0.0;
uniform float snow = 0.0; // per-material: 1 for snowy firs
uniform float sway_amount = 0.04;

varying vec3 w_normal;

void vertex() {
	vec3 base = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float k = clamp((VERTEX.y - 0.4) / 1.8, 0.0, 1.0);
	float s = sin(time_s * 1.7 + base.x * 0.9 + base.z * 0.7) * sway_amount * k;
	VERTEX.x += s;
	VERTEX.z += s * 0.6;
	w_normal = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
}

void fragment() {
	vec3 surface = texture(surface_color, UV * 2.0).rgb;
	float value = dot(surface, vec3(0.3, 0.6, 0.1));
	vec3 c = COLOR.rgb * (0.55 + value * 1.5);
	NORMAL_MAP_DEPTH = 0.35;
	float up = smoothstep(0.35, 0.8, normalize(w_normal).y);
	NORMAL_MAP = mix(texture(surface_normal, UV * 2.0).rgb, texture(snow_normal, UV).rgb, up * snow);
	ALBEDO = mix(c, texture(snow_color, UV).rgb * vec3(0.88, 0.94, 1.0), up * snow);
	ROUGHNESS = 0.9;
	BACKLIGHT = c * 0.25;
}
