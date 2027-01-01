extends RefCounted
## Crash diagnostics a player can hand over without a computer.
##
## A session marker says whether the last run ended cleanly (it is "running"
## while the app is in the foreground and "paused" once Android backgrounds
## it, so a kill in the background does not count as a crash). A short trail of
## recent actions, with the position, is kept on disk so the moments before a
## native crash survive it. report() gathers both, the device and the tail of
## the engine's log files into one text the player copies from Settings.

const STATE_PATH := "user://session_state.txt"
const TRAIL_PATH := "user://trail.txt"
const TRAIL_PREV_PATH := "user://trail_prev.txt"
const TRAIL_SIZE := 40

static var crashed_last_time := false
static var _trail: PackedStringArray = []
static var _app_version := ""


static func start(app_version: String) -> void:
	_app_version = app_version
	var state := FileAccess.get_file_as_string(STATE_PATH).strip_edges()
	crashed_last_time = state == "running"
	if FileAccess.file_exists(TRAIL_PATH):
		var dir := DirAccess.open("user://")
		if dir:
			if dir.file_exists("trail_prev.txt"):
				dir.remove("trail_prev.txt")
			dir.rename("trail.txt", "trail_prev.txt")
	_trail.clear()
	set_state("running")
	note("start v%s" % app_version)


static func set_state(state: String) -> void:
	var f := FileAccess.open(STATE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(state)


static func note(text: String) -> void:
	var t := Time.get_time_dict_from_system()
	_trail.append("%02d:%02d:%02d %s" % [t.hour, t.minute, t.second, text])
	if _trail.size() > TRAIL_SIZE:
		_trail = _trail.slice(_trail.size() - TRAIL_SIZE)
	var f := FileAccess.open(TRAIL_PATH, FileAccess.WRITE)
	if f:
		f.store_string("\n".join(_trail))


static func _tail(path: String, lines: int) -> String:
	if not FileAccess.file_exists(path):
		return ""
	var all := FileAccess.get_file_as_string(path).split("\n")
	return "\n".join(all.slice(max(0, all.size() - lines)))


static func _previous_log() -> String:
	# Godot renames the last run's godot.log to godot<timestamp>.log at start.
	var dir := DirAccess.open("user://logs")
	if dir == null:
		return ""
	var names: Array = []
	for n in dir.get_files():
		if n.begins_with("godot") and n.ends_with(".log") and n != "godot.log":
			names.append(n)
	names.sort()
	return "" if names.is_empty() else "user://logs/" + String(names.back())


static func report() -> String:
	var out: PackedStringArray = []
	out.append("Chess 3D %s" % _app_version)
	out.append("%s %s, %s, %d cores" % [OS.get_name(), OS.get_version(), OS.get_model_name(), OS.get_processor_count()])
	out.append("GPU: %s (%s)" % [RenderingServer.get_video_adapter_name(), RenderingServer.get_video_adapter_api_version()])
	out.append("Memory: %d MB static" % int(OS.get_static_memory_usage() / 1048576))
	out.append("Last session crashed: %s" % ("yes" if crashed_last_time else "no"))
	out.append("\n--- actions before the last exit ---")
	out.append(FileAccess.get_file_as_string(TRAIL_PREV_PATH))
	var prev := _previous_log()
	if prev != "":
		out.append("\n--- last session log (%s) ---" % prev.get_file())
		out.append(_tail(prev, 80))
	out.append("\n--- this session ---")
	out.append("\n".join(_trail))
	out.append(_tail("user://logs/godot.log", 40))
	return "\n".join(out)
