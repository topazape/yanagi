-- GUI counterpart to scripts/uninstall-ime.sh, embedded in Yanagi.app.
-- Removes the app and its input source entry. macOS prompts for admin
-- authorization when removing a system-wide installation.
-- A blank Input Sources row may persist until restart.

set systemApp to "/Library/Input Methods/Yanagi.app"
set userApp to (POSIX path of (path to home folder)) & "Library/Input Methods/Yanagi.app"

set systemAppExists to (do shell script "test -d " & quoted form of systemApp & " && echo yes || echo no") is "yes"
set userAppExists to (do shell script "test -d " & quoted form of userApp & " && echo yes || echo no") is "yes"

if not systemAppExists and not userAppExists then
	display dialog "Yanagi.app could not be found. It may already have been uninstalled." buttons {"OK"} default button "OK" with icon note
	return
end if

set userChoice to button returned of (display dialog "Uninstall Yanagi?" buttons {"Cancel", "Uninstall"} default button "Uninstall" cancel button "Cancel" with icon caution)

if userChoice is "Uninstall" then
	do shell script "pkill -f '/Yanagi[.]app/Contents/MacOS/Yanagi([[:space:]]|$)' >/dev/null 2>&1; exit 0"
	if systemAppExists then
		do shell script "rm -rf " & quoted form of systemApp with administrator privileges
	end if

	if userAppExists then
		do shell script "rm -rf " & quoted form of userApp
	end if

	-- Best-effort: try to clear the stale Input Sources entry
	-- immediately, now that the backing bundle is gone. Ignore
	-- failures — the manual "select it, click −" fallback mentioned
	-- below still works either way.
	set helperPath to (POSIX path of (path to me)) & "Contents/Resources/yanagi-tis-disable"
	do shell script quoted form of helperPath & " >/dev/null 2>&1; exit 0"

	-- Reset the one-shot "log out and back in" prompt (FirstRunPrompt.swift,
	-- app/Sources/Yanagi/) so a later reinstall shows it again instead of
	-- staying permanently silent — its UserDefaults flag lives in
	-- ~/Library/Preferences/, which removing the app bundle above doesn't
	-- touch (#32 follow-up).
	do shell script "defaults delete com.dojou-dev.inputmethod.yanagi FirstRunLogoutPromptShown >/dev/null 2>&1; exit 0"

	set restartChoice to button returned of (display dialog "Yanagi has been uninstalled." & return & return & "A blank entry may remain in the Japanese input source list until the next restart. You can restart later." buttons {"Later", "Restart Now"} default button "Later" with icon note)

	-- Remove the copy deployed to Applications after uninstalling Yanagi.
	do shell script "rm -rf " & quoted form of (POSIX path of (path to me))

	if restartChoice is "Restart Now" then
		tell application "System Events" to restart
	end if
end if
