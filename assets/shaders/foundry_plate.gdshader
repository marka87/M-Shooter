shader_type spatial;

uniform sampler2D wear : repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 pos;
varying vec3 facing;

void vertex() {
	pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	facing = abs(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	bool floor_plate = facing.y > 0.5;
	vec2 p = floor_plate ? pos.xz : vec2(facing.x > 0.5 ? pos.z : pos.x, pos.y);
	vec2 size = floor_plate ? vec2(2.0) : vec2(4.0, 2.0);
	vec2 tile = floor(p / size);
	vec2 edge = size * (0.5 - abs(fract(p / size) - 0.5));
	float aa = max(0.002, max(fwidth(p.x), fwidth(p.y)) * 0.5);
	float seam = min(edge.x, edge.y);
	float groove = 1.0 - smoothstep(0.012 - aa, 0.012 + aa, seam);
	float rim = 1.0 - smoothstep(0.026 - aa, 0.026 + aa, seam);
	float bolt = length(edge - 0.105);
	float socket = 1.0 - smoothstep(0.035 - aa, 0.035 + aa, bolt);
	float head = 1.0 - smoothstep(0.021 - aa, 0.021 + aa, bolt);

	float grain = texture(wear, p * vec2(0.24, 2.8)).r;
	float dirt = texture(wear, p * 0.14).r;
	float variation = fract(dot(tile, vec2(0.317, 0.713)));
	vec3 steel = vec3(0.085, 0.115, 0.155) * (0.38 + variation * 0.25 + grain * 0.7 + dirt * 0.36);
	steel *= 1.0 + rim * 0.9 - groove * 1.8 - socket * 0.9 + head * 1.1;
	// Abgenutzte Leitlinien unter den Bruecken, Warnstreifen am Wandsockel.
	float stripe;
	if (floor_plate) {
		stripe = 1.0 - smoothstep(0.045 - aa, 0.045 + aa, abs(abs(pos.z) - 1.72));
		stripe *= smoothstep(5.0, 5.1, abs(pos.x));
	} else {
		float band = abs(mod(pos.y, 8.0) - 0.37);
		stripe = (1.0 - smoothstep(0.13 - aa, 0.13 + aa, band)) * step(0.5, fract((p.x + p.y) * 1.65));
	}
	stripe *= smoothstep(0.26, 0.53, grain * 0.6 + dirt * 0.4) * (1.0 - groove);
	ALBEDO = mix(steel, vec3(0.92, 0.42, 0.045), stripe);
	EMISSION = ALBEDO * 0.18;
	METALLIC = 0.48 - 0.35 * stripe;
	ROUGHNESS = 0.26 + dirt * 0.4 + groove * 0.2;
}
