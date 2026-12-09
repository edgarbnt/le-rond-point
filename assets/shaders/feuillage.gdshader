// La matière peinte qui bouge au vent (ticket #251) : feuillage des arbres et herbe.
// Même rendu que scripts/core/painted.gd (couleur × texture de pinceau en triplanaire, sans reflet),
// plus un balancement : `sway` (mètres) × hauteur dans l'objet (feuillage) ou × UV.y (herbe : la pointe bouge).
// Le feuillage des arbres (ticket #318, `leaves`) : le grain des feuilles (des cellules, chacune sa nuance et son
// relief), l'ombre intérieure du houppier (dessous et creux plus sombres), la lumière qui passe à travers.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_disabled;

uniform vec4 albedo : source_color = vec4(0.6, 0.8, 0.5, 1.0);
uniform vec4 tip : source_color = vec4(0.7, 0.88, 0.55, 1.0);  // (herbe) couleur de la pointe
uniform sampler2D brush : source_color, filter_linear_mipmap, repeat_enable;
uniform float tex_scale = 0.35;
uniform float sway = 0.04;
uniform bool by_uv = false;  // herbe : le balancement et la couleur suivent UV.y
uniform float leaves = 1.0;  // feuillage : grain des feuilles, ombre intérieure, translucidité (0 : peinture seule)
uniform float leaf_scale = 0.32;  // répétitions de la texture des feuilles par mètre (des grappes de ~20 cm : lisibles à la distance de la caméra)
uniform sampler2D leaf_tex : filter_linear_mipmap, repeat_enable;  // R : nuance de la feuille, G : creux (Matters)
uniform sampler2D leaf_normal : hint_normal, filter_linear_mipmap, repeat_enable;
varying vec3 world_pos;
varying vec3 world_normal;
varying float height;
varying vec3 instance_tint;
varying vec3 local_normal;
varying float baked_ao;  // (feuillage) l'ombre du houppier, calculée dans le kit (couleur de sommet « ao » ; blanc sinon)

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	height = by_uv ? UV.y : clamp(VERTEX.y * 0.6, 0.0, 1.5);
	float t = TIME * 1.4 + w.x * 0.31 + w.z * 0.23;
	vec3 offset = vec3(sin(t) + 0.4 * sin(t * 2.3), 0.0, 0.6 * cos(t * 0.9)) * sway * height;
	VERTEX += (inverse(MODEL_MATRIX) * vec4(offset, 0.0)).xyz;
	world_pos = w;
	instance_tint = by_uv ? COLOR.rgb : vec3(1.0);  // herbe : nuance propre à chaque touffe (couleur d'instance)
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	local_normal = NORMAL;
	baked_ao = by_uv ? 1.0 : COLOR.r;
}

void fragment() {
	vec3 bw = pow(abs(world_normal), vec3(4.0));
	bw /= max(bw.x + bw.y + bw.z, 0.0001);
	vec3 p = world_pos * tex_scale;
	float b = texture(brush, p.zy).r * bw.x + texture(brush, p.xz).r * bw.y + texture(brush, p.xy).r * bw.z;
	vec3 base = by_uv ? mix(albedo.rgb, tip.rgb, clamp(height, 0.0, 1.0)) * instance_tint : albedo.rgb;
	ALBEDO = base * b;
	if (by_uv) {
		NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);  // herbe : éclairée comme le sol, des deux côtés
	} else if (leaves > 0.0) {
		// les feuilles : la texture de cellules en triplanaire (3 lectures), sa nuance, ses creux, son relief
		vec3 q = world_pos * leaf_scale;
		vec2 lx = texture(leaf_tex, q.zy).rg * bw.x + texture(leaf_tex, q.xz).rg * bw.y + texture(leaf_tex, q.xy).rg * bw.z;
		vec3 nx = texture(leaf_normal, q.zy).rgb * 2.0 - 1.0;
		vec3 ny = texture(leaf_normal, q.xz).rgb * 2.0 - 1.0;
		vec3 nz = texture(leaf_normal, q.xy).rgb * 2.0 - 1.0;
		vec3 n = normalize(world_normal);
		vec3 bent = vec3(0.0, nx.y, nx.x) * bw.x + vec3(ny.x, 0.0, ny.y) * bw.y + vec3(nz.x, nz.y, 0.0) * bw.z;
		float shade = lx.r;
		float edge = smoothstep(0.0, 0.6, lx.g);
		// l'ombre intérieure : le dessous du houppier et les creux (normale tournée vers le bas) plus sombres
		float ao = mix(0.5, 1.0, smoothstep(0.0, 0.85, local_normal.y * 0.5 + 0.5)) * mix(1.0, baked_ao, leaves);
		vec3 col = base * b * mix(0.75, 1.15, shade) * mix(0.42, 1.0, edge) * ao;
		col += vec3(0.04, 0.035, -0.01) * smoothstep(0.75, 1.0, shade);  // le soleil dans les feuilles claires
		ALBEDO = mix(base * b, col, leaves);
		NORMAL = normalize((VIEW_MATRIX * vec4(normalize(n + bent * 0.8 * leaves), 0.0)).xyz);
		BACKLIGHT = base * 0.45 * leaves;  // la lumière passe à travers les feuilles
	}
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
