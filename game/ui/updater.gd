class_name Updater
extends Node
## Checks GitHub for a newer release of the game and installs it in place.
##
## Each release carries an update.json:
##   {"version": "0.15.2", "base": "0.15.0", "notes": "...",
##    "patches": {"android": {"name": "...pck", "size": n, "sha256": "..."}, ...},
##    "full": {"android": "verdant.apk", "windows": "verdant-windows.zip"}}
## When the installed app matches "base", only the small patch pack is
## downloaded; it's loaded at the next start (see boot/patch_loader.gd).
## Otherwise the update needs the new app, and the download page opens.

signal changed

enum State { IDLE, CHECKING, UP_TO_DATE, AVAILABLE, NEEDS_APP, DOWNLOADING, READY, ERROR }

const API := "https://api.github.com/repos/%s/releases/latest"
const HEADERS := ["User-Agent: Verdant-Game-Updater", "Accept: application/vnd.github+json"]
const PART := "user://updates/download.part"

var state := State.IDLE
var message := ""
var latest := "" ## newest version on GitHub
var notes := ""
var size := 0 ## bytes to download for the patch
var progress := 0.0 ## 0..1 while downloading

var _patch_url := ""
var _patch_sha := ""
var _app_url := ""
var _page_url := ""
var _dl: HTTPRequest = null


func _process(_delta: float) -> void:
	if state == State.DOWNLOADING and _dl != null:
		var total := maxi(_dl.get_body_size(), size)
		if total > 0:
			var p := clampf(float(_dl.get_downloaded_bytes()) / total, 0.0, 1.0)
			if absf(p - progress) > 0.01:
				progress = p
				message = "Downloading… %d%%" % roundi(p * 100.0)
				changed.emit()


## The version line shown in Settings.
func version_text() -> String:
	var t := "Version %s" % GameVersion.VERSION
	if GameVersion.compare(GameVersion.VERSION, GameVersion.base()) != 0:
		t += " (app %s)" % GameVersion.base()
	if _loader_status() == "disabled":
		t += " · last update didn't start"
	return t


## The boot loader's status ("" when it isn't running, as in tests).
func _loader_status() -> String:
	var pl := get_node_or_null("/root/PatchLoader")
	return str(pl.get("status")) if pl != null else ""


## Moves a downloaded pack into place for the boot loader to load next start.
static func install(pack_path: String, version: String) -> bool:
	var dir := "user://updates/"
	DirAccess.make_dir_recursive_absolute(dir)
	if FileAccess.file_exists(dir + "patch.pck"):
		DirAccess.remove_absolute(dir + "patch.pck")
	if DirAccess.rename_absolute(pack_path, dir + "patch.pck") != OK:
		return false
	var cfg := ConfigFile.new()
	cfg.set_value("patch", "version", version)
	cfg.set_value("patch", "base", GameVersion.base())
	cfg.set_value("patch", "tries", 0)
	return cfg.save(dir + "state.cfg") == OK


func check() -> void:
	if state == State.CHECKING or state == State.DOWNLOADING:
		return
	_to(State.CHECKING, "Checking for updates…")
	# VERDANT_UPDATE_API points tests at a local server instead of GitHub.
	var api := OS.get_environment("VERDANT_UPDATE_API")
	var rel: Variant = await _get_json(api if api != "" else API % GameVersion.REPO)
	if not rel is Dictionary:
		return
	var r: Dictionary = rel
	_page_url = str(r.get("html_url", "https://github.com/%s/releases" % GameVersion.REPO))
	var assets := {}
	for a: Variant in r.get("assets", []):
		if a is Dictionary:
			assets[str(a["name"])] = str(a["browser_download_url"])
	latest = str(r.get("tag_name", "")).trim_prefix("v")
	notes = str(r.get("body", ""))
	if latest == "" or GameVersion.compare(latest, GameVersion.VERSION) <= 0:
		_to(State.UP_TO_DATE, "You have the latest version.")
		return
	if not assets.has("update.json"):
		_app_url = _page_url
		_to(State.NEEDS_APP, "Version %s is out. It needs the new app." % latest)
		return
	var man: Variant = await _get_json(assets["update.json"])
	if not man is Dictionary:
		return
	var m: Dictionary = man
	var plat := GameVersion.platform()
	var full: Dictionary = m.get("full", {})
	_app_url = str(assets.get(str(full.get(plat, "")), _page_url))
	var patch: Dictionary = (m.get("patches", {}) as Dictionary).get(plat, {})
	if str(m.get("base", "")) == GameVersion.base() and not patch.is_empty() and assets.has(str(patch.get("name", ""))):
		_patch_url = assets[str(patch["name"])]
		_patch_sha = str(patch.get("sha256", ""))
		size = int(patch.get("size", 0))
		_to(State.AVAILABLE, "Version %s is ready to download (%s)." % [latest, _mb(size)])
	else:
		_to(State.NEEDS_APP, "Version %s is out. It needs the new app (a full download)." % latest)


