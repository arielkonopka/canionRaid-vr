extends Node
class_name MaterialSafe

## Oświetlane materiały bez ścieżki H = normalize(V + L) w fp16.
##
## Renderer Mobile Godota 4.6 (EXPLICIT_FP16, Quest/Adreno) w light_compute
## liczy dla każdego światła - także dla słońca i bez warunku N.L -
## `hvec3 H = normalize(V + L)`, gdy materiał ma diffuse Burley, specular
## Schlick-GGX (domyślne!) albo clearcoat. Gdy patrzymy dokładnie w stronę
## słońca (V = -L) na powierzchnię od niego odwróconą (podsufitka nad
## twarzą, sufit tunelu przy wylocie), |V+L|^2 ginie w fp16 -> NaN ->
## czarna "kostka" ~0,9 stopnia (zgłoszenie z gogli 2026-12-20).
##
## Zasady (sprawdza tests/material_safe_test.gd):
## - project.godot: rendering/shading/overrides/force_lambert_over_burley
##   (+ .mobile) - Burley nigdzie nie powstaje;
## - BaseMaterial3D (StandardMaterial3D/ORMMaterial3D z kodu i z modeli):
##   specular_mode DISABLED, bez clearcoat - pilnuje tego ten autoload
##   ("MatGuard") dla każdej GeometryInstance3D wchodzącej do drzewa;
##   odbicia otoczenia (niebo, ROUGHNESS/METALLIC) zostają, znika tylko
##   odblask bezpośredni słońca/lamp (na lakierze sedana widać: maska bez
##   jasnej plamy słońca). SPECULAR_TOON sprawdzony 2026-12-20 - gorzej:
##   równe rozjaśnienie całej maski zamiast plamy;
## - shadery projektu: własne light() (shaders/safe_light.gdshaderinc,
##   highp z ochroną V+L - wygląd jak wbudowany GGX) tam, gdzie połysk
##   ma znaczenie (jezdnia mokra, fasady, morze, lakier aut z epoki),
##   albo render_mode specular_disabled (szorstkie: beton, skała, ziemia);
## - bez oświetlenia per-vertex ze specular (SHADING_MODE_PER_VERTEX,
##   render_mode vertex_lighting, force_vertex_shading): ścieżka
##   light_compute_vertex liczy normalize(V+L) w half nawet dla toon;
## - Label3D/Sprite3D bez `shaded` (wewnętrzny materiał ze Schlick-GGX,
##   nie do przestawienia).
##
## Materiał przypisany węzłowi, który już jest w drzewie (np. migająca
## bariera WrongSide), autoload sam nie zobaczy - taki materiał trzeba
## przepuścić przez fix_material() przy tworzeniu. Test jedzie przez sceny,
## sprawdza też materiały trzymane w zmiennych skryptów i wypisuje każde
## naruszenie.

static var _shader_cache := {}


func _enter_tree() -> void:
	get_tree().node_added.connect(_on_node_added)


func _on_node_added(n: Node) -> void:
	if n is GeometryInstance3D:
		# Odroczone: skrypty zwykle przypisują materiał tuż po add_child.
		# Kolejka odroczona opróżnia się przed rysowaniem klatki.
		fix_node.call_deferred(n)


## Poprawia materiały jednego węzła (override, nakładka, powierzchnie
## siatki, MultiMesh, przebiegi cząsteczek).
static func fix_node(n: Node) -> void:
	if not is_instance_valid(n) or not n is GeometryInstance3D:
		return
	for m in node_materials(n):
		fix_material(m)


static func fix_tree(n: Node) -> void:
	fix_node(n)
	for c in n.get_children():
		fix_tree(c)


static func fix_material(m: Material) -> void:
	while m != null:
		if m is BaseMaterial3D:
			var b := m as BaseMaterial3D
			if b.shading_mode != BaseMaterial3D.SHADING_MODE_UNSHADED:
				# Per-vertex (light_compute_vertex) liczy normalize(V+L)
				# w half dla każdego specular poza DISABLED, także toon.
				if b.specular_mode == BaseMaterial3D.SPECULAR_SCHLICK_GGX \
						or b.shading_mode == BaseMaterial3D.SHADING_MODE_PER_VERTEX:
					b.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
				if b.clearcoat_enabled:
					b.clearcoat_enabled = false
		m = m.next_pass


