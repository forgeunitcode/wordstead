extends RefCounted

const PASS_ARG := "--vapor-session="
## Browser games: the Vapor launcher opens the game's address with "#vapor-session=<pass>".
const PASS_HASH := "vapor-session="
const PASS_STORE := "vapor.session"


static func launch_pass() -> String:
	for arg in OS.get_cmdline_user_args() + OS.get_cmdline_args():
		if arg.begins_with(PASS_ARG):
			return arg.substr(PASS_ARG.length()).strip_edges()
	if OS.has_feature("web"):
		return _web_pass()
	if OS.is_debug_build():
		return str(ProjectSettings.get_setting("vapor/dev_pass", "")).strip_edges()
	return ""


## In a browser the pass comes after "#" in the address. It's taken out of the address
## straight away (so it isn't shown or shared), and kept for this window only, so a reload
## in the same launcher window still counts. Opened any other way (a phone's home screen,
## a plain browser tab), there's no pass and the add-on stays silent.
static func _web_pass() -> String:
	var hash := str(JavaScriptBridge.eval("window.location.hash", true))
	var at := hash.find(PASS_HASH)
	if at >= 0:
		var found := hash.substr(at + PASS_HASH.length()).split("&")[0].strip_edges()
		if _plain(found):
			JavaScriptBridge.eval("try { sessionStorage.setItem('%s', '%s'); } catch (e) {}" % [PASS_STORE, found], true)
			JavaScriptBridge.eval("history.replaceState(null, '', location.pathname + location.search)", true)
			return found
	var kept = JavaScriptBridge.eval("(function () { try { return sessionStorage.getItem('%s') || ''; } catch (e) { return ''; } })()" % PASS_STORE, true)
	return str(kept) if kept != null and _plain(str(kept)) else ""


## Passes are letters, numbers, "-" and "_" only, so nothing else is ever put into JavaScript.
static func _plain(s: String) -> bool:
	if s.is_empty() or s.length() > 200:
		return false
	for c in s:
		if not (c in "-_" or (c >= "a" and c <= "z") or (c >= "A" and c <= "Z") or (c >= "0" and c <= "9")):
			return false
	return true


## A browser game sends its events to the address it was served from (play.drawnanddriven.org
## answers the same API), so the browser never has to talk to a second address.
static func web_api_url() -> String:
	if not OS.has_feature("web"):
		return ""
	var origin = JavaScriptBridge.eval("window.location.origin", true)
	return str(origin) if origin != null else ""
