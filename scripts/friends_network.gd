extends Node

signal received(peer: String, packet: Dictionary)
signal presence_changed
signal paired(peer: String, contact: Dictionary)
signal invitation_failed

const DEFAULT_PORT := 24657
const MAX_FRAME := 32768
const MAX_LINKS := 24
const RETRY_SECONDS := 12.0
var server := TCPServer.new()
var links: Array[Dictionary] = []
var contacts: Dictionary
var local_id: String
var secret: String
var port := DEFAULT_PORT
var enabled := false
var clock := 0.0
var next_dial := 0.0
var next_beat := 0.0

static func token() -> String:
	return Crypto.new().generate_random_bytes(16).hex_encode()

static func valid_token(value: Variant) -> bool:
	return value is String and value.length() == 32 and value.to_lower() == value and value.is_valid_hex_number(false)

func listen_at(value: int) -> Error:
	stop()
	port = value
	var result := server.listen(port,"0.0.0.0")
	if result == OK:
		enabled = true
		next_dial = clock
	return result

func stop() -> void:
	enabled = false
	server.stop()
	for link in links:
		link.socket.disconnect_from_host()
	links.clear()
	presence_changed.emit()

func endpoints() -> PackedStringArray:
	var addresses := PackedStringArray()
	for address in IP.get_local_addresses():
		if address.is_valid_ip_address() and ":" not in address and not address.begins_with("127.") and not address.begins_with("169.254."):
			addresses.append(address)
	addresses.append("127.0.0.1")
	return addresses

func invite(address: String) -> String:
	if not enabled or not ipv4(address):
		return ""
	return "IB1."+Marshalls.utf8_to_base64(JSON.stringify([address,port,local_id,secret]))

static func ipv4(address: Variant) -> bool:
	return address is String and ":" not in address and address.is_valid_ip_address() and address != "0.0.0.0"

func add_code(code: String) -> Error:
	if not enabled or not code.begins_with("IB1.") or code.length() > 320:
		return ERR_INVALID_PARAMETER
	var decoded: Variant = JSON.parse_string(Marshalls.base64_to_utf8(code.substr(4)))
	if not decoded is Array or decoded.size() != 4 or not ipv4(decoded[0]) or not valid_token(decoded[2]) or not valid_token(decoded[3]):
		return ERR_INVALID_DATA
	var host_port := int(decoded[1]) if decoded[1] is float else 0
	var peer: String = decoded[2]
	if host_port < 1024 or host_port > 65535 or peer == local_id or online(peer):
		return ERR_INVALID_PARAMETER
	return dial(peer,decoded[0],host_port,token(),decoded[3])

func online(peer: String) -> bool:
	return links.any(func(link): return link.peer == peer and link.ready)

func send(peer: String, packet: Dictionary) -> bool:
	for link in links:
		if link.ready and link.peer == peer:
			return queue(link,packet)
	return false

func make_link(socket: StreamPeerTCP) -> Dictionary:
	return {"socket":socket,"peer":"","ready":false,"outbound":false,"hello":{},"sent":false,
		"rx":PackedByteArray(),"tx":PackedByteArray(),"seen":clock,"created":clock}

func dial(peer: String, host: String, host_port: int, key: String, invite_secret := "") -> Error:
	if links.size() >= MAX_LINKS or links.any(func(link): return link.peer == peer):
		return ERR_BUSY
	var socket := StreamPeerTCP.new()
	var result := socket.connect_to_host(host,host_port)
	if result != OK:
		return result
	var link := make_link(socket)
	link.peer = peer
	link.outbound = true
	link.hello = {"type":"hello","id":local_id,"to":peer,"key":key,"invite":invite_secret,"port":port}
	links.append(link)
	return OK

