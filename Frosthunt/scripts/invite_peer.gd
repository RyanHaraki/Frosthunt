extends MultiplayerPeerExtension

# A room is a star. Only the host sees other hunters as peers.
signal invite_ready(code: String)
signal failed(reason: String)

const ALPHABET := "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
const FRAME_LIMIT := 1024 * 1024
const HEADER := 6 # int32 destination (sender on receive), channel, transfer mode.
const HANDSHAKE_MS := 15000
const MAX_ATTEMPTS := 4
const ERRORS := {
	"missing": "Invite expired or not found.",
	"full": "This hunt is full.",
	"slow": "Too many attempts. Try again later.",
	"taken": "Could not reserve a code. Try again.",
}

var code := ""
var _base := ""
var _host := false
var _id := 0
var _status := CONNECTION_DISCONNECTED
var _socket: WebSocketPeer
var _ready := false
var _deadline := 0
var _attempts := 0
var _peers := {}
var _inbox: Array[PackedByteArray] = []
var _target := TARGET_PEER_BROADCAST
var _mode := TRANSFER_MODE_RELIABLE
var _channel := 0
var _refuse := false

static func valid_code(value: String) -> bool:
	if value.length() != 6:
		return false
	for letter in value:
		if not ALPHABET.contains(letter):
			return false
	return true

func host(base_url: String) -> Error:
	_host = true
	_id = TARGET_PEER_SERVER
	_status = CONNECTION_CONNECTED
	_base = base_url.trim_suffix("/")
	return _connect_room()

func join(base_url: String, value: String) -> Error:
	code = value.strip_edges().to_upper()
	if not valid_code(code):
		return ERR_INVALID_PARAMETER
	_status = CONNECTION_CONNECTING
	_base = base_url.trim_suffix("/")
	return _connect_room()

func _connect_room() -> Error:
	if _host:
		code = ""
		for byte in Crypto.new().generate_random_bytes(6):
			code += ALPHABET[byte & 31]
	_attempts += 1
	_deadline = Time.get_ticks_msec() + HANDSHAKE_MS
	_socket = WebSocketPeer.new()
	_socket.inbound_buffer_size = FRAME_LIMIT * 2
	_socket.outbound_buffer_size = FRAME_LIMIT * 2
	_socket.max_queued_packets = 1024
	_socket.heartbeat_interval = 8.0
	var url := _base + ("/v1/host/" if _host else "/v1/join/") + code
	var result := _socket.connect_to_url(url)
	if result != OK:
		_close()
	return result

func is_ready() -> bool:
	return _ready


func has_peer(id: int) -> bool:
	return _peers.has(id)

func _poll() -> void:
	if _socket == null:
		return
	_socket.poll()
	while _socket != null and _socket.get_available_packet_count() > 0:
		var frame := _socket.get_packet()
		if _socket.was_string_packet():
			_control(frame.get_string_from_ascii())
		elif frame.size() > HEADER and frame.size() <= FRAME_LIMIT:
			if has_peer(frame.decode_s32(0)) and frame[5] <= TRANSFER_MODE_RELIABLE:
				_inbox.append(frame)
	if _socket == null:
		return
	if _socket.get_ready_state() == WebSocketPeer.STATE_CLOSED:
		# An immediate close can discard the text frame on native Godot.
		match _socket.get_close_code():
			4000: _control("error " + _socket.get_close_reason())
			4002: _fail("The host left the hunt.")
			4004: _fail("The host removed you from this hunt.")
			_: _fail("Invite connection lost." if _ready else "Cannot reach the invite service.")
	elif not _ready and Time.get_ticks_msec() > _deadline:
		_fail("Invite connection timed out.")

