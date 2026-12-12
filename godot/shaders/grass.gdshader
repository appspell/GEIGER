shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap;

#include "res://shaders/seasons.gdshaderinc"

// INSTANCE_CUSTOM.r = 1 inside farm fields, .g = random 0..1
uniform float time_s = 0.0;

varying float tip;
varying vec3 tint;

void vertex() {
	vec3 base = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec4 sw = season_weights(base.xz);
	float field = INSTANCE_CUSTOM.r;
	float rnd = INSTANCE_CUSTOM.g;
	tip = clamp(VERTEX.y / 0.35, 0.0, 1.0);
	// height per season: snow hides most blades, summer fields grow tall wheat
	float hgt = sw.x * 0.35 + sw.y * 0.75 + sw.z * mix(1.0, 1.55, field) + sw.w * 0.9;
	float cull = step(rnd, 1.0 - sw.x * 0.8); // most winter tufts vanish under snow
	VERTEX.y *= hgt * cull;
	VERTEX.xz *= cull;
	// wind: slow gusts plus fast flutter, stronger at the tips
	float gust = sin(base.x * 0.35 + time_s * 1.3) * 0.5 + sin(base.z * 0.5 + time_s * 0.9) * 0.3 + 0.4;
	float sway = (sin(time_s * 2.4 + base.x * 1.7 + base.z * 1.3) * 0.35 + gust) * tip * tip;
	VERTEX.x += sway * 0.07;
	VERTEX.z += sway * 0.035;
	vec3 winter = vec3(0.55, 0.52, 0.42);
	vec3 spring = mix(vec3(0.3, 0.45, 0.14), vec3(0.42, 0.55, 0.2), rnd);
	vec3 summer = mix(mix(vec3(0.3, 0.42, 0.12), vec3(0.45, 0.5, 0.17), rnd), vec3(0.78, 0.62, 0.28), field);
	vec3 autumn = mix(vec3(0.62, 0.42, 0.14), vec3(0.55, 0.26, 0.1), rnd);
	tint = winter * sw.x + spring * sw.y + summer * sw.z + autumn * sw.w;
}

void fragment() {
	ALBEDO = tint * mix(0.45, 1.15, tip);
	ROUGHNESS = 0.85;
	BACKLIGHT = vec3(0.25) * tip;
}
