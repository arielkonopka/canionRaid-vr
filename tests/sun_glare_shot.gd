extends SceneTree
## Zrzuty odblasków słońca (wymaga okna) - do porównania wyglądu przed/po
## zmianach oświetlenia (scripts/material_safe.gd, shaders/safe_light.gdshaderinc).
## Ujęcia ustawione względem kierunku słońca (Sun w main.tscn), a nie auta:
##   lakier - kamera tam, gdzie odbija się słońce z dachu/maski (połysk),
##   pod_slonce - patrzymy w stronę słońca na auto (V = -L na podsufitce:
##     tu na Queście była czarna kostka; na PC fp16 nie ma, ma być czysto),
##   jezdnia / jezdnia_mokra - plama słońca na asfalcie suchym i mokrym
##     (wetness = 1 we wszystkich materiałach road.gdshader),
##   kokpit - widok z fotela w górę, w stronę słońca.
##   godot --xr-mode off --resolution 960x600 -s res://tests/sun_glare_shot.gd -- KATALOG [style=kombi] </dev/null

var f := 0
var out := "."
var main
var car
var cam: Camera3D
var to_sun := Vector3(0.37, 0.77, 0.53)
var shots: Array = []


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0]
	var gs = root.get_node("GameSettings")
	gs.persist = false
	gs.weather = "dry"
	for a in args:
		if a.begins_with("style="):
			gs.body_model = a.substr(6)
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	car = main.get_node("Car")
	cam = Camera3D.new()
	cam.fov = 60
	cam.near = 0.03
	root.add_child(cam)


func _wet(v: float) -> void:
	var stack: Array = [main]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		stack.append_array(n.get_children())
		if n is GeometryInstance3D:
			for m in MaterialSafe.node_materials(n):
				if m is ShaderMaterial and (m as ShaderMaterial).shader and (m as ShaderMaterial).shader.resource_path.ends_with("road.gdshader"):
					(m as ShaderMaterial).set_shader_parameter("wetness", v)


func _process(_d: float) -> bool:
	f += 1
	main.set_physics_process(false)
	main.set_process(false)
	# Ujęcia liczone co klatkę z bieżącej pozy auta (auto osiada na
	# zawieszeniu - stała pozycja kamery z f=30 bywała poza kabiną).
	if f >= 30:
		var sun := main.get_node("Sun") as DirectionalLight3D
		to_sun = sun.global_basis.z.normalized()
		var xf: Transform3D = car.global_transform
		var c := xf.origin + Vector3.UP * 0.6
		var hs := Vector3(to_sun.x, 0, to_sun.z).normalized()
		var refl := Vector3(-to_sun.x, to_sun.y, -to_sun.z)   # kierunek odbicia słońca od poziomej powierzchni
		var rd := c - hs * 3.0 + hs.cross(Vector3.UP) * 9.0 + Vector3.UP * 2.0   # oko nad pustą jezdnią obok auta
		shots = [
			["lakier", c + refl * 7.0, c, false],
			["pod_slonce", c - hs * 6.0 + Vector3.UP * 0.2, c + to_sun * 3.0, false],
			["jezdnia", rd, rd - refl * 5.0, false],
			["jezdnia_mokra", rd, rd - refl * 5.0, true],
			["kokpit", xf * (car.cockpit_offset + Vector3(-0.38, 0.45, 0.30)), xf * (car.cockpit_offset + Vector3(-0.38, 0.45, 0.30)) + to_sun, false],
		]
	if f < 60:
		return false
	var i := (f - 60) / 12
	if i >= shots.size():
		return true
	var s: Array = shots[i]
	cam.current = true
	var inside: bool = s[0] == "kokpit"
	car.set_cockpit_transparency(0.4 if inside else 0.0)
	cam.set_cull_mask_value(10, not inside)
	if (f - 60) % 12 == 0:
		_wet(1.0 if s[3] else 0.0)
	cam.global_position = s[1]
	var up := Vector3.UP if absf((s[2] - s[1]).normalized().dot(Vector3.UP)) < 0.98 else Vector3.FORWARD
	cam.look_at(s[2], up)
	if (f - 60) % 12 == 11:
		root.get_viewport().get_texture().get_image().save_png("%s/sun_%s.png" % [out, s[0]])
	return false
