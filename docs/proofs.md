# Verified on a real PC

The automated tests fake Windows packaging. This file records what has been tried for real.
No release is made while an item marked **open** can lose data or sign-in.

| Question | Result | How |
|---|---|---|
| Does an in-place update keep the instance signed in? | yes | hand-built copy, app 20.3155.1.0 to 20.3155.2.0 |
| Does the Code tab of an instance use its own config folder? | yes | desktop session wrote into the instance folder |
| Does a terminal command use its own config folder? | yes | session wrote into the instance folder |
| Does creating an instance with this engine work? | yes | app 20.3155.2.0, one PC: created, listed as healthy |
| Does repairing an existing instance keep its data? | yes | same PC: files and folder links intact afterwards |
| Does the sign-in link reach the right app? | yes | one PC, app 20.3155.2.0: a new instance signed in to a second account |
| Does changing the color in the app's Edit screen rebuild the instance? | yes | same PC, installed build: changed and changed back; icons on the taskbar and tray were not looked at |
| Do two extra instances run side by side with the main app? | yes | one PC, 0.1.1: an adopted and a created instance started from their desktop shortcuts, each with its own data folder. In 0.1.0 the second one only brought up the first |
| Does the sign-in data of an instance stay in its own package folder? | yes | same PC: each instance keeps its profile under its package's `LocalCache`. The folders the app excludes from virtualization are left as the app declares them |
| Is the hidden Start entry plus our shortcut correct, with icon and name? | yes | same PC: desktop and Start menu show only our shortcuts, with the chosen name and color |
| Does the sign-in link reach an instance that has its own data folder? | **open** | tried only with 0.1.0 |
| Does the tray show the colored mark? | **open** | the icon files are checked by a test; not seen on a taskbar |
| Does Connect Account sign in and warn about a shared account? | **open** | tested with a stand-in for Claude Code |
| Does a rename reach the shortcuts and the app? | **open** | one PC: rebuilt, listed and the desktop shortcut renamed; the renamed app was not started from it |
| Does an app start from its shortcut right after Repair? | **open** | one PC: it did not, "The process has no package identity"; the package itself could still be activated by Windows |
| Does an installed app update itself from a new release? | **open** | needs a release after 0.1.1 |
| A second PC; Windows Home | **open** | |
| Claude in Chrome and resuming a shared chat from an instance | **open** | the shared chat folder is the same one; resuming was not tried |
