extends RefCounted
## Keeps each game's goblin with it. A save holds its own goblin in its session,
## a guest's goblin for a friend's game is kept on the guest's computer, and saves
## from before this use the goblin the player had then. All of these files are
## named after the goblin file, so that tests never touch a player's own.


static func new_game_id() -> String:
	return "%x-%x%x" % [int(Time.get_unix_time_from_system()), randi(), randi()]


## A save from before games had ids is known by where it is.
static func old_game_id(save_path: String) -> String:
	return "old-" + save_path.md5_text()


static func _before_path(look_path: String) -> String:
	return look_path.get_basename() + "_before_saves.json"


static func _coop_path(look_path: String) -> String:
	return look_path.get_basename() + "_coop.json"


## Sets aside the goblin the player has now, once, for the saves made before this.
static func keep_old(look_path: String) -> void:
	if not FileAccess.file_exists(_before_path(look_path)):
		GoblinLook.save(GoblinLook.load_saved(look_path), _before_path(look_path))


## The goblin a save asks for.
static func of_session(meta: Dictionary, look_path: String) -> Dictionary:
	if meta.get("goblin") is Dictionary:
		return GoblinLook.checked(meta.goblin)
	return GoblinLook.load_saved(_before_path(look_path))


static func _read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or not json.data is Dictionary:
		return {}
	return json.data


## Writes beside the file first, so that a failure leaves the old one whole.
static func _write(path: String, data: Dictionary) -> bool:
	var file := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if file == null or not file.store_string(JSON.stringify(data, "\t", false, true)):
		return false
	file.close()
	return DirAccess.rename_absolute(path + ".tmp", path) == OK


## This player's goblin in a friend's game, or nothing if they haven't made one.
static func coop_look(game_id: String, look_path: String) -> Dictionary:
	var raw: Variant = _read(_coop_path(look_path)).get(game_id)
	return GoblinLook.checked(raw) if raw is Dictionary else {}


static func keep_coop_look(game_id: String, look: Dictionary, look_path: String) -> bool:
	var all := _read(_coop_path(look_path))
	all[game_id] = look
	return _write(_coop_path(look_path), all)


## Changes only the goblin in a save, and only if that file holds this game.
## A new game that hasn't been saved yet must not touch the save before it.
static func update_save(save_path: String, game_id: String, look: Dictionary) -> bool:
	var save := _read(save_path)
	if save.is_empty():
		return true
	var session: Dictionary = save.session if save.get("session") is Dictionary else {}
	if str(session.get("game_id", old_game_id(save_path))) != game_id:
		return true
	session["goblin"] = look
	session["game_id"] = game_id
	save["session"] = session
	return _write(save_path, save)
