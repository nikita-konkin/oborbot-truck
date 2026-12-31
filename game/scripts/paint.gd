extends RefCounted
## Окраска по частям машины: палитра, отделки, цены и эмаль на модели.
## Заиндевевшие крыши и капоты это та же краска под инеем, свежая эмаль
## ложится на них так же, как на остальную машину.

const PARTS := {"cab": "Кабина", "bonnet": "Капот", "cargo": "Кузов"}
const NODES := {"cab": ["Cab", "Underbody"], "bonnet": ["Bonnet"], "cargo": ["Cargo"]}
const FINISHES := {
	"gloss": {"title": "Глянец", "price": 350, "metallic": 0.24, "roughness": 0.34, "grain": 0.20, "flake": 0.0, "pearl": 0.0, "coat": 0.6},
	"metallic": {"title": "Металлик", "price": 600, "metallic": 0.72, "roughness": 0.34, "grain": 0.10, "flake": 0.55, "pearl": 0.0, "coat": 1.0},
	"matte": {"title": "Матовый", "price": 350, "metallic": 0.0, "roughness": 0.86, "grain": 0.10, "flake": 0.0, "pearl": 0.0, "coat": 0.0},
	"pearl": {"title": "Перламутр", "price": 600, "metallic": 0.45, "roughness": 0.26, "grain": 0.10, "flake": 0.20, "pearl": 1.0, "coat": 1.0},
}
const PALETTE := {
	"b8130b": "Красное знамя", "6b1222": "Вишнёвая", "d9661f": "Оранжевая", "d9a21b": "Горчичная",
	"4c5a34": "Хаки", "8db36a": "Салатовая", "097a78": "Балтика", "6ea8c4": "Голубая",
	"1f3a68": "Синяя", "e8e4d6": "Белая ночь", "3a3f44": "Графит", "16181b": "Чёрная",
}
const LEGACY := ["b8130b", "097a78"]
const ENAMEL := ["Enamel", "Arch", "Frost"]
const EXTRA := {
	2: {"cargo": ["Curtain"]},
	5: {"cab": ["Skirt"]},
	9: {"cargo": ["Screen", "White"]},
	10: {"cab": ["White"], "cargo": ["White", "Canvas"]},
	11: {"cargo": ["White"]},
	14: {"cargo": ["Canvas"]},
}
const SHADER := preload("res://scripts/enamel.gdshader")


static func read(value: Variant) -> Dictionary:
	var job := {}
	if value is int or value is float:
		if value == 1 or value == 2:
			for part: String in PARTS:
				job[part] = {"color": LEGACY[int(value) - 1], "finish": "gloss"}
	elif value is Dictionary:
		for part: String in PARTS:
			var coat: Variant = value.get(part)
			if coat is Dictionary and coat.get("color") is String and Color.html_is_valid(coat.color) and coat.get("finish") is String and FINISHES.has(coat.finish):
				job[part] = {"color": coat.color, "finish": coat.finish}
	return job


static func price(installed: Dictionary, job: Dictionary) -> int:
	var total := 0
	for part: String in job:
		if job[part] != installed.get(part):
			total += FINISHES[job[part].finish].price
	return total


static func surfaces(visual: Node3D, index: int, part: String) -> Array:
	var names: Array = ENAMEL + EXTRA.get(index, {}).get(part, [])
	var found := []
	for node: String in NODES[part]:
		var mesh := visual.get_node_or_null(node) as MeshInstance3D
		if mesh == null:
			continue
		for surface in mesh.mesh.get_surface_count():
			var source := mesh.mesh.surface_get_material(surface)
			if source != null and source.resource_name in names:
				found.append([mesh, surface])
	return found


static func parts(visual: Node3D, index: int) -> Array:
	return PARTS.keys().filter(func(part: String) -> bool: return not surfaces(visual, index, part).is_empty())


static func apply(visual: Node3D, index: int, job: Dictionary) -> void:
	var clean := _clean(visual, index)
	for part: String in PARTS:
		for slot: Array in surfaces(visual, index, part):
			var mesh: MeshInstance3D = slot[0]
			var source: StandardMaterial3D = mesh.mesh.surface_get_material(slot[1])
			mesh.set_surface_override_material(slot[1], _enamel(clean if source.resource_name == "Frost" else source.albedo_texture, job[part]) if job.has(part) else null)


static func _clean(visual: Node3D, index: int) -> Texture2D:
	for slot: Array in surfaces(visual, index, "cab"):
		var source: StandardMaterial3D = slot[0].mesh.surface_get_material(slot[1])
		if source.resource_name == "Enamel":
			return source.albedo_texture
	return null


static func _enamel(texture: Texture2D, coat: Dictionary) -> ShaderMaterial:
	var finish: Dictionary = FINISHES[coat.finish]
	var enamel := ShaderMaterial.new()
	enamel.shader = SHADER
	enamel.set_shader_parameter("finish", texture)
	enamel.set_shader_parameter("paint", Color(coat.color))
	for key: String in ["metallic", "roughness", "grain", "flake", "pearl", "coat"]:
		enamel.set_shader_parameter(key, finish[key])
	return enamel
