package main
import ui "../../adapters/studio"
import v "../../violet"
import app "../../violet/app"
import prefs "../../violet/preferences"

Settings :: struct {
	spanish, compact, alerts: bool,
}
KEY :: APP_ID + ".prefs"
settings: Settings
buttons: [4]v.Button
message: string
translations := [?]ui.Translation {
	{"es", "Appearance", "Apariencia", ""},
	{"es", "Compact rows", "Filas compactas", ""},
	{"es", "Feedback", "Respuesta", ""},
	{"es", "Touch feedback", "Vibración", ""},
	{"es", "Reset settings", "Restablecer", ""},
	{"es", "Saved", "Guardado", ""},
	{"es", "Storage error", "Error de almacenamiento", ""},
}
tr :: proc(key: string) -> string {
	return ui.translate({entries = translations[:], locale = settings.spanish ? "es" : "en"}, key)
}
main :: proc() {
	cfg, _, err := prefs.load(KEY, Settings{})
	if err == .NONE {settings = cfg} else {message = "Storage error"}
	buttons[0].bounds = ui.rect(12, 112, 336, 48)
	buttons[3].bounds = ui.rect(12, 548, 336, 58)
	app.run({mode = .On_Demand, event = input, draw = draw})
}
input :: proc(a: ^app.App, e: v.Event) {
	for &b, i in buttons {
		if !v.button_event(&b, e) {continue}
		next := settings
		switch i {
		case 0:
			next.spanish = e.x >= 360
		case 1:
			next.compact = !next.compact
		case 2:
			next.alerts = !next.alerts
		case 3:
			next = {}
		}
		if prefs.save(KEY, next) != .NONE {message = "Storage error"; return}
		settings = next; message = "Saved"
		if settings.alerts {v.haptic(.Tick)}
	}
}
option :: proc(c: v.Canvas, i: int, y: f32, group, label: string, on: bool) {
	ui.group_label(c, tr(group), 12, y, 336)
	rows := [1]ui.Row {
		{label = tr(label), trail = .Switch, progress = on ? 1 : 0, small = settings.compact},
	}
	h := ui.list(c, 12, y + 40, 336, rows[:], buttons[i].held ? 0 : -1)
	buttons[i].bounds = ui.rect(12, y + 40, 336, h)
}
draw :: proc(a: ^app.App) {
	c := a.display.canvas
	ui.ground(c); ui.title(c, APP_TITLE, false)
	ui.segmented(c, 12, 112, 336, {"English", "Español"}, settings.spanish ? 1 : 0)
	option(c, 1, 196, "Appearance", "Compact rows", settings.compact)
	option(c, 2, 356, "Feedback", "Touch feedback", settings.alerts)
	ui.action_key(c, 12, 548, 336, 58, tr("Reset settings"), "", .Key, buttons[3].held)
	ui.note(c, tr(message), 22, 630, 316)
	ui.home_indicator(c)
}
