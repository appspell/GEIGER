shader_type spatial;
render_mode cull_disabled;

uniform vec3 team_color : source_color = vec3(0.2, 0.8, 1.0);
uniform float time_s = 0.0;

void vertex() {
	// cloth ripples grow towards the free edge (UV.x = 1)
	float k = UV.x;
	VERTEX.z += sin(UV.x * 9.0 - time_s * 5.0) * 0.06 * k + sin(UV.y * 5.0 + time_s * 3.0) * 0.02 * k;
	VERTEX.y -= k * k * 0.05;
}

void fragment() {
	// faded cloth with a dark band and a pale chevron emblem
	vec3 c = team_color * 0.75;
	float band = step(0.38, UV.y) * step(UV.y, 0.62);
	c = mix(c, vec3(0.12, 0.11, 0.1), band * 0.6);
	float chev = step(abs(UV.y - 0.5) * 1.2, 0.35 - abs(UV.x - 0.3) * 1.4);
	c = mix(c, vec3(0.85, 0.82, 0.74), chev * (1.0 - band));
	ALBEDO = c;
	ROUGHNESS = 0.9;
	BACKLIGHT = c * 0.4;
}
