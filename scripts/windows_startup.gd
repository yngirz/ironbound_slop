extends RefCounted

const KEY := "HKCU:\\Software\\Microsoft\\Windows\\CurrentVersion\\Run"
const VALUE := "IRONBOUND IV"

static func powershell(script: String) -> int:
	return OS.execute("powershell.exe",["-NoProfile","-NonInteractive","-EncodedCommand",
		Marshalls.raw_to_base64(script.to_utf16_buffer())],[],true)

static func enabled() -> bool:
	return OS.execute("reg.exe",["query",KEY.replace("HKCU:","HKCU"),"/v",VALUE],[],true) == 0

static func update(active: bool, executable: String, key := KEY) -> bool:
	var location := "'%s' -Name '%s'" % [key,VALUE]
	if active:
		var command := ('"'+executable.replace("/","\\")+'"').replace("'","''")
		return powershell("$ErrorActionPreference='Stop'; New-ItemProperty -LiteralPath "+location+" -Value '"+command+"' -PropertyType String -Force | Out-Null") == 0
	return powershell("$ErrorActionPreference='Stop'; Remove-ItemProperty -LiteralPath "+location) == 0