func _process(delta: float) -> void:
	if not enabled:
		return
	clock += delta
	for _i in range(4):
		if not server.is_connection_available():
			break
		var socket := server.take_connection()
		if socket == null:
			break
		if links.size() < MAX_LINKS:
			links.append(make_link(socket))
		else:
			socket.disconnect_from_host()
	for link in links.duplicate():
		if not pump(link):
			disconnect_link(link)
	if clock >= next_dial:
		next_dial = clock+RETRY_SECONDS
		for peer: String in contacts:
			var friend: Dictionary = contacts[peer]
			if friend.get("dial",false) and links.size() < MAX_LINKS:
				dial(peer,friend.host,friend.port,friend.key)
	if clock >= next_beat:
		next_beat = clock+5.0
		for link in links:
			if link.ready:
				queue(link,{"type":"ping"})

func pump(link: Dictionary) -> bool:
	var socket: StreamPeerTCP = link.socket
	socket.poll()
	var state := socket.get_status()
	if state == StreamPeerTCP.STATUS_CONNECTING:
		return clock-link.created < 8
	if state != StreamPeerTCP.STATUS_CONNECTED or clock-link.seen > 23 or (not link.ready and clock-link.created > 8):
		return false
	if link.outbound and not link.sent:
		link.sent = true
		queue(link,link.hello)
	var count := mini(8192,socket.get_available_bytes())
	if count > 0:
		var result := socket.get_partial_data(count)
		if result[0] != OK:
			return false
		link.rx.append_array(result[1])
		var frames := 0
		while frames < 64:
			var end: int = link.rx.find(10)
			if end < 0:
				break
			if end > MAX_FRAME:
				return false
			var frame: PackedByteArray = link.rx.slice(0,end)
			link.rx = link.rx.slice(end+1)
			var packet: Variant = JSON.parse_string(frame.get_string_from_utf8())
			if not packet is Dictionary or not consume(link,packet):
				return false
			link.seen = clock
			frames += 1
		if link.rx.size() > MAX_FRAME:
			return false
	if not link.tx.is_empty():
		var result := socket.put_partial_data(link.tx)
		if result[0] != OK:
			return false
		link.tx = link.tx.slice(result[1])
	return true

func queue(link: Dictionary, packet: Dictionary) -> bool:
	var frame := (JSON.stringify(packet)+"\n").to_utf8_buffer()
	if frame.size() > MAX_FRAME or link.tx.size()+frame.size() > MAX_FRAME*4:
		return false
	link.tx.append_array(frame)
	return true

func consume(link: Dictionary, packet: Dictionary) -> bool:
	if link.ready:
		if packet.get("type") == "ping":
			return queue(link,{"type":"pong"})
		if packet.get("type") != "pong":
			received.emit(link.peer,packet)
		return true
	if link.outbound:
		if packet.get("type") != "hello_ok" or packet.get("id") != link.peer or packet.get("key") != link.hello.key:
			return false
		if not contacts.has(link.peer) or not String(link.hello.invite).is_empty():
			paired.emit(link.peer,{"host":link.socket.get_connected_host(),"port":int(packet.get("port",port)),"key":link.hello.key,"dial":true})
	else:
		var peer: Variant = packet.get("id")
		var key: Variant = packet.get("key")
		if packet.get("type") != "hello" or packet.get("to") != local_id or not valid_token(peer) or not valid_token(key) or peer == local_id:
			return false
		var is_new: bool = not contacts.has(peer)
		if is_new:
			if packet.get("invite") != secret or contacts.size() >= MAX_LINKS*2:
				return false
		elif contacts[peer].key != key:
			if packet.get("invite") != secret or online(peer):
				return false
			is_new = true
		if online(peer):
			return false
		link.peer = peer
		if is_new:
			paired.emit(peer,{"host":link.socket.get_connected_host(),"port":clampi(int(packet.get("port",DEFAULT_PORT)),1024,65535),"key":key,"dial":false})
		queue(link,{"type":"hello_ok","id":local_id,"key":key,"port":port})
	link.ready = true
	presence_changed.emit()
	return true

func disconnect_link(link: Dictionary) -> void:
	link.socket.disconnect_from_host()
	links.erase(link)
	if link.outbound and not link.ready and not String(link.hello.get("invite","")).is_empty():
		invitation_failed.emit()
	presence_changed.emit()
