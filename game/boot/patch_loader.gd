extends Node
## Loads a downloaded content update before any other script or scene.
##
## This is the first (and only) autoload, so its _init runs before the main
## scene and before any game script is compiled. A patch pack at
## user://updates/patch.pck then replaces the game's own files, and every
## script, scene and asset loads from it.
##
## Keep this file free of game classes: it ships inside the app and can't be
## changed by a patch itself.

const DIR := "user://updates/"
const STATE := DIR + "state.cfg"
const PACK := DIR + "patch.pck"
const MAX_TRIES := 2 ## starts in a row a patch may fail before it's set aside

## The update version that was loaded ("" when running the installed app).
var loaded_version := ""
## "" (no update), "loaded", "stale" (a newer app replaced it) or "disabled"
## (it failed to start twice, so the installed version runs instead).
var status := ""


func _init() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(STATE) != OK:
		return
	var base := str(ProjectSettings.get_setting("application/config/version", ""))
	if str(cfg.get_value("patch", "base", "")) != base:
		# A new app has been installed since: its own files are newer.
		DirAccess.remove_absolute(PACK)
		DirAccess.remove_absolute(STATE)
		status = "stale"
		return
	if not FileAccess.file_exists(PACK):
		return
	var tries := int(cfg.get_value("patch", "tries", 0))
	if tries >= MAX_TRIES:
		status = "disabled"
		return
	# Counted until the game reports a good start (see mark_good).
	cfg.set_value("patch", "tries", tries + 1)
	cfg.save(STATE)
	if ProjectSettings.load_resource_pack(PACK, true):
		loaded_version = str(cfg.get_value("patch", "version", ""))
		status = "loaded"
		print("Verdant: update %s loaded over app %s" % [loaded_version, base])


## Called once the game is up and running, so the update counts as good.
func mark_good() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(STATE) == OK and int(cfg.get_value("patch", "tries", 0)) > 0:
		cfg.set_value("patch", "tries", 0)
		cfg.save(STATE)
