extends Node
## Autoload "Net": kein Online-Spiel im Haus. Die Regeln und Menüs aus dem
## 2D-Spiel fragen trotzdem danach.

signal partner_changed(present: bool)
signal message(m: Dictionary)

enum State { OFF, CONNECTING, WAITING, CONNECTED, ERROR }

const COOP_PLAYERS := 1
var state := State.OFF
var coop: Node = null
var code := ""
var url_room := ""
var url_versus := false
var host_id := 0
var spieler := 1
var _id := 0


func is_guest() -> bool:
	return false


func is_host() -> bool:
	return false


func is_coop() -> bool:
	return false


func in_room() -> bool:
	return false


func partner() -> bool:
	return false


func host() -> void:
	pass


func join(_c: String) -> void:
	pass


func leave() -> void:
	pass


func invite_link() -> String:
	return ""


func room_from_text(_t: String) -> String:
	return ""


func status_text() -> String:
	return ""


func send(_msg: Dictionary) -> void:
	pass


func fx(_msg: Dictionary) -> void:
	pass


func new_id() -> int:
	_id += 1
	return _id
