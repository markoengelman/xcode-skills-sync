# Terminal demo of xcode-skills: install from a clean state, first export,
# then an Xcode update that triggers a re-export.
#
# Record:   vhs demo/demo.tape          (from the repo root)
# Needs:    vhs, claude (logged in), /Applications/Xcode-27.0.0.app and
#           /Applications/Xcode-27.2.0.app, a demo project at ~/Developer/MyApp
#           that Claude Code already trusts, and the plugin NOT installed
#           (no xcode-skills-sync marketplace, no ~/.claude/plugins/data/xcode-skills-*).
#
# The Xcode switch is simulated with DEVELOPER_DIR (which xcode-select -p and
# xcrun honor), so no sudo is needed mid-recording.
#
# 1200px wide at font size 22 (~88 columns) so the text stays readable when
# scaled into a ~768px blog column. Use the .webm/.mp4 on the web, the .gif in
# the README.

Output demo/xcode-skills.gif
Output demo/xcode-skills.mp4
Output demo/xcode-skills.webm

Require claude
Require xcodebuild

Set Shell zsh
Set FontSize 22
Set Width 1200
Set Height 760
Set Padding 24
Set Framerate 24
Set Theme "Catppuccin Mocha"
Set WindowBar Colorful
Set TypingSpeed 40ms

# --- setup (not recorded) ---------------------------------------------------
Hide
# Drop variables inherited when vhs is started from inside Claude Code; they
# make the recorded sessions behave like child sessions.
Type "unset AI_AGENT ${(k)parameters[(I)CLAUDE*]}; setopt interactivecomments; cd ~/Developer/MyApp; export DEVELOPER_DIR=/Applications/Xcode-27.0.0.app/Contents/Developer; clear"
Enter
Sleep 1s
Show

# --- 1. clean install with Xcode 27.0 ---------------------------------------
Type "# An Apple project with Xcode 27.0 selected"
Enter
Type "xcodebuild -version"
Enter
Sleep 2s

Type "claude plugin marketplace add markoengelman/xcode-skills-sync"
Enter
Wait+Screen@90s /Added marketplace/
Sleep 1s

Type "claude plugin install xcode-skills@xcode-skills-sync --scope local"
Enter
Wait+Screen@60s /Installed plugin/
Sleep 2s

# --- 2. first session: the SessionStart hook exports the skills -------------
Type "claude"
Enter
Wait+Screen@60s /Exported \d+ Xcode skills/
Sleep 3s

# The exported skills are available right away, scoped to this project
Type "/skills"
Sleep 800ms
Enter
Wait+Screen@15s /to search/
Sleep 1s
Type@120ms "xcode"
Sleep 5s
# Escape clears the search, then leaves search mode, then closes the dialog;
# wait until the normal prompt footer is back before typing anything else.
Escape
Sleep 1s
Escape
Wait+Screen@10s /Space to change/
Sleep 500ms
Escape
Wait+Screen@10s /shift\+tab to cycle/
Sleep 800ms
Type "/exit"
Enter
Sleep 2s

# --- 3. Xcode gets updated --------------------------------------------------
Hide
Type "export DEVELOPER_DIR=/Applications/Xcode-27.2.0.app/Contents/Developer; clear"
Enter
Sleep 1s
Show

Type "# Later: Xcode is updated to 27.2"
Enter
Type "xcodebuild -version"
Enter
Sleep 2s

# --- 4. next session re-exports from the new Xcode --------------------------
Type "claude"
Enter
Wait+Screen@60s /Re-exported \d+ Xcode skills/
Sleep 3s

Type "/xcode-skills:xcode-skills status"
Sleep 800ms
Enter
Wait+Screen@120s /done \d{1,2}:\d{2}/
# End on the status output so the loop's last frame is the payoff
Sleep 7s
