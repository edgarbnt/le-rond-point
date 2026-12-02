// La matière peinte qui bouge au vent (ticket #251) : feuillage des arbres et herbe.
// Même rendu que scripts/core/painted.gd (couleur × texture de pinceau en triplanaire, sans reflet),
// plus un balancement : `sway` (mètres) × hauteur dans l'objet (feuillage) ou × UV.y (herbe : la pointe bouge).
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_disabled;

uniform vec4 albedo : source_color = vec4(0.6, 0.8, 0.5, 1.0);
uniform vec4 tip : source_color = vec4(0.7, 0.88, 0.55, 1.0);  // (herbe) couleur de la pointe
uniform sampler2D brush : source_color, filter_linear_mipmap, repeat_enable;
uniform float tex_scale = 0.35;
uniform float sway = 0.04;
uniform bool by_uv = false;  // herbe : le balancement et la couleur suivent UV.y
varying vec3 world_pos;
varying vec3 world_normal;
varying float height;
varying vec3 instance_tint;

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	height = by_uv ? UV.y : clamp(VERTEX.y * 0.6, 0.0, 1.5);
	float t = TIME * 1.4 + w.x * 0.31 + w.z * 0.23;
	vec3 offset = vec3(sin(t) + 0.4 * sin(t * 2.3), 0.0, 0.6 * cos(t * 0.9)) * sway * height;
	VERTEX += (inverse(MODEL_MATRIX) * vec4(offset, 0.0)).xyz;
	world_pos = w;
	instance_tint = by_uv ? COLOR.rgb : vec3(1.0);  // herbe : nuance propre à chaque touffe (couleur d'instance)
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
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
	}
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
