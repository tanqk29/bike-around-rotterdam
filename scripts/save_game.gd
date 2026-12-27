class_name SaveGame
## Remembers your money, finds and settings between visits.
## Godot keeps the file here: Project > Open User Data Folder > save.cfg

const FILE := "user://save.cfg"

static var _file: ConfigFile


static func read(key: String, if_missing: Variant) -> Variant:
	if _file == null:
		_file = ConfigFile.new()
		_file.load(FILE) # No file yet on the very first visit: that is fine.
	return _file.get_value("game", key, if_missing)


static func write(key: String, value: Variant) -> void:
	read(key, value) # Makes sure the file is open.
	_file.set_value("game", key, value)
	_file.save(FILE)
