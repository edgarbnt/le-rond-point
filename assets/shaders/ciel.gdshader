// Le ciel peint (ticket #251) : dégradé, soleil doux, nuages aux bords nets qui dérivent, étoiles la nuit.
// Les couleurs sont réglées par scripts/world/ambiance.gd selon la saison et l'heure.
shader_type sky;

uniform vec3 top_color : source_color = vec3(0.6, 0.75, 0.9);
uniform vec3 horizon_color : source_color = vec3(0.9, 0.92, 0.95);
uniform vec3 ground_color : source_color = vec3(0.5, 0.6, 0.4);
uniform vec3 cloud_color : source_color = vec3(1.0);
uniform vec3 cloud_shade : source_color = vec3(0.78, 0.8, 0.86);
uniform float cloud_cover : hint_range(0.0, 1.0) = 0.42;
uniform vec3 sun_color : source_color = vec3(1.0, 0.95, 0.85);
uniform float sun_visible : hint_range(0.0, 1.0) = 1.0;
uniform float night : hint_range(0.0, 1.0) = 0.0;
uniform sampler2D clouds : filter_linear_mipmap, repeat_enable;

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

void sky() {
	vec3 dir = EYEDIR;
	float y = dir.y;
	vec3 col = mix(horizon_color, top_color, smoothstep(0.0, 0.6, y));
	if (y < 0.0) {
		col = mix(horizon_color, ground_color, smoothstep(0.0, 0.2, -y));
	}
	// étoiles, la nuit seulement
	if (night > 0.01 && y > 0.05) {
		float s = step(0.9975, hash(floor(dir * 220.0)));
		col += vec3(s) * night * 0.8 * smoothstep(0.05, 0.3, y);
	}
	// le soleil : un disque doux et un halo
	if (LIGHT0_ENABLED) {
		float d = distance(dir, LIGHT0_DIRECTION);
		float disc = 1.0 - smoothstep(0.035, 0.045, d);
		float glow = exp(-d * 5.0) * 0.35;
		col += sun_color * (disc * 0.9 + glow) * sun_visible;
	}
	// les nuages : projetés sur un plan haut, deux couches de bruit, bords nets « peints »
	if (y > 0.0) {
		vec2 uv = dir.xz / (y + 0.12) * 0.18 + vec2(TIME * 0.0035, TIME * 0.0015);
		float n = texture(clouds, uv).r;
		float n2 = texture(clouds, uv * 2.7 + vec2(0.37, 0.71)).r;
		float v = n * 0.72 + n2 * 0.28;
		float edge = 1.0 - cloud_cover;
		// bords doux et effilochés (le ciel du Nord de la maquette, ticket #319), plus fins vers l'horizon
		float c = smoothstep(edge, edge + 0.16, v) * smoothstep(0.0, 0.22, y);
		float light = smoothstep(edge, edge + 0.35, n2 * 0.6 + n * 0.4);
		vec3 cc = mix(cloud_shade, cloud_color, light);
		col = mix(col, cc, c * 0.9);
	}
	COLOR = col;
}