## Wszystkie materiały, które mogą trafić do rysowania węzła.
static func node_materials(n: GeometryInstance3D) -> Array[Material]:
	var out: Array[Material] = []
	if n.material_override:
		out.append(n.material_override)
	if n.material_overlay:
		out.append(n.material_overlay)
	var meshes: Array[Mesh] = []
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		if mi.mesh:
			meshes.append(mi.mesh)
			for i in range(mi.get_surface_override_material_count()):
				var so := mi.get_surface_override_material(i)
				if so:
					out.append(so)
	elif n is MultiMeshInstance3D:
		var mm := (n as MultiMeshInstance3D).multimesh
		if mm and mm.mesh:
			meshes.append(mm.mesh)
	elif n is GPUParticles3D:
		var gp := n as GPUParticles3D
		for i in range(gp.draw_passes):
			var pm := gp.get_draw_pass_mesh(i)
			if pm:
				meshes.append(pm)
	elif n is CPUParticles3D:
		if (n as CPUParticles3D).mesh:
			meshes.append((n as CPUParticles3D).mesh)
	elif n is CSGShape3D:
		var cm = n.get("material")
		if cm is Material:
			out.append(cm)
	for me in meshes:
		for i in range(me.get_surface_count()):
			var sm := me.surface_get_material(i)
			if sm:
				out.append(sm)
	return out


## "" = materiał bezpieczny, inaczej powód. force_lambert: ustawienie
## projektu (Burley wyłączony globalnie).
static func issue(m: Material, force_lambert: bool) -> String:
	var why := ""
	while m != null and why == "":
		why = _issue_one(m, force_lambert)
		m = m.next_pass
	return why


static func _issue_one(m: Material, force_lambert: bool) -> String:
	if m is BaseMaterial3D:
		var b := m as BaseMaterial3D
		if b.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED:
			return ""
		if b.shading_mode == BaseMaterial3D.SHADING_MODE_PER_VERTEX \
				and b.specular_mode != BaseMaterial3D.SPECULAR_DISABLED:
			return "per-vertex ze specular (fp16 normalize(V+L) w light_compute_vertex)"
		if b.specular_mode == BaseMaterial3D.SPECULAR_SCHLICK_GGX:
			return "specular Schlick-GGX"
		if b.clearcoat_enabled:
			return "clearcoat"
		if b.diffuse_mode == BaseMaterial3D.DIFFUSE_BURLEY and not force_lambert:
			return "diffuse Burley"
		return ""
	if m is ShaderMaterial:
		var sh := (m as ShaderMaterial).shader
		if sh == null or sh.get_mode() != Shader.MODE_SPATIAL:
			return ""
		var info := shader_info(sh)
		if info["unshaded"]:
			return ""
		if info["vertex"] and not info["spec_off"]:
			return "shader %s: vertex_lighting bez specular_disabled" % sh.resource_path
		if info["light"]:
			return ""
		if info["clearcoat"]:
			return "shader %s: CLEARCOAT" % sh.resource_path
		if not info["spec_safe"]:
			return "shader %s: specular Schlick-GGX (brak light()/specular_disabled)" % sh.resource_path
		if not force_lambert and (info["burley"] or not info["diffuse_set"]):
			return "shader %s: diffuse Burley" % sh.resource_path
		return ""
	return ""


## Cechy shadera z kodu (z rozwiniętymi #include).
static func shader_info(sh: Shader) -> Dictionary:
	var key := sh.get_instance_id()
	if _shader_cache.has(key) and _shader_cache[key]["code"] == sh.code:
		return _shader_cache[key]
	var code := _expand(sh.code, 0)
	# Bez komentarzy.
	var re_c := RegEx.create_from_string("(?s)/\\*.*?\\*/|//[^\\n]*")
	code = re_c.sub(code, "", true)
	var modes := ""
	var re_m := RegEx.create_from_string("render_mode\\s+([^;]*);")
	for r in re_m.search_all(code):
		modes += "," + r.get_string(1)
	var ml: Array = []
	for s in modes.split(","):
		if s.strip_edges() != "":
			ml.append(s.strip_edges())
	var info := {
		"code": sh.code,
		"unshaded": "unshaded" in ml,
		"light": RegEx.create_from_string("void\\s+light\\s*\\(").search(code) != null,
		"spec_safe": "specular_disabled" in ml or "specular_toon" in ml,
		"spec_off": "specular_disabled" in ml,
		"vertex": "vertex_lighting" in ml,
		"burley": "diffuse_burley" in ml,
		"diffuse_set": "diffuse_lambert" in ml or "diffuse_lambert_wrap" in ml or "diffuse_toon" in ml,
		"clearcoat": RegEx.create_from_string("\\bCLEARCOAT\\b").search(code) != null,
	}
	_shader_cache[key] = info
	return info


static func _expand(code: String, depth: int) -> String:
	if depth > 8:
		return code
	var re := RegEx.create_from_string("#include\\s+\"([^\"]+)\"")
	var out := code
	for r in re.search_all(code):
		var inc = load(r.get_string(1))
		var sub := ""
		if inc is ShaderInclude:
			sub = _expand((inc as ShaderInclude).code, depth + 1)
		out = out.replace(r.get_string(0), sub)
	return out
