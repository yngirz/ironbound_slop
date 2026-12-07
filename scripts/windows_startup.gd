extends RefCounted

const KEY := "HKCU:\\Software\\Microsoft\\Windows\\CurrentVersion\\Run"
const VALUE := "IRONBOUND IV"
const SHORTCUT := "IRONBOUND.lnk"

static func powershell(script: String) -> int:
	return OS.execute("powershell.exe",["-NoProfile","-NonInteractive","-EncodedCommand",
		Marshalls.raw_to_base64(script.to_utf16_buffer())],[],true)

static func quoted(value: String) -> String:
	return "'"+value.replace("'","''")+"'"

static func setup(key: String, directory: String) -> String:
	var folder := "[Environment]::GetFolderPath([Environment+SpecialFolder]::Startup,[Environment+SpecialFolderOption]::DoNotVerify)" if directory.is_empty() else quoted(directory.replace("/","\\"))
	# Reading the entire key tolerates an already-migrated installation with no legacy value.
	return "$ErrorActionPreference='Stop'; $startup="+folder+"; if (-not $startup) { exit 1 }; $link=Join-Path $startup "+quoted(SHORTCUT)+"; $entries=Get-ItemProperty -LiteralPath "+quoted(key)+" -ErrorAction SilentlyContinue; $old=$entries."+quoted(VALUE)+"; "

static func remove_legacy(key: String) -> String:
	return "if ($old) { Remove-ItemProperty -LiteralPath "+quoted(key)+" -Name "+quoted(VALUE)+" }; "

static func shortcut_for(executable: String) -> String:
	return "$target="+quoted(executable.replace("/","\\"))+"; if (-not (Test-Path -LiteralPath $target -PathType Leaf)) { exit 1 }; $target=(Get-Item -LiteralPath $target).FullName; if (-not (Test-Path -LiteralPath $startup -PathType Container)) { New-Item -Path $startup -ItemType Directory -Force | Out-Null }; $shell=New-Object -ComObject WScript.Shell; $shortcut=$shell.CreateShortcut($link); $shortcut.TargetPath=$target; $shortcut.WorkingDirectory=Split-Path -LiteralPath $target; $shortcut.Description='IRONBOUND'; $shortcut.Save(); if ($shell.CreateShortcut($link).TargetPath -ine $target) { exit 1 }; "

static func restore(executable: String, key := KEY, directory := "") -> bool:
	return powershell(setup(key,directory)+
		"if (Test-Path -LiteralPath $link) { $shell=New-Object -ComObject WScript.Shell; $existing=$shell.CreateShortcut($link); if ($existing.TargetPath -and (Test-Path -LiteralPath $existing.TargetPath -PathType Leaf)) { "+
		remove_legacy(key)+"exit 0 } } elseif (-not $old) { exit 1 }; "+
		shortcut_for(executable)+remove_legacy(key)+"exit 0") == 0

static func update(active: bool, executable: String, key := KEY, directory := "") -> bool:
	var action := shortcut_for(executable) if active else "if (Test-Path -LiteralPath $link) { Remove-Item -LiteralPath $link }; "
	return powershell(setup(key,directory)+action+remove_legacy(key)+"exit 0") == 0
