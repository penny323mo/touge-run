class_name BuildInfo
extends RefCounted
## Reads build_info.gen.json written by tools/build_web.sh (commit, build time). Falls back to "dev".

const PATH := "res://game/resources/settings/build_info.gen.json"


static func load_info() -> Dictionary:
	var info := {
		"version": str(ProjectSettings.get_setting("application/config/version", "0.0.0")),
		"commit": "dev",
		"built_utc": "",
		"godot": Engine.get_version_info().get("string", ""),
	}
	if FileAccess.file_exists(PATH):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		if parsed is Dictionary:
			info.merge(parsed, true)
	return info


static func short_label(info: Dictionary) -> String:
	return "v%s · %s" % [info.get("version", "?"), str(info.get("commit", "dev")).left(8)]
