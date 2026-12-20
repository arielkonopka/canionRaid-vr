// Oświetlenie bez fp16 normalize(V + L) (czarna kostka, 2026-12-20,
// scripts/material_safe.gd): renderer Mobile liczy wbudowany Schlick-GGX
// w half i dla V = -L (patrzymy w stronę słońca na powierzchnię od niego
// odwróconą) dostaje NaN -> czarny blok. Własne light() idzie w highp,
// więc tu H liczymy w float z ochroną przed V + L = 0.
//
// Odtwarza wbudowany Lambert (force_lambert_over_burley) i Schlick-GGX
// renderera Mobile (D_GGX, V_GGX, Schlick z f90 jak w silniku; bez
// kompensacji energii - przy tych szorstkościach < 1-2%). ALBEDO i
// (1 - METALLIC) silnik nakłada na DIFFUSE_LIGHT sam, po light().
//
// Użycie: #include po deklaracjach, a w fragment() ustaw
//   safe_specular = <to samo co SPECULAR, domyślnie 0.5>;

varying float safe_specular;

void light() {
	// Bez rozmiaru światła A (silnik: NdotL = min(A + N.L, 1)): A > 0 tylko
	// przy miękkich cieniach kierunkowych, a soft_shadow_filter_quality = 0
	// i żadne światło gry nie ma light_size.
	// ATTENUATION 0 (cień, poza zasięgiem lampy): nic do dodania, taniej
	// (jak wbudowane attenuation > HALF_FLT_MIN; return w light() Godot
	// nie przyjmuje).
	float ndl = ATTENUATION > 0.0 ? dot(NORMAL, LIGHT) : -1.0;
	float cndl = clamp(ndl, 0.0, 1.0);
	if (METALLIC < 1.0) {
		DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * cndl * (1.0 / PI);
	}
	if (ndl > 0.0 && ROUGHNESS > 0.0) {
		vec3 hv = VIEW + LIGHT;
		float hl = dot(hv, hv);
		vec3 h = hl > 1e-8 ? hv * inversesqrt(hl) : NORMAL;
		float ndh = clamp(dot(NORMAL, h), 0.0, 1.0);
		float ldh = clamp(dot(LIGHT, h), 0.0, 1.0);
		float ndv = max(dot(NORMAL, VIEW), 1e-4);
		float a = max(ROUGHNESS * ROUGHNESS, 1e-3);
		float an = ndh * a;
		float k = a / max(1.0 - ndh * ndh + an * an, 1e-8);
		float d = k * k * (1.0 / PI);
		float vis = 0.5 / max(mix(2.0 * cndl * ndv, cndl + ndv, a), 1e-6);
		vec3 f0 = mix(vec3(0.16 * safe_specular * safe_specular), ALBEDO, METALLIC);
		float f90 = clamp(dot(f0, vec3(50.0 * 0.33)), METALLIC, 1.0);
		float m = 1.0 - ldh;
		float m2 = m * m;
		vec3 fr = f0 + (f90 - f0) * (m2 * m2 * m);
		// Silnik po light() przepisuje SPECULAR_LIGHT do half (max 65504):
		// lód (ROUGHNESS 0,04) pod kątem ślizgowym dałby inf -> NaN dalej.
		SPECULAR_LIGHT = min(SPECULAR_LIGHT + cndl * d * vis * fr * LIGHT_COLOR * ATTENUATION * SPECULAR_AMOUNT, vec3(30000.0));
	}
}
