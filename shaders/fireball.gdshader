shader_type spatial;
// A cartoon fireball in hard bands, like an arcade explosion sprite: white-hot where it faces the
// camera, then yellow, orange and red toward the rim. As `progress` runs 0 -> 1 the bands cool into
// dark smoke and the ball erodes away in chunks, from the rim inward.
render_mode unshaded, cull_back, depth_draw_opaque;

uniform vec3 hot : source_color = vec3(1.0, 0.98, 0.86);
uniform vec3 yellow : source_color = vec3(1.0, 0.84, 0.25);
uniform vec3 orange : source_color = vec3(1.0, 0.5, 0.12);
uniform vec3 red : source_color = vec3(0.86, 0.18, 0.16);
uniform vec3 smoke : source_color = vec3(0.23, 0.18, 0.22);

varying vec3 local;
varying flat float progress; // Each ball of the MultiMesh carries its own progress and seed.
varying flat float seed;

float hash(vec3 p, float salt) {
	p = fract(p * 0.3183099 + vec3(0.1, 0.2, 0.3) + salt);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float noise(vec3 p, float salt) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i, salt), hash(i + vec3(1, 0, 0), salt), f.x), mix(hash(i + vec3(0, 1, 0), salt), hash(i + vec3(1, 1, 0), salt), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1), salt), hash(i + vec3(1, 0, 1), salt), f.x), mix(hash(i + vec3(0, 1, 1), salt), hash(i + vec3(1, 1, 1), salt), f.x), f.y), f.z);
}

void vertex() {
	local = VERTEX;
	progress = INSTANCE_CUSTOM.x;
	seed = INSTANCE_CUSTOM.y;
}

void fragment() {
	float facing = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float n = noise(local * 3.0 + seed * 7.0, seed);
	// Rim erodes first; the whole ball is gone by the end.
	if (n * 0.6 + facing * 0.4 < progress * 1.15 - 0.1) {
		discard;
	}
	float heat = facing * 1.1 + (n - 0.5) * 0.35 - progress * 1.3;
	vec3 c = smoke;
	if (progress < 0.07) {
		// The first frames are white-hot through and through: a flash, then the bands.
		c = hot;
	} else if (heat > 0.75) {
		c = hot;
	} else if (heat > 0.5) {
		c = yellow;
	} else if (heat > 0.25) {
		c = orange;
	} else if (heat > 0.02) {
		c = red;
	}
	ALBEDO = c;
}
