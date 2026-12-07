-- ─────────────────────────────────────────────
--   Actor’s Helper Installer
--
--   Click  ▶ Run  in the toolbar above to install.
--
--   Actor’s Helper is copied into your Applications
--   folder and opened. Run this again any time to
--   update to the version inside this installer.
-- ─────────────────────────────────────────────

-- The app ships inside this script bundle. Copying it with the shell and
-- clearing the quarantine flag lets it open without Gatekeeper's
-- "unidentified developer" block (the app isn't notarized yet).
set appName to "Actor’s Helper.app"
set source to findApp(appName)
if source is "" then set source to downloadApp(appName)
if source is "" then
	display alert "Actor’s Helper couldn’t be found" message "Check your internet connection and click ▶ Run again. If it still fails, download the installer again from github.com/sizzlereal/ActorsHelper-Mac." as critical
	return
end if

-- A running copy can't be replaced. The actor quits it themselves, so
-- unsaved scripts get their usual save prompt and no Automation
-- permission is needed. Checked with pgrep: an `application id` reference
-- makes Script Editor look the app up when it opens this script, which
-- fails with a syntax error on Macs where it isn't installed yet. Only
-- the copy in Applications counts: other processes share the name (the
-- iPhone simulator's, a build run from Xcode).
set target to "/Applications/" & appName
if (do shell script "pgrep -fq " & quoted form of (target & "/Contents/MacOS/") & " && echo yes || echo no") is "yes" then
	display alert "Please quit Actor’s Helper first" message "Choose Actor’s Helper › Quit Actor’s Helper, then click ▶ Run here again."
	return
end if

set install to "rm -rf " & quoted form of target & " && ditto " & quoted form of source & " " & quoted form of target & " && xattr -dr com.apple.quarantine " & quoted form of target
try
	-- Admin accounts can write to Applications without a password;
	-- other accounts are asked for an administrator's.
	if (do shell script "test -w /Applications && echo yes || echo no") is "yes" then
		do shell script install
	else
		do shell script install with administrator privileges
	end if
on error errText number code
	if code is -128 then return -- Cancelled at the password prompt.
	display alert "Actor’s Helper couldn’t be installed" message errText as critical
	return
end try

do shell script "open " & quoted form of target
display notification "You’ll find it in your Applications folder." with title "Actor’s Helper is installed"

-- The app inside this bundle. `path to me` normally names the bundle, but
-- on some newer macOS versions it doesn't when Script Editor runs a
-- downloaded script, so the open document's own path is tried too.
on findApp(appName)
	set bundles to {}
	try
		set end of bundles to POSIX path of (path to me)
	end try
	try
		tell application "Script Editor" to set end of bundles to (path of front document)
	end try
	repeat with bundle in bundles
		set bundlePath to bundle as text
		if bundlePath does not end with "/" then set bundlePath to bundlePath & "/"
		set appPath to bundlePath & "Contents/Resources/" & appName
		if (do shell script "test -d " & quoted form of appPath & " && echo yes || echo no") is "yes" then return appPath
	end repeat
	return ""
end findApp

-- Last resort: fetch the newest installer (pre-releases included) from the
-- GitHub releases and take the app out of it. curl adds no quarantine flag.
on downloadApp(appName)
	set releases to "https://api.github.com/repos/sizzlereal/ActorsHelper-Mac/releases"
	try
		set workDir to do shell script "mktemp -d"
		do shell script "cd " & quoted form of workDir & " && url=$(curl -fsSL " & releases & " | grep -o 'https://[^\"]*/Actors-Helper-Installer.zip' | head -1) && curl -fsSL -o installer.zip \"$url\" && ditto -x -k installer.zip ."
		return do shell script "find " & quoted form of workDir & " -maxdepth 4 -type d -name " & quoted form of appName & " | head -1"
	on error
		return ""
	end try
end downloadApp
