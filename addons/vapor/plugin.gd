@tool
extends EditorPlugin

## Turning the plugin on adds the Vapor autoload and its three project settings.

const AUTOLOAD_NAME := "Vapor"
const SETTINGS := {
	"vapor/game_id": "",
	"vapor/api_url": "http://127.0.0.1:8787",
	"vapor/dev_pass": "",
}


func _enable_plugin() -> void:
	add_autoload_singleton(AUTOLOAD_NAME, "res://addons/vapor/vapor.gd")
	for key in SETTINGS:
		if not ProjectSettings.has_setting(key):
			ProjectSettings.set_setting(key, SETTINGS[key])
	ProjectSettings.save()
	if str(ProjectSettings.get_setting("application/config/version", "")) == "":
		push_warning("Vapor: set Project Settings > Application > Config > Version (for example 1.0.0). Vapor sends nothing without it.")


func _disable_plugin() -> void:
	remove_autoload_singleton(AUTOLOAD_NAME)
