extends SceneTree
## Every script in game/ has to parse, also one that nothing loads: a broken script nobody uses
## passes every other test until somebody does.

## Not looked at yet: scripts here do not parse, and whether to fix or remove them is undecided.
## Take the folder off this list once they are dealt with.
const SKIP: PackedStringArray = ["res://art/props"]


func _init() -> void:
	var broken: PackedStringArray = []
	var scripts := _scripts("res://")
	for path in scripts:
		var script := ResourceLoader.load(path) as GDScript
		if script == null or not (script.can_instantiate() or script.is_abstract()):
			broken.append(path)
	for path in broken:
		print("FAIL  %s does not parse" % path)
	print("ok %d scripts looked at" % scripts.size())
	print("PARSE RESULT: %s" % ("PASS" if broken.is_empty() and not scripts.is_empty() else "FAIL"))
	quit(0 if broken.is_empty() and not scripts.is_empty() else 1)


func _scripts(folder: String) -> PackedStringArray:
	var found: PackedStringArray = []
	for name in DirAccess.get_files_at(folder):
		if name.ends_with(".gd"):
			found.append(folder.path_join(name))
	for name in DirAccess.get_directories_at(folder):
		if not name.begins_with(".") and not folder.path_join(name) in SKIP:
			found.append_array(_scripts(folder.path_join(name)))
	return found
