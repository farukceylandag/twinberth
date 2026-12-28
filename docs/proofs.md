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
| Can the app's file system exclusions be removed, so data stays in the package? | **open** | |
| Is the hidden Start entry plus our shortcut correct, with icon and name? | **open** | |
| Two extra instances side by side; a second PC; Windows Home | **open** | |
| Claude in Chrome and resuming a shared chat from an instance | **open** | |
| Does an adopted instance still start after a rebuild? | **open** | one PC: after a color change Windows refused to activate it (`0x80070057`); Repair did not help. A newly created instance on the same PC starts |
