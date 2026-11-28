shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_schlick_ggx;
// Rota Brava · Mundo v2 · RB-R1 G28b: placas de folhagem das arvores (raminho com folhas, opcao E do estudo G28).
// Textura desenhada por script (source_art/environment_v2/wv2_leafcard.py), cinza claro tingido pela cor de vertice
// (verdes do kit). Alpha SCISSOR (recorte; nunca blend): fica no passe opaco, escreve profundidade, a sombra projetada
// respeita o recorte e o pontilhado do G24a2 entra pela variante (WV2Materials.occl_variant injeta o descarte).
// Cobertura preservada no mipmap: o alpha medio cai nos mips menores e o recorte afinaria a placa ao longe; o alpha e
// reforcado pelo nivel de mip estimado (derivadas da UV em texels), como o "alpha to coverage" faria com MSAA.
// Densidade por nivel de qualidade (gancho do M1-P1): o ALPHA da cor de vertice guarda a ordem da placa (0 = estrutura,
// sempre fica); placa com ordem acima de `foliage_density` vira um ponto degenerado no vertex shader (nao rasteriza).
// Vento e luz atravessando iguais aos do wv2_leaf.

uniform sampler2D leaf_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 backlight_color : source_color = vec3(0.32, 0.42, 0.12);
uniform float wind = 1.0;
uniform float specular_amount : hint_range(0.0, 1.0) = 0.3;
uniform float scissor = 0.5;
uniform float mip_coverage = 0.3;
uniform float foliage_density : hint_range(0.0, 1.0) = 1.0;

void vertex() {
	if (COLOR.a > foliage_density + 0.0001) {
		VERTEX = vec3(0.0);
	} else if (wind > 0.0) {
		vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		float k = max(VERTEX.y, 0.0);
		vec3 sway = vec3(sin(TIME * 1.3 + w.x * 0.35 + w.z * 0.2), 0.0, cos(TIME * 1.1 + w.z * 0.3)) * wind * k * 0.02;
		VERTEX += (inverse(MODEL_MATRIX) * vec4(sway, 0.0)).xyz;
	}
}

void fragment() {
	vec4 t = texture(leaf_tex, UV);
	vec2 px = UV * vec2(textureSize(leaf_tex, 0));
	vec2 dx = dFdx(px);
	vec2 dy = dFdy(px);
	float mip = max(0.0, 0.5 * log2(max(dot(dx, dx), dot(dy, dy))));
	ALBEDO = t.rgb * COLOR.rgb;
	ALPHA = clamp(t.a * (1.0 + mip * mip_coverage), 0.0, 1.0);
	ALPHA_SCISSOR_THRESHOLD = scissor;
	ROUGHNESS = 0.75;
	SPECULAR = specular_amount;
	BACKLIGHT = backlight_color * COLOR.rgb;
}
