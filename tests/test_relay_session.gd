extends SceneTree
## Exercise the new entry without touching the player's saves.
const Session = preload("res://scenes/relay/main.tscn")
const Coordinator = preload("res://scripts/game/session/session_coordinator.gd")

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var legacy = preload("res://scenes/game/session/session_shell.tscn").instantiate()
	var legacy_root:String = legacy._create_coordinator().saver.root
	assert(legacy_root == ProjectSettings.globalize_path("user://saves"))
	legacy.free()
	var shell = Session.instantiate()
	root.add_child(shell)
	assert(shell.coordinator.saver.root == ProjectSettings.globalize_path("user://relay/saves"))
	assert(shell.coordinator.saver.root != legacy_root)
	shell.tutorial_enabled = false
	var store := SaveService.new("user://relay-test-%d" % Time.get_ticks_usec())
	shell.coordinator.saver = store
	# The beacon pulses, but the title camera and its screen-space anchor stay put.
	var title = shell.curtain
	var camera:Transform3D = title.district.camera.global_transform
	var beacon:Vector2 = title.beacon
	var start:float = title.clock
	for i in 60:
		await process_frame
		assert(title.district.camera.global_transform == camera)
		assert(title.beacon.is_equal_approx(beacon))
	assert(title.clock > start and title.vista.size == root.size)
	var fixture = Coordinator.new(store.root)
	fixture.slot = "slot_2"
	assert(fixture.create_world(101).ok)
	fixture.state.session.probe = "expected"
	assert(fixture.shutdown().ok)
	assert(fixture.shutdown().ok)

	var path := store.root.path_join("slot_2/latest.json")
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string("{}")
	file.close()
	var before := FileAccess.get_sha256(path)
	shell.refresh_slots()
	shell.select_slot(1)
	assert(shell.slot_info[1].recovered and shell.coordinator.slot == "slot_1")
	shell.confirm_new()
	shell.cancel_overlay()
	assert(FileAccess.get_sha256(path) == before)
	assert(shell.selected_slot == "slot_2" and shell.coordinator.slot == "slot_1")

	# A save arriving after an empty-slot confirmation must never be replaced.
	shell.select_slot(2)
	shell.confirm_new()
	fixture.slot = "slot_3"
	assert(fixture.create_world(102).ok)
	var other := store.root.path_join("slot_3/latest.json")
	var digest := FileAccess.get_sha256(other)
	var confirm: Button
	for control in shell.rows.get_children():
		if control is Button and control.accessibility_name == "确认新建": confirm = control
	assert(confirm != null)
	confirm.pressed.emit()
	assert(shell.overlay_mode == "start" and shell.coordinator.state.is_empty())
	assert(FileAccess.get_sha256(other) == digest)

	shell.select_slot(1)
	shell.continue_selected()
	while shell.mount_queued or shell.mounting: await process_frame
	assert(is_instance_valid(shell.arena))
	assert(title.vista == null and title.district == null)
	assert(shell.coordinator.slot == "slot_2")
	assert(shell.coordinator.state.session.probe == "expected")
	assert(shell.coordinator.shutdown().ok)
	var restored := store.load_snapshot("slot_2")
	assert(restored.ok and not restored.get("recovered",false))
	assert(restored.state.session.probe == "expected")
	var found := false
	for name in DirAccess.get_files_at(path.get_base_dir()):
		if name.begins_with("latest.json.damaged-"):
			found = FileAccess.get_sha256(path.get_base_dir().path_join(name)) == before
	assert(found)
	print("RELAY_RECOVERY_AND_STALE_OVERWRITE_PASS")
	shell.request_exit()
