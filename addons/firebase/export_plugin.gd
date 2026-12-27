@tool
extends EditorPlugin
## Firebase Analytics for Android exports that use the Gradle build: adds the bridge
## (bin/firebase-godot.aar), the SDK from Google Maven and the game's Firebase config as Android
## string resources. With firebase/android/app_id empty nothing is added and the game has no
## GodotFirebase singleton (analytics off).

const SDK := "com.google.firebase:firebase-analytics:24.0.0"
## Project setting (under firebase/android/) -> Android string resource read by Firebase.
const KEYS := {
	"app_id": "google_app_id",
	"api_key": "google_api_key",
	"sender_id": "gcm_defaultSenderId",
	"project_id": "project_id",
}
## firebase/android/ad_id (default true): false keeps the advertising ID out of Analytics
## (google_analytics_adid_collection_enabled=false), for a game whose privacy policy promises that.
const AD_ID := "firebase/android/ad_id"
## Its own file: the Play Games Services plugin rewrites values/strings.xml on every export.
const VALUES := "res://android/build/res/values/godot_firebase.xml"

var _export: AndroidExport


func _enter_tree() -> void:
	for k in KEYS:
		var name: String = "firebase/android/" + k
		if not ProjectSettings.has_setting(name):
			ProjectSettings.set_setting(name, "")
		ProjectSettings.set_initial_value(name, "")
		ProjectSettings.add_property_info({"name": name, "type": TYPE_STRING})
	if not ProjectSettings.has_setting(AD_ID):
		ProjectSettings.set_setting(AD_ID, true)
	ProjectSettings.set_initial_value(AD_ID, true)
	ProjectSettings.add_property_info({"name": AD_ID, "type": TYPE_BOOL})
	_export = AndroidExport.new()
	add_export_plugin(_export)


func _exit_tree() -> void:
	remove_export_plugin(_export)
	_export = null


class AndroidExport extends EditorExportPlugin:
	func configured() -> bool:
		return str(ProjectSettings.get_setting("firebase/android/app_id", "")).strip_edges() != ""

	func _get_name() -> String:
		return "GodotFirebase"

	func _supports_platform(platform: EditorExportPlatform) -> bool:
		return platform is EditorExportPlatformAndroid

	func _export_begin(features: PackedStringArray, _is_debug: bool, _path: String, _flags: int) -> void:
		if not "android" in features or not DirAccess.dir_exists_absolute(VALUES.get_base_dir()):
			return
		var xml := "<?xml version=\"1.0\" encoding=\"utf-8\"?>\n<resources>\n"
		if configured():
			for k in KEYS:
				var v := str(ProjectSettings.get_setting("firebase/android/" + k, "")).strip_edges()
				if v != "":
					xml += "    <string name=\"%s\" translatable=\"false\">%s</string>\n" % [KEYS[k], v.xml_escape()]
		xml += "</resources>\n"
		var f := FileAccess.open(VALUES, FileAccess.WRITE)
		if f == null:
			push_error("GodotFirebase: cannot write %s" % VALUES)
			return
		f.store_string(xml)
		f.close()
		print("GodotFirebase: %s" % ("config written to " + VALUES if configured() else "no app_id, analytics left out"))

	func _get_android_libraries(_platform: EditorExportPlatform, _debug: bool) -> PackedStringArray:
		return PackedStringArray(["firebase/bin/firebase-godot.aar"]) if configured() else PackedStringArray()

	func _get_android_manifest_application_element_contents(_platform: EditorExportPlatform, _debug: bool) -> String:
		if configured() and not bool(ProjectSettings.get_setting(AD_ID, true)):
			return "<meta-data android:name=\"google_analytics_adid_collection_enabled\" android:value=\"false\" />"
		return ""

	func _get_android_dependencies(_platform: EditorExportPlatform, _debug: bool) -> PackedStringArray:
		return PackedStringArray([SDK]) if configured() else PackedStringArray()