func _control(message: String) -> void:
	var fields := message.split(" ", false, 1)
	if fields.size() != 2:
		return
	if fields[0] == "error":
		if _host and not _ready and fields[1] == "taken" and _attempts < MAX_ATTEMPTS:
			_socket.close()
			if _connect_room() != OK:
				_fail("Cannot reach the invite service.")
			return
		_fail(ERRORS.get(fields[1], "Invite unavailable. Try again."))
		return
	var id := fields[1].to_int()
	if id < 1 or id > 0x7fffffff:
		return
	if not _ready and fields[0] == "ready" and _host == (id == TARGET_PEER_SERVER):
		_ready = true
		_id = id
		_status = CONNECTION_CONNECTED
		if _host:
			invite_ready.emit(code)
		else:
			_peers[TARGET_PEER_SERVER] = true
			peer_connected.emit(TARGET_PEER_SERVER)
	elif _host and _ready and id != TARGET_PEER_SERVER:
		if fields[0] == "add" and not has_peer(id):
			if _refuse:
				_socket.send_text("kick %d" % id)
				return
			_peers[id] = true
			peer_connected.emit(id)
		elif fields[0] == "remove":
			_drop(id, false)

func _drop(id: int, force: bool) -> void:
	if not _peers.erase(id):
		return
	# A remove control frame may follow movement in the very same poll.
	for i in range(_inbox.size() - 1, -1, -1):
		if _inbox[i].decode_s32(0) == id:
			_inbox.remove_at(i)
	if not force:
		peer_disconnected.emit(id)

func _fail(reason: String) -> void:
	var guests := _peers.keys()
	_close()
	if _host:
		# Keep the local hunt running if the internet connection fails.
		_status = CONNECTION_CONNECTED
		for id in guests:
			peer_disconnected.emit(id)
	failed.emit(reason)

func _close() -> void:
	if _socket != null:
		_socket.close()
		_socket = null
	_status = CONNECTION_DISCONNECTED
	_ready = false
	code = ""
	_inbox.clear()
	_peers.clear()

func _disconnect_peer(id: int, force: bool) -> void:
	if not has_peer(id):
		return
	if _host:
		_socket.send_text("kick %d" % id)
		_drop(id, force)
	else:
		_close()

func _put_packet_script(payload: PackedByteArray) -> Error:
	if _target == TARGET_PEER_BROADCAST and _peers.is_empty():
		return OK
	if not _ready or (_target > 0 and not has_peer(_target)):
		return ERR_UNAVAILABLE
	if payload.size() > FRAME_LIMIT - HEADER:
		return ERR_INVALID_PARAMETER
	# Skip stale motion before it can delay reliable actions on the TCP stream.
	if _mode != TRANSFER_MODE_RELIABLE and _socket.get_current_outbound_buffered_amount() > 65536:
		return OK
	var frame := PackedByteArray()
	frame.resize(HEADER)
	frame.encode_s32(0, _target)
	frame[4] = _channel
	frame[5] = _mode
	frame.append_array(payload)
	return _socket.send(frame)

func _get_packet_script() -> PackedByteArray:
	if _inbox.is_empty():
		return PackedByteArray()
	return _inbox.pop_front().slice(HEADER)

func _get_available_packet_count() -> int:
	return _inbox.size()

func _get_max_packet_size() -> int:
	return FRAME_LIMIT - HEADER

func _get_packet_peer() -> int:
	return 0 if _inbox.is_empty() else _inbox[0].decode_s32(0)

func _get_packet_channel() -> int:
	return 0 if _inbox.is_empty() else _inbox[0][4]

func _get_packet_mode() -> TransferMode:
	return TRANSFER_MODE_RELIABLE if _inbox.is_empty() else _inbox[0][5] as TransferMode

func _set_transfer_channel(value: int) -> void:
	_channel = value

func _get_transfer_channel() -> int:
	return _channel

func _set_transfer_mode(value: TransferMode) -> void:
	_mode = value

func _get_transfer_mode() -> TransferMode:
	return _mode

func _set_target_peer(value: int) -> void:
	_target = value

func _is_server() -> bool:
	return _host

func _get_unique_id() -> int:
	return _id

func _get_connection_status() -> ConnectionStatus:
	return _status

func _set_refuse_new_connections(enable: bool) -> void:
	_refuse = enable

func _is_refusing_new_connections() -> bool:
	return _refuse

func _is_server_relay_supported() -> bool:
	return false
