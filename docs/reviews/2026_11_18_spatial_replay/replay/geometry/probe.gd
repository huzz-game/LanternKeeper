extends SceneTree
func _init() -> void:
 call_deferred("probe")
func probe() -> void:
 var scenery_scene: PackedScene = load("res://stages/meadow/meadow_scenery.tscn")
 var scenery: Node2D = scenery_scene.instantiate() as Node2D
 root.add_child(scenery)
 var mover_scene: PackedScene = load("res://components/world_mover/world_mover.tscn")
 var mover: CharacterBody2D = mover_scene.instantiate() as CharacterBody2D
 root.add_child(mover)
 await physics_frame
 await physics_frame
 var rows: Array = JSON.parse_string(FileAccess.get_file_as_string("res://queries.json"))
 var output: Array[Dictionary] = []
 for row: Dictionary in rows:
  var position: Vector2 = Vector2(row.position[0], row.position[1])
  var input_vector: Vector2 = Vector2(row.input[0], row.input[1])
  var collision: KinematicCollision2D = KinematicCollision2D.new()
  var hit: bool = mover.test_move(Transform2D(0.0, position), input_vector * float(row.speed) / 60.0, collision, 0.05, true)
  var result: Dictionary = {"seed": row.seed, "game_time": row.game_time, "query_position": row.position, "input": row.input, "hit": hit, "footprint_radius": mover.get_node("Footprint").shape.radius}
  if hit:
   var collider: Node2D = collision.get_collider() as Node2D
   var normal: Vector2 = collision.get_normal()
   var point: Vector2 = collision.get_position()
   result["collider_relative_to_scenery"] = str(scenery.get_path_to(collider))
   result["collider_global_position"] = [collider.global_position.x, collider.global_position.y]
   result["contact_normal"] = [normal.x, normal.y]
   result["contact_point"] = [point.x, point.y]
  output.append(result)
 print("GEOMETRY_QUERY_RESULT " + JSON.stringify(output))
 mover.queue_free()
 scenery.queue_free()
 await process_frame
 quit()
