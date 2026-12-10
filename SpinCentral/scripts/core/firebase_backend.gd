class_name FirebaseBackend
extends Node
## Online backend: Firebase Anonymous Auth (guest accounts) + the Cloud Function "api".
## Talks to Firebase's REST endpoints directly, so no Godot plugin is needed.
## The server decides every result; this class only sends requests and returns replies.

const AUTH_FILE := "user://auth.json"
## Where the guest login is kept (test runs use one file per --profile).
var auth_path := AUTH_FILE
const SIGN_UP_URL := "https://identitytoolkit.googleapis.com/v1/accounts:signUp?key=%s"
const REFRESH_URL := "https://securetoken.googleapis.com/v1/token?key=%s"

var api_key := ""
var functions_url := ""
var sign_up_url := SIGN_UP_URL
var refresh_url := REFRESH_URL
var test_ad_url := ""
var uid := ""
var _id_token := ""
var _refresh_token := ""
var _expires_at := 0


func configure(cfg: Dictionary) -> void:
	api_key = String(cfg.get("api_key", ""))
	functions_url = String(cfg.get("functions_url", "")).trim_suffix("/")
	# Test builds only: point auth at the local fake server (server/functions/tools/fake_server.js).
	if OS.is_debug_build():
		if cfg.has("test_sign_up_url"):
			sign_up_url = String(cfg["test_sign_up_url"]) + "?key=%s"
		if cfg.has("test_refresh_url"):
			refresh_url = String(cfg["test_refresh_url"]) + "?key=%s"
		test_ad_url = String(cfg.get("test_ad_url", ""))


## Called after a rewarded ad finishes. In the real app Google tells our server directly
## (server-side verification), so there's nothing to send. Test builds against the fake
## server send a stand-in for Google's callback.
func ad_completed() -> void:
	if OS.is_debug_build() and test_ad_url != "":
		await _request(test_ad_url, "{}", ["Content-Type: application/json", "Authorization: Bearer " + _id_token])


func sign_in() -> Dictionary:
	if FileAccess.file_exists(auth_path):
		var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string(auth_path))
		if typeof(saved) == TYPE_DICTIONARY:
			_refresh_token = String(saved.get("refresh_token", ""))
			uid = String(saved.get("uid", ""))
	var ok := false
	if _refresh_token != "":
		ok = await _refresh()
	if not ok:
		ok = await _sign_up_guest()
	if not ok:
		return {"ok": false, "error": "auth_failed"}
	return await call_action("profile", {})


func call_action(action: String, args: Dictionary) -> Dictionary:
	if action == "spin":
		args = args.duplicate()
		args.erase("forced_grid") # the server never accepts these
		args.erase("forced_seed")
	if Time.get_unix_time_from_system() > _expires_at - 60:
		if not await _refresh():
			return {"ok": false, "error": "auth_failed"}
	var r := await _request(functions_url + "/" + action, JSON.stringify(args), ["Content-Type: application/json", "Authorization: Bearer " + _id_token])
	if r["code"] == 401 and await _refresh():
		r = await _request(functions_url + "/" + action, JSON.stringify(args), ["Content-Type: application/json", "Authorization: Bearer " + _id_token])
	if action == "delete_account" and r["code"] == 200:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(auth_path))
	var body: Dictionary = r["body"]
	if body.is_empty():
		return {"ok": false, "error": "network" if r["code"] == 0 else "server"}
	return body


func _sign_up_guest() -> bool:
	var r := await _request(sign_up_url % api_key, JSON.stringify({"returnSecureToken": true}), ["Content-Type: application/json"])
	var b: Dictionary = r["body"]
	if r["code"] != 200 or not b.has("idToken"):
		return false
	_set_tokens(String(b["idToken"]), String(b["refreshToken"]), String(b["localId"]), int(b.get("expiresIn", "3600")))
	return true


func _refresh() -> bool:
	if _refresh_token == "":
		return false
	var form := "grant_type=refresh_token&refresh_token=" + _refresh_token.uri_encode()
	var r := await _request(refresh_url % api_key, form, ["Content-Type: application/x-www-form-urlencoded"])
	var b: Dictionary = r["body"]
	if r["code"] != 200 or not b.has("id_token"):
		return false
	_set_tokens(String(b["id_token"]), String(b["refresh_token"]), String(b["user_id"]), int(b.get("expires_in", "3600")))
	return true


func _set_tokens(id_token: String, refresh_token: String, user_id: String, expires_in: int) -> void:
	_id_token = id_token
	_refresh_token = refresh_token
	uid = user_id
	_expires_at = int(Time.get_unix_time_from_system()) + expires_in
	var f := FileAccess.open(auth_path, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"refresh_token": _refresh_token, "uid": uid}))


## Returns {"code": http status (0 = no connection), "body": Dictionary}.
func _request(url: String, body: String, headers: Array) -> Dictionary:
	var http := HTTPRequest.new()
	http.timeout = 12.0
	add_child(http)
	var err := http.request(url, PackedStringArray(headers), HTTPClient.METHOD_POST, body)
	if err != OK:
		http.queue_free()
		return {"code": 0, "body": {}}
	var r: Array = await http.request_completed
	http.queue_free()
	var parsed: Variant = JSON.parse_string((r[3] as PackedByteArray).get_string_from_utf8())
	var code: int = r[1] if r[0] == HTTPRequest.RESULT_SUCCESS else 0
	return {"code": code, "body": parsed if typeof(parsed) == TYPE_DICTIONARY else {}}
