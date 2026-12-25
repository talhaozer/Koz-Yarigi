extends Node

# Device preferences live outside both the save slots and multiplayer snapshots.
const FILE := "user://settings.json"
const LOCK := FILE + ".lock"
const WINDOW_SIZE := Vector2i(1152,648)
const BUSES := {"master":"Master", "sfx":"SFX"}
var values := {"master":100, "sfx":100, "fullscreen":false}
var second_window := false
var dirty := false
var display_dirty := false
var deadline := 0
var resizing := 0

func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS
	if AudioServer.get_bus_index("SFX") < 0:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count-1,"SFX")
	AudioServer.set_bus_send(AudioServer.get_bus_index("SFX"),"Master")
	var saved := read_preferences()
	load_levels(saved)
	values.fullscreen = saved.get("fullscreen",false) == true
	if values.fullscreen:
		display(true)

func read_preferences() -> Dictionary:
	if not FileAccess.file_exists(FILE):
		return {}
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(FILE)) == OK and json.data is Dictionary:
		return json.data
	return {}

# Two windows on one computer share user://. A local loopback join gets
# its own pair of gains, without any dependence on peer IDs or game saves.
func use_second_window(enabled: bool):
	if enabled == second_window:
		return
	if not flush():
		return
	second_window = enabled
	load_levels(read_preferences())

func load_levels(saved: Dictionary):
	var levels = saved.get("second_window",saved) if second_window else saved
	if not levels is Dictionary:
		levels = saved
	for key in BUSES:
		var raw = levels.get(key,100)
		values[key] = clampi(roundi(raw),0,100) if raw is float or raw is int else 100
		apply_audio(key)

func apply_audio(key: String):
	var index := AudioServer.get_bus_index(BUSES[key])
	var gain: float = values[key]/100.0
	AudioServer.set_bus_volume_db(index,linear_to_db(maxf(gain,0.0001)))
	AudioServer.set_bus_mute(index,gain == 0.0)

func set_option(key: String,value):
	if key == "fullscreen":
		if not display(value):
			return
		values.fullscreen = value
		display_dirty = true
	elif BUSES.has(key):
		values[key] = clampi(roundi(value),0,100)
		apply_audio(key)
	else:
		return
	dirty = true
	deadline = Time.get_ticks_msec()+180

func flush() -> bool:
	if not dirty:
		return true
	# Serialize read/merge/rename if two local sliders are released together.
	var lock := ProjectSettings.globalize_path(LOCK)
	if DirAccess.dir_exists_absolute(lock) and Time.get_unix_time_from_system()-FileAccess.get_modified_time(lock)>10:
		DirAccess.remove_absolute(lock)
	var acquired := false
	for attempt in 12:
		if DirAccess.make_dir_absolute(lock)==OK:
			acquired = true
			break
		OS.delay_msec(1)
	if not acquired:
		deadline = Time.get_ticks_msec()+300
		return false
	var data := read_preferences()
	if second_window:
		data.second_window = {"master":values.master,"sfx":values.sfx}
	else:
		for key in BUSES:
			data[key] = values[key]
	if display_dirty or not data.has("fullscreen"):
		data.fullscreen = values.fullscreen
	var ok := SaveManager.atomic_write(FILE,JSON.stringify(data,"  "))
	DirAccess.remove_absolute(lock)
	dirty = not ok
	if ok:
		display_dirty = false
	if not ok:
		deadline = Time.get_ticks_msec()+3000
		SaveManager.notify("Ayarlar kaydedilemedi")
	return ok

func display(full: bool) -> bool:
	if DisplayServer.get_name()=="headless" or get_window().is_embedded() or OS.get_cmdline_args().has("--wid"):
		SaveManager.notify("Tam ekran için oyunu ayrı pencerede aç.")
		return false
	resizing = 0
	if full:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		resizing = Time.get_ticks_msec()+3000
	return true

func _process(_delta):
	var now := Time.get_ticks_msec()
	if resizing!=0:
		if DisplayServer.window_get_mode()==DisplayServer.WINDOW_MODE_WINDOWED:
			DisplayServer.window_set_size(WINDOW_SIZE)
			get_window().move_to_center()
			resizing = 0
		elif now>resizing:
			resizing = 0
	if dirty and now>=deadline:
		flush()

func _exit_tree():
	flush()
