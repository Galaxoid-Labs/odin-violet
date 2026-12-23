package permissions
import v ".."
import "core:strings"
Capability :: v.Capability
Consent :: v.Consent
Capabilities :: bit_set[Capability;u16]
request :: v.consent
names :: [Capability]string {
	.Net          = "net",
	.Audio_Out    = "audio-out",
	.Mic          = "mic",
	.Camera       = "camera",
	.Bluetooth    = "bluetooth",
	.LLM          = "llm",
	.Location     = "location",
	.Jit          = "jit",
	.Install_Apps = "install-apps",
}
Issue :: enum {
	None,
	Unknown,
	Privileged,
	Duplicate,
	Missing,
	Invalid_Line,
}
Report :: struct {
	declared, missing: Capabilities,
	issue:             Issue,
	line:              int,
	why:               string,
}
validate :: proc(manifest: string, required: Capabilities = {}) -> (r: Report) {
	rest := manifest
	line := 0
	for len(rest) > 0 {
		line += 1
		text := strings.trim_space(strings.split_iterator(&rest, "\n") or_else "")
		if mark := strings.index_byte(text, '#');
		   mark >= 0 {text = strings.trim_space(text[:mark])}
		if text == "" || text[0] == '#' {continue}
		i := strings.index_byte(text, ':')
		if i < 1 {r.issue = .Invalid_Line; r.line = line; return}
		value := strings.trim_space(text[i + 1:])
		switch strings.trim_space(text[:i]) {
		case "data", "tmp":
			r.issue = .Privileged; r.line = line; return
		case "why":
			r.why = value
		case "caps":
			for {
				if len(value) == 0 {break}
				cut := 0
				for cut < len(value) &&
				    value[cut] != ',' &&
				    value[cut] != ' ' &&
				    value[cut] != '\t' {cut += 1}
				word := value[:cut]
				value = value[min(cut + 1, len(value)):]
				if word == "" {continue}
				found := false
				for name, cap in names {
					if name == word {
						if cap in r.declared {r.issue = .Duplicate; r.line = line; return}
						r.declared += {cap}; found = true; break
					}
				}
				if !found {
					r.issue = .Unknown; r.line = line
					if word == "system" ||
					   word == "wifi-admin" ||
					   word == "biometrics" ||
					   word == "hci" {r.issue = .Privileged}
					return
				}
			}
		}
	}
	r.missing = required - r.declared
	if r.missing != {} {r.issue = .Missing}
	return
}
// Ask only for an action the user initiated. Poll Pending on a later frame.
request_declared :: proc(report: Report, cap: Capability) -> (Consent, v.Error) {
	if report.issue != .None || cap not_in report.declared {return .Denied, .EACCES}
	return request(cap)
}
