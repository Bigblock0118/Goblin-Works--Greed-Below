extends Node
## A bad internet connection for one guest: passes packets between a guest and the host, and loses or delays some.
## Point the guest at `port` instead of the host's own. ENet sends lost reliable messages again, as it does for real.

var lost := 0.0  # The share of packets that never arrive, 0 to 1.
var delay := 0.0  # Seconds that every packet takes.
var jitter := 0.0  # Up to this many seconds more, so that packets also swap places.
var _guest := PacketPeerUDP.new()
var _host := PacketPeerUDP.new()
var _queue: Array[Array] = []  # [when it arrives, who it is for, the packet]
var _dice := RandomNumberGenerator.new()


func open(port: int, host_port: int) -> Error:
	_dice.seed = 7
	var error := _guest.bind(port, "127.0.0.1")
	return error if error != OK else _host.connect_to_host("127.0.0.1", host_port)


func close() -> void:
	_guest.close()
	_host.close()


func _process(_delta: float) -> void:
	_pass()


func _physics_process(_delta: float) -> void:
	_pass()


func _pass() -> void:
	var now := Time.get_ticks_usec() * 0.000001
	while _guest.get_available_packet_count() > 0:
		var packet := _guest.get_packet()
		_guest.set_dest_address(_guest.get_packet_ip(), _guest.get_packet_port())
		_send(now, _host, packet)
	while _host.get_available_packet_count() > 0:
		_send(now, _guest, _host.get_packet())
	var waiting: Array[Array] = []
	for item in _queue:
		if item[0] <= now:
			(item[1] as PacketPeerUDP).put_packet(item[2])
		else:
			waiting.append(item)
	_queue = waiting


func _send(now: float, to: PacketPeerUDP, packet: PackedByteArray) -> void:
	if _dice.randf() >= lost:
		_queue.append([now + delay + _dice.randf() * jitter, to, packet])
