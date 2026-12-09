// Les matières du bâti, avec leur vécu (ticket #318, docs/systemes/13-nouvelle-image.md) : brique, pierre, enduit,
// bois peint, ardoise, tuile. Une texture (couleur et relief) projetée en triplanaire dans le monde, teintée par la
// couleur du kit, et le vécu calculé ici, sans rien modeler :
//   - l'humidité et la mousse au pied des murs (une bande irrégulière, verdâtre tout en bas) ;
//   - des coulures de pluie (traînées verticales, discrètes) ;
//   - une variation par bâtiment (teinte, clarté), selon sa position : pas d'effet copier-coller ;
//   - un peu de mousse sur les toits, par plaques.
// Un village habité et entretenu, pas abîmé (charte 3.5) : tout reste léger.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D height_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
uniform float tex_scale = 0.5;  // répétitions de la texture par mètre
uniform float rough = 0.85;
uniform float normal_strength = 0.9;
uniform bool world_space = true;  // false : la texture suit l'objet (ce qui bouge)
uniform float damp = 1.0;  // humidité et mousse au pied des murs (0 : aucune)
uniform float streaks = 1.0;  // coulures de pluie
uniform float roof_moss = 0.0;  // mousse sur les pans de toit
uniform float variation = 0.07;  // écart de teinte d'un bâtiment à l'autre
uniform float specular_amount = 0.3;
uniform vec4 moss_color : source_color = vec4(0.36, 0.42, 0.22, 1.0);
uniform vec4 damp_color : source_color = vec4(0.30, 0.27, 0.22, 1.0);

varying vec3 tri_pos;
varying vec3 tri_normal;
varying vec3 world_pos;
varying vec3 world_normal;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	// (dans le repère de l'objet, mais en vrais mètres : une maison agrandie de 1,35 garde des briques de 7 cm)
	vec3 obj_scale = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	tri_pos = world_space ? world_pos : VERTEX * obj_scale;
	tri_normal = world_space ? world_normal : NORMAL;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

float noise(vec2 p) {
	return texture(noise_tex, p).r;
}

void fragment() {
	vec3 n = normalize(tri_normal);
	vec3 w = pow(abs(n), vec3(4.0));
	w /= max(w.x + w.y + w.z, 0.0001);
	vec3 p = tri_pos * tex_scale;
	// (le haut de l'image vers le haut du monde : le bas de chaque rang d'ardoise est en relief)
	vec2 ux = vec2(p.z, -p.y);
	vec2 uy = p.xz;
	vec2 uz = vec2(p.x, -p.y);
	vec3 col = texture(albedo_tex, ux).rgb * w.x + texture(albedo_tex, uy).rgb * w.y + texture(albedo_tex, uz).rgb * w.z;
	// le relief : les trois projections mêlées (« whiteout »), dans le repère de la projection
	vec3 tx = texture(height_normal, ux).rgb * 2.0 - 1.0;
	vec3 ty = texture(height_normal, uy).rgb * 2.0 - 1.0;
	vec3 tz = texture(height_normal, uz).rgb * 2.0 - 1.0;
	tx.y = -tx.y;
	tz.y = -tz.y;
	tx.xy *= normal_strength;
	ty.xy *= normal_strength;
	tz.xy *= normal_strength;
	vec3 nx = vec3(tx.xy + n.zy, abs(tx.z) * n.x).zyx;
	vec3 ny = vec3(ty.xy + n.xz, abs(ty.z) * n.y).xzy;
	vec3 nz = vec3(tz.xy + n.xy, abs(tz.z) * n.z);
	vec3 bumped = normalize(nx * w.x + ny * w.y + nz * w.z);
	if (!world_space) {
		bumped = normalize((MODEL_MATRIX * vec4(bumped, 0.0)).xyz);
	}
	col *= tint.rgb;
	// une variation par bâtiment (sa position)
	vec3 origin = NODE_POSITION_WORLD;
	float r = hash(floor(origin.xz * 2.0) + 0.37);
	col *= 1.0 + (r - 0.5) * variation * 2.0;
	col.r *= 1.0 + (hash(origin.zx + 3.1) - 0.5) * variation * 0.6;
	float vertical = 1.0 - smoothstep(0.35, 0.75, abs(world_normal.y));
	float rough_out = rough;
	// l'humidité au pied des murs, puis la mousse tout en bas (bords irréguliers)
	if (damp > 0.0) {
		float ground_h = world_pos.y;
		float edge = 0.42 + (noise(world_pos.xz * 0.35 + world_pos.y * 0.1) - 0.5) * 0.35;
		float wet = (1.0 - smoothstep(edge - 0.18, edge, ground_h)) * vertical * damp;
		col = mix(col, col * damp_color.rgb * 2.2, wet * 0.45);
		float moss_edge = 0.14 + noise(world_pos.xz * 1.3 + 7.0) * 0.22;
		float patchy = smoothstep(0.35, 0.65, noise(world_pos.xz * 0.9 + world_pos.y * 0.7 + 2.0));
		float moss = (1.0 - smoothstep(moss_edge - 0.08, moss_edge, ground_h)) * patchy * vertical * damp;
		col = mix(col, moss_color.rgb * (0.8 + 0.4 * noise(world_pos.xz * 4.0)), moss * 0.65);
		rough_out = mix(rough_out, 1.0, max(wet, moss));
	}
	// les coulures de pluie : des traînées verticales, plus longues que larges
	if (streaks > 0.0) {
		float along = mix(world_pos.x, world_pos.z, step(0.5, abs(world_normal.x)));
		float s = noise(vec2(along * 0.9, world_pos.y * 0.045 + along * 0.013));
		float streak = smoothstep(0.58, 0.82, s) * vertical * streaks;
		col *= 1.0 - 0.13 * streak;
	}
	// la mousse des toits, par plaques, plutôt vers le bas des pans
	if (roof_moss > 0.0) {
		float up = smoothstep(0.25, 0.6, world_normal.y);
		float patch = smoothstep(0.6, 0.78, noise(world_pos.xz * 0.45 + 11.0));
		col = mix(col, moss_color.rgb * 1.1, up * patch * roof_moss * 0.5);
	}
	ALBEDO = clamp(col, 0.0, 1.0);
	NORMAL = normalize((VIEW_MATRIX * vec4(bumped, 0.0)).xyz);
	ROUGHNESS = rough_out;
	SPECULAR = specular_amount;
}
