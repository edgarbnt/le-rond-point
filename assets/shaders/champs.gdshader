// La campagne autour du village (ticket #318, scripts/world/countryside.gd) : un damier de champs du Nord, calculé
// sur un seul grand plan. Chaque parcelle (une grille tournée et déformée) a sa culture : labour (sillons), blé,
// betteraves en rangs, prairie ; une bordure d'herbe entre deux parcelles. Près du village, tout devient prairie
// (le sol du village s'y raccorde). Les rayures s'effacent au loin (pas de moiré).
shader_type spatial;
render_mode diffuse_lambert, specular_disabled;

uniform vec4 grass : source_color = vec4(0.58, 0.71, 0.5, 1.0);  // le sol de la saison (Ambiance)
uniform vec4 leaves : source_color = vec4(0.42, 0.6, 0.36, 1.0);  // le feuillage de la saison
uniform vec4 soil : source_color = vec4(0.45, 0.36, 0.27, 1.0);
uniform vec4 wheat : source_color = vec4(0.78, 0.7, 0.42, 1.0);
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float village_radius = 27.0;
uniform vec2 cell = vec2(46.0, 32.0);
uniform float angle = 0.32;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float n(vec2 p) {
	return texture(noise_tex, p).r;
}

// une rayure douce, effacée quand elle devient plus fine qu'un pixel
float stripes(float x, float period) {
	float ph = x / period;
	float fade = 1.0 - smoothstep(0.25, 0.7, fwidth(ph));
	return (sin(ph * 6.2831) * 0.5 + 0.5) * fade + 0.5 * (1.0 - fade);
}

void fragment() {
	vec2 w = world_pos.xz;
	float c = cos(angle);
	float s = sin(angle);
	vec2 p = vec2(c * w.x - s * w.y, s * w.x + c * w.y);
	// des parcelles qui ne sont pas tirées au cordeau (la même déformation que Countryside.warp : les haies suivent)
	p += vec2(sin(w.y * 0.013) * 9.0 + sin(w.x * 0.021) * 5.0, sin(w.x * 0.011) * 9.0 + sin(w.y * 0.017) * 5.0);
	vec2 id = floor(p / cell);
	vec2 local = fract(p / cell);
	float h = hash(id);
	float big = n(w * 0.02) * 0.6 + n(w * 0.09) * 0.4;  // les variations dans la parcelle
	vec3 col;
	if (h < 0.3) {  // labour : sillons
		float f = stripes(local.y * cell.y, 0.9);
		col = soil.rgb * mix(0.72, 1.08, f) * mix(0.85, 1.1, big);
	} else if (h < 0.55) {  // blé (vert au printemps : il suit le feuillage)
		col = mix(leaves.rgb, wheat.rgb, 0.65 + 0.2 * big) * mix(0.9, 1.05, stripes(local.x * cell.x, 0.35));
	} else if (h < 0.75) {  // betteraves : des rangs verts sur la terre
		float r = smoothstep(0.35, 0.65, stripes(local.x * cell.x, 0.55));
		col = mix(soil.rgb * 0.9, leaves.rgb * 0.85, r * (0.75 + 0.25 * big));
	} else {  // prairie
		col = grass.rgb * mix(0.85, 1.08, big);
	}
	// la bordure d'herbe entre deux parcelles
	vec2 edge = min(local, 1.0 - local) * cell;
	float border = 1.0 - smoothstep(0.6, 1.6, min(edge.x, edge.y));
	col = mix(col, grass.rgb * 0.92, border);
	// près du village : la prairie, qui se raccorde au sol du village
	float r = length(w);
	col = mix(grass.rgb * mix(0.9, 1.05, big), col, smoothstep(village_radius + 4.0, village_radius + 22.0, r));
	ALBEDO = col;
	ROUGHNESS = 1.0;
}
