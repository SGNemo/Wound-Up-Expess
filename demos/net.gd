class_name Net
extends Node
## Verbindung zu bis zu drei Freunden, ohne Server dazwischen: Einer ist Gastgeber, die anderen
## geben seine Adresse ein. Den Weg durch den Router öffnet UPnP, wenn der Router das kann.

signal address_found(address: String, open: bool)

const PORT := 24681
const MOST := 4

var _search: Thread
var _upnp: UPNP


func host() -> bool:
	var peer := ENetMultiplayerPeer.new()
	if peer.create_server(PORT, MOST - 1) != OK:
		return false
	multiplayer.multiplayer_peer = peer
	_search = Thread.new()
	_search.start(_open_router)
	return true


func join(address: String) -> bool:
	address = address.strip_edges()
	var port := PORT
	if address.count(":") == 1:
		port = address.get_slice(":", 1).to_int()
		address = address.get_slice(":", 0)
	if address == "" or port <= 0 or port > 65535:
		return false
	var peer := ENetMultiplayerPeer.new()
	if peer.create_client(address, port) != OK:
		return false
	multiplayer.multiplayer_peer = peer
	return true


func leave() -> void:
	if multiplayer.multiplayer_peer is ENetMultiplayerPeer:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	_finish_search()


func _exit_tree() -> void:
	_finish_search()


## Adressen im eigenen Netz, für Freunde im selben WLAN.
static func home_addresses() -> PackedStringArray:
	var found := PackedStringArray()
	for address in IP.get_local_addresses():
		if address.begins_with("192.168.") or address.begins_with("10.") or address.begins_with("172.") and address.get_slice(".", 1).to_int() in range(16, 32):
			found.append(address)
	return found


## Läuft nebenher, der Router braucht ein paar Sekunden.
func _open_router() -> void:
	var upnp := UPNP.new()
	var address := ""
	var open := false
	if upnp.discover(2500) == UPNP.UPNP_RESULT_SUCCESS and upnp.get_gateway() != null and upnp.get_gateway().is_valid_gateway():
		open = upnp.add_port_mapping(PORT, PORT, "Jahrmarkt", "UDP", 14400) == UPNP.UPNP_RESULT_SUCCESS \
			or upnp.add_port_mapping(PORT, PORT, "Jahrmarkt", "UDP") == UPNP.UPNP_RESULT_SUCCESS
		address = upnp.query_external_address()
	_found.call_deferred(upnp, address, open)


func _found(upnp: UPNP, address: String, open: bool) -> void:
	_upnp = upnp if open else null
	address_found.emit(address, open)


func _finish_search() -> void:
	if _search != null:
		_search.wait_to_finish()
		_search = null
	if _upnp != null:
		_upnp.delete_port_mapping(PORT, "UDP")
		_upnp = null
