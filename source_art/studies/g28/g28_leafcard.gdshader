shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_schlick_ggx;
// Rota Brava · RB-R1 G28 rodada 2, opcao E (ESTUDO): cartao de raminho com folhas. Textura desenhada por script
// (make_leafcard.py), cinza claro tingido pela cor de vertice (verdes do kit). Alpha SCISSOR (recorte, nunca blend):
// fica no passe opaco, escreve profundidade e casa com o pontilhado do G24a2 (occl_variant injeta o discard).
// Normais curvadas no Blender (para fora da copa). Mesmo balanco de vento e luz atravessando do wv2_leaf.

uniform sampler2D leaf_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 backlight_color : source_color = vec3(0.32, 0.42, 0.12);
uniform float wind = 1.0;
uniform float scissor = 0.5;

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (wind > 0.0) {
		float k = max(VERTEX.y, 0.0);
		vec3 sway = vec3(sin(TIME * 1.3 + w.x * 0.35 + w.z * 0.2), 0.0, cos(TIME * 1.1 + w.z * 0.3)) * wind * k * 0.02;
		VERTEX += (inverse(MODEL_MATRIX) * vec4(sway, 0.0)).xyz;
	}
}

void fragment() {
	vec4 t = texture(leaf_tex, UV);
	ALBEDO = t.rgb * COLOR.rgb;
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = scissor;
	ROUGHNESS = 0.75;
	SPECULAR = 0.3;
	BACKLIGHT = backlight_color * COLOR.rgb;
}
