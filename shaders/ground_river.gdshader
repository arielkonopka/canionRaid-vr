// Ziemia z dziurą na rzekę pod mostem (etap 3a urozmaiceń) - włączana przez
// xr_main tylko w pobliżu mostu; ten sam wygląd co ground.gdshader.
shader_type spatial;
// Bez odblasku bezpośredniego (szorstki materiał): wbudowany Schlick-GGX
// renderera Mobile liczy w fp16 normalize(V + L) -> NaN, czarna kostka
// (scripts/material_safe.gd).
render_mode specular_disabled;

#include "res://shaders/world_wrap.gdshaderinc"
#define RIVER_HOLE
#include "res://shaders/ground_body.gdshaderinc"
