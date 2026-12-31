extends SceneTree
## Photographs every tree model from the side into the atlas of far trees.
## Run it with a window after the tree models change.

const CELL := Vector2i(256, 512)
const PATH := "res://assets/textures/nature/far_trees.png"


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var town := "town" in OS.get_cmdline_user_args()
	var kinds := StreetDetails.TREES if town else Forest.KINDS
	var size := Vector2i(512, 512) if town else CELL
	var height := 16.0 if town else Forest.CARD_M
	var studio := SubViewport.new()
	studio.size = size * 2
	studio.transparent_bg = true
	studio.own_world_3d = true
	studio.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(studio)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = height
	camera.position = Vector3(0.0, height * 0.5, 40.0)
	studio.add_child(camera)
	var atlas := Image.create_empty(CELL.x * Forest.KINDS.size(), CELL.y, false, Image.FORMAT_RGBA8)
	for i in kinds.size():
		var tree := MeshInstance3D.new()
		tree.mesh = PropBatch.shape("nature", kinds[i])
		for surface in tree.mesh.get_surface_count():
			var source := tree.mesh.surface_get_material(surface)
			var flat := StandardMaterial3D.new()
			if source is StandardMaterial3D:
				flat = source.duplicate()
			flat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			flat.backlight_enabled = false
			if flat.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED:
				flat.albedo_color *= Color(0.42, 0.46, 0.52)
			tree.set_surface_override_material(surface, flat)
		studio.add_child(tree)
		for frame in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		var shot := studio.get_texture().get_image()
		shot.convert(Image.FORMAT_RGBA8)
		shot.fix_alpha_edges()
		shot.resize(size.x, size.y, Image.INTERPOLATE_LANCZOS)
		if town:
			var path := "res://assets/textures/nature/%s.png" % kinds[i]
			if shot.save_png(ProjectSettings.globalize_path(path)) != OK:
				quit(1)
				return
			tree.free()
			continue
		atlas.blit_rect(shot, Rect2i(Vector2i.ZERO, CELL), Vector2i(i * CELL.x, 0))
		tree.free()
	quit(0 if town else atlas.save_png(ProjectSettings.globalize_path(PATH)))
