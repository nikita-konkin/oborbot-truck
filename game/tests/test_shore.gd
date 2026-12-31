extends SceneTree
## Checks that the two surfaces meeting at the bay share the same shading at ice level.


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var world := WorldBuilder.new()
	root.add_child(world)
	var terrain := world.get_node("Terrain").get_children()
	var ice := world.get_node("FrozenBayIce") as MeshInstance3D
	var material := ice.mesh.material as ShaderMaterial
	if terrain.is_empty() or terrain.any(func(part: MeshInstance3D) -> bool: return part.material_override != material) or not is_equal_approx(material.get_shader_parameter("level"), ice.position.y):
		printerr("The shore cuts across the ice with a different material or height")
		quit(1)
		return
	quit(0)