## Downloads and installs the patch; it applies from the next start.
func download() -> void:
	if state != State.AVAILABLE:
		return
	DirAccess.make_dir_recursive_absolute("user://updates/")
	if FileAccess.file_exists(PART):
		DirAccess.remove_absolute(PART)
	progress = 0.0
	_to(State.DOWNLOADING, "Downloading… 0%")
	_dl = HTTPRequest.new()
	_dl.download_file = PART
	_dl.timeout = 120.0
	_use_proxy(_dl, _patch_url)
	add_child(_dl)
	if _dl.request(_patch_url, HEADERS) != OK:
		_fail("Couldn't start the download.")
		return
	var res: Array = await _dl.request_completed
	_dl.queue_free()
	_dl = null
	if int(res[0]) != HTTPRequest.RESULT_SUCCESS or int(res[1]) != 200:
		_fail("The download failed (%s). Try again in a moment." % _why(res))
		return
	if size > 0 and FileAccess.open(PART, FileAccess.READ).get_length() != size:
		_fail("The download was incomplete. Try again.")
		return
	if _patch_sha != "" and FileAccess.get_sha256(PART) != _patch_sha:
		_fail("The download didn't check out. Try again.")
		return
	if not install(PART, latest):
		_fail("Couldn't install the update.")
		return
	var how := "Close Verdant and open it again" if OS.has_feature("mobile") else "Restart Verdant"
	_to(State.READY, "Version %s is installed. %s to play it." % [latest, how])


## Opens the download page for a full app update.
func open_app_page() -> void:
	OS.shell_open(_app_url if _app_url != "" else _page_url)


## Restarts (desktop) or closes the game so the update loads.
func restart() -> void:
	if not OS.has_feature("mobile"):
		OS.set_restart_on_exit(true)
	get_tree().quit()


## Honors an HTTPS_PROXY setting (desktop networks behind a proxy), except
## for local addresses.
static func _use_proxy(h: HTTPRequest, url: String) -> void:
	if url.begins_with("http://127.0.0.1") or url.begins_with("http://localhost"):
		return
	var p := OS.get_environment("HTTPS_PROXY")
	if p == "":
		p = OS.get_environment("https_proxy")
	if p == "":
		return
	p = p.trim_prefix("http://").trim_prefix("https://").trim_suffix("/")
	if "@" in p:
		p = p.split("@")[1]
	var hp := p.rsplit(":", true, 1)
	if hp.size() == 2 and hp[1].is_valid_int():
		h.set_https_proxy(hp[0], int(hp[1]))
		h.set_http_proxy(hp[0], int(hp[1]))


func _get_json(url: String) -> Variant:
	var http := HTTPRequest.new()
	http.timeout = 20.0
	_use_proxy(http, url)
	add_child(http)
	if http.request(url, HEADERS) != OK:
		http.queue_free()
		_fail("Couldn't reach GitHub.")
		return null
	var res: Array = await http.request_completed
	http.queue_free()
	if int(res[0]) != HTTPRequest.RESULT_SUCCESS:
		_fail("Couldn't reach GitHub (%s). Check your connection." % _why(res))
		return null
	var code := int(res[1])
	if code == 404:
		_to(State.UP_TO_DATE, "No releases have been published yet.")
		return null
	if code == 403 or code == 429:
		_fail("GitHub is busy right now. Try again in a few minutes.")
		return null
	if code != 200:
		_fail("GitHub answered %d. Try again later." % code)
		return null
	var data: Variant = JSON.parse_string((res[3] as PackedByteArray).get_string_from_utf8())
	if data == null:
		_fail("The update information couldn't be read.")
	return data


func _why(res: Array) -> String:
	match int(res[0]):
		HTTPRequest.RESULT_CANT_CONNECT, HTTPRequest.RESULT_CANT_RESOLVE:
			return "no connection"
		HTTPRequest.RESULT_TIMEOUT:
			return "timed out"
		HTTPRequest.RESULT_TLS_HANDSHAKE_ERROR:
			return "secure connection failed"
	return "code %d" % int(res[1]) if int(res[1]) != 0 else "error %d" % int(res[0])


static func _mb(bytes: int) -> String:
	if bytes <= 0:
		return "small"
	if bytes < 1024 * 1024:
		return "%d KB" % maxi(1, bytes / 1024)
	return "%.1f MB" % (bytes / 1048576.0)


func _fail(text: String) -> void:
	_to(State.ERROR, text)


func _to(s: State, text: String) -> void:
	state = s
	message = text
	changed.emit()
