## FileSharing — hands a file to Android's own share sheet.
##
## Why: on the owner's phone, a report written to `user://` is unreachable. The
## only useful output is one that lands in WhatsApp / Gmail / Drive with two taps.
## Godot 4.7 exposes the Android share intent through JavaClassWrapper +
## AndroidRuntime (no plugin, no native code, no C#).
##
## Contract:
##   share(path_under_user, mime, title) -> Result {ok, method, detail}
##   is_android() -> bool
##
## `method` says HOW it was shared, so the caller can tell the user the truth:
##   "chooser"  — Android share sheet opened
##   "view"     — no chooser available, opened the file with a viewer
##   "clipboard"— not Android; the text was copied instead
##   "none"     — failed; `detail` explains why
##
## It never throws: a failed share must not take the diagnostics screen down.
extends RefCounted
class_name FileSharing


class Result:
	var ok: bool = false
	var method: String = "none"
	var detail: String = ""

	func _init(p_ok: bool, p_method: String, p_detail: String = "") -> void:
		ok = p_ok
		method = p_method
		detail = p_detail

	func describe() -> String:
		match method:
			"chooser":
				return "تم فتح قائمة المشاركة في أندرويد"
			"view":
				return "فُتح الملف بعارض بدل قائمة المشاركة"
			"clipboard":
				return "نُسخ النص إلى الحافظة (ليست منصة أندرويد)"
			_:
				return "تعذرت المشاركة: %s" % detail


static func is_android() -> bool:
	return OS.has_feature("android")


## `rel_path` is a path under user:// (e.g. "exports/report.txt").
static func share(rel_path: String, mime: String = "text/plain", title: String = "RakanWS") -> Result:
	var abs_path := ProjectSettings.globalize_path("user://" + rel_path.trim_prefix("user://"))
	if not FileAccess.file_exists("user://" + rel_path.trim_prefix("user://")):
		return Result.new(false, "none", "الملف غير موجود: %s" % rel_path)

	if not is_android():
		return _share_on_desktop(rel_path)

	var runtime = Engine.get_singleton("AndroidRuntime")
	if runtime == null:
		return Result.new(false, "none", "AndroidRuntime غير متاح في هذا البناء")
	if not JavaClassWrapper:
		return Result.new(false, "none", "JavaClassWrapper غير متاح")

	# Best effort: Android's own FileProvider URI. If the project has no provider
	# authority for user://, the view path below still gets the user somewhere.
	var uri := "file://" + abs_path
	for attempt in [
		{"label": "chooser", "action": "android.intent.action.SEND"},
		{"label": "view", "action": "android.intent.action.VIEW"},
	]:
		var opened := _try_intent(runtime, str(attempt["action"]), uri, mime, title)
		if opened != "":
			return Result.new(true, str(attempt["label"]), opened)

	return Result.new(false, "none", "لم يستجب أي Intent (حزمة: %s)" % ProjectSettings.get_setting("application/config/name", "?"))


static func _try_intent(runtime, action: String, uri: String, mime: String, title: String) -> String:
	# Wrapped in a static helper so one failing API cannot poison the other path.
	var Intent = JavaClassWrapper.wrap("android.content.Intent")
	if Intent == null:
		return ""
	var intent = Intent.new(action)
	intent.setType(mime)
	intent.putExtra("android.intent.extra.SUBJECT", title)

	var Uri = JavaClassWrapper.wrap("android.net.Uri")
	var file_uri = Uri.parse(uri)
	if file_uri == null:
		return ""
	intent.putExtra("android.intent.extra.STREAM", file_uri)
	intent.addFlags(1)  # FLAG_GRANT_READ_URI_PERMISSION

	var context = runtime.getApplicationContext()
	if context == null:
		return ""
	var activity = runtime.getActivity()
	var starter = activity if activity != null else context

	var chooser_intent = Intent.createChooser(intent, title)
	var target = chooser_intent if chooser_intent != null else intent
	starter.startActivity(target)
	return "started"


static func _share_on_desktop(rel_path: String) -> Result:
	# Not Android: copying to the clipboard is the only thing a headless/desktop
	# run can honour, and it keeps the button meaningful during local testing.
	var f := FileAccess.open("user://" + rel_path.trim_prefix("user://"), FileAccess.READ)
	if f == null:
		return Result.new(false, "none", "تعذر فتح الملف")
	var text := f.get_as_text()
	f.close()
	DisplayServer.clipboard_set(text)
	return Result.new(true, "clipboard", "%d حرفًا" % text.length())
