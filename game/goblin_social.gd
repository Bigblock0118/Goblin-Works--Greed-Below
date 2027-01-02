extends Node
## How goblins notice things: they look at you and at machines that start, jump at a jam,
## and stop for a natter when two of them have nothing to do. All of it is show. The rules
## in Rust never hear of it.

const LOOK_AT_PLAYER := 4.5  # Metres.
const NOTICE := 10.0  # Metres at which a machine starting or jamming turns heads.
const STARTLE := 7.0
const CHAT_NEAR := 2.6
const CHAT_TIME := 5.0
## Jobs that can be dropped for a chat, and jobs that leave no neck free to look round.
const IDLE: Array[String] = ["", "wait", "ponder", "boss"]
const BUSY_HEAD: Array[String] = ["doze", "cower", "watch", "chat", "listen"]

var _events: Array[Dictionary] = []  # {"at", "left"}
var _chats: Array[Dictionary] = []  # {"a", "b", "left"}, by Goblin.
var _rest: Dictionary = {}  # Goblin -> seconds before it will chat again.


## Something happened at `at` that heads turn to. A jam also makes goblins nearby jump.
func happened(at: Vector3, jam: bool, goblins: Array[Goblin]) -> void:
	_events.append({"at": at, "left": 3.0})
	if not jam:
		return
	for goblin in goblins:
		if goblin.acting() == "" and goblin.job != "doze" and goblin.global_position.distance_to(at) < STARTLE:
			goblin.act("flinch")


## Call after every goblin has been given its place and job for the frame.
func update(delta: float, goblins: Array[Goblin], player: Vector3) -> void:
	for event in _events:
		event.left -= delta
	_events = _events.filter(func(e: Dictionary) -> bool: return e.left > 0.0)
	for goblin in _rest.keys():
		# One from an area that is gone may have been freed, which has() cannot be asked about.
		if not is_instance_valid(goblin) or not goblins.has(goblin):
			_rest.erase(goblin)
		else:
			_rest[goblin] -= delta
	_chat(delta, goblins)
	for goblin in goblins:
		goblin.glance = Vector3.INF
		if goblin.job in BUSY_HEAD:
			continue
		var at := goblin.global_position
		if at.distance_to(player) < LOOK_AT_PLAYER:
			goblin.glance = player
		for event in _events:
			if at.distance_to(event.at) < NOTICE:
				goblin.glance = event.at
		# The others look at whoever is talking.
		for other in goblins:
			if other != goblin and other.talking() and at.distance_to(other.global_position) < NOTICE:
				goblin.glance = other.global_position


func _chat(delta: float, goblins: Array[Goblin]) -> void:
	var talking: Array[Goblin] = []
	var going: Array[Dictionary] = []
	for chat in _chats:
		chat.left -= delta
		# Work, a gag or walking off ends it.
		if chat.left > 0.0 and is_instance_valid(chat.a) and is_instance_valid(chat.b) and goblins.has(chat.a) and goblins.has(chat.b) and _free(chat.a) and _free(chat.b):
			going.append(chat)
			talking.append_array([chat.a, chat.b])
	_chats = going
	for i in goblins.size():
		var a := goblins[i]
		if not _rest.has(a):
			_rest[a] = randf_range(3.0, 9.0)
		for j in range(i + 1, goblins.size()):
			var b := goblins[j]
			if talking.has(a) or talking.has(b) or _rest[a] > 0.0 or _rest.get(b, 1.0) > 0.0 or not _free(a) or not _free(b):
				continue
			var apart := a.global_position.distance_to(b.global_position)
			if apart > CHAT_NEAR or apart < 0.3:
				continue
			_chats.append({"a": a, "b": b, "left": CHAT_TIME})
			talking.append_array([a, b])
			_rest[a] = randf_range(20.0, 40.0)
			_rest[b] = randf_range(20.0, 40.0)
	for chat in _chats:
		# They take it in turns, a second and a half each.
		var first := fposmod(chat.left, 3.0) > 1.5
		_face(chat.a, chat.b, "chat" if first else "listen")
		_face(chat.b, chat.a, "listen" if first else "chat")


func _free(goblin: Goblin) -> bool:
	return goblin.acting() == "" and not goblin.talking() and goblin.is_still() and (goblin.job in IDLE or goblin.job in ["chat", "listen"])


func _face(goblin: Goblin, other: Goblin, job: String) -> void:
	var way := other.global_position - goblin.global_position
	goblin.face(atan2(-way.x, -way.z))
	goblin.job = job
