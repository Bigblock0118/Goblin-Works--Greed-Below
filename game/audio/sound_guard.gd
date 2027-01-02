extends Node
## Keeps a flaw in Godot 4.8 from crashing the game. When the volume of a sound changes, Godot frees
## the old volumes two frames later, without waiting for the sound thread, which may still be reading
## them if the computer held it up. Meeting that thread once a frame means it never is: the lock
## is only free when it isn't mixing.
## Without this the game can crash with signal 11 in AudioServer::_mix_step.

var met := 0  # Frames in which it has done so.


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _process(_delta: float) -> void:
	AudioServer.lock()
	AudioServer.unlock()
	met += 1
