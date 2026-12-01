class_name GameVersion
extends RefCounted
## The version of the game's content. In-game updates replace this file, so
## it can run ahead of the installed app's version (the "base" in
## project.godot, which only changes with a full app release).

const VERSION := "0.15.12"
const REPO := "theprobyte/age" ## GitHub repository that publishes releases


## The installed app's own version.
static func base() -> String:
	return str(ProjectSettings.get_setting("application/config/version", ""))


## -1, 0 or 1 as version a is older, the same or newer than b ("0.15.2").
static func compare(a: String, b: String) -> int:
	var pa := a.trim_prefix("v").split(".")
	var pb := b.trim_prefix("v").split(".")
	for i in maxi(pa.size(), pb.size()):
		var x := int(pa[i]) if i < pa.size() else 0
		var y := int(pb[i]) if i < pb.size() else 0
		if x != y:
			return 1 if x > y else -1
	return 0


## Which update files this build uses: "android", "windows" or "linux".
static func platform() -> String:
	if OS.has_feature("android"):
		return "android"
	if OS.has_feature("windows"):
		return "windows"
	if OS.has_feature("linux"):
		return "linux"
	return ""
