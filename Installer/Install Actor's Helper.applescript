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
set source to POSIX path of (path to me) & "Contents/Resources/" & appName
try
	do shell script "test -d " & quoted form of source
on error
	display alert "This installer is incomplete" message "Download Actor’s Helper again and run the new installer." as critical
	return
end try

-- A running copy can't be replaced. The actor quits it themselves, so
-- unsaved scripts get their usual save prompt and no Automation
-- permission is needed. Checked with pgrep: an `application id` reference
-- makes Script Editor look the app up when it opens this script, which
-- fails with a syntax error on Macs where it isn't installed yet.
if (do shell script "pgrep -xq ActorsHelper && echo yes || echo no") is "yes" then
	display alert "Please quit Actor’s Helper first" message "Choose Actor’s Helper › Quit Actor’s Helper, then click ▶ Run here again."
	return
end if

set target to "/Applications/" & appName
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
