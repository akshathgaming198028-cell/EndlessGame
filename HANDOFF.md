# Heist Escape: handoff

Read this first in any new session (any account, any phone). It holds the decisions, the state of the game,
and how to build and test it. Keep it up to date when something changes. For what happened so far and the
mistakes to avoid, read `HISTORY.md` too.

## Who this is for

- The owner is not a programmer. Explain things simply, with short steps.
- They work from a phone. Give them things they can tap or read on a phone.
- They want things done properly: no guessing and no "introduce a problem, then fix it" loops.
  Measure first, change second, and check the build before saying it works.

## What the game is

- A 3D endless runner in the style of Subway Surfers, built with **Godot 4.3** for **Android** (portrait 720x1280).
- Private project, not published. Releases are built by GitHub Actions and downloaded as an APK.
- Package: `com.heist.escape`. Main scene: `res://splash.tscn` (custom loading screen), then `res://main.tscn`.

## Decisions (settled, do not reopen unless the owner asks)

- **Stay with Godot.** Unity was considered and rejected for now (rewrite cost; speed and visuals come from our
  content and settings, not the engine). Revisit only if a specific visual cannot be done in Godot.
- **Multiplayer is offline LAN**, not online. Players must be on the same Wi-Fi or hotspot. No third-party
  services, no servers to pay for or keep awake. Godot's built-in networking (ENet) plus local-network discovery.
- The **`server/` folder (online rooms server, Node.js) is no longer used.** It tested fine (13 checks) but
  was replaced by the LAN plan. Kept only as a backup. Do not deploy it.
- Hit rules (confirmed by the owner):
  - Head-on hit with an obstacle or the front of a train: run ends at once.
  - Brushing a train or obstacle in the next lane: costs one life and knocks you back. Second brush ends the run.
  - Brushing the lane edge with nothing there: costs a life, second ends the run. **Not built yet**: the lanes
    stop the player at the edge, so there is no edge to brush. Needs a visible curb or road edge first.
- Fixed debug signing key `ci/debug.keystore` (alias `androiddebugkey`, password `android`). **Never change it**
  or installed copies can no longer be updated over the top. (It is a debug key; if the repo goes public, say so.)

## How the build works

- Push to `main`: `.github/workflows/build.yml` builds the APK and puts it in Releases (keeps newest 3).
- `smoke.yml` (manual): loads the game scene and the splash, runs 60 frames, prints `SMOKE ...` lines.
  **Run it before saying a build is good.** The APK build does NOT run the game, so it reports success
  even when a script fails to parse (this happened: a broken build reported green).
- Check smoke output for `SCRIPT ERROR`, `Parse Error` or `Compile Error`. Any of these means it is broken.
- `inspect.yml` (manual): runs `ci/fbx_check.gd`, which measures the character's bones and animations.
- Manual runs from the terminal: `gh api -X POST repos/<owner>/endlessgame/actions/workflows/<file>/dispatches -f ref=main`.
  Read logs with `gh run view <id> --log`.

## Files that matter

- `main.gd` (~1,900 lines): all gameplay, UI, camera, audio, pause, settings, the character rig.
- `splash.gd` / `splash.tscn`: loading screen with a progress bar. Shows `assets/splash.png` if present.
- `project.godot`: main scene, portrait 720x1280, GL Compatibility renderer, no engine splash.
- `assets/playercriminal.fbx` + `1.png`, `4.png`, `6.png`, `8.png`: the current character (Mixamo, with skin).
- `assets/anims/*.fbx`: Running, Idle, Jump, Falling To Roll (slide), Zombie Death.
- `assets/pause_bg.jpg`: pause-screen background (the owner's artwork).
- `assets/ui/pause_home.png`, `pause_resume.png`, `pause_settings.png`: pause buttons, cut from the owner's concept screenshot.
- `assets/trains/*`, `assets/environment/*`: trains and buildings, loaded in `main.gd`.
- `assets/sky.jpg`: sky panorama, 2048x1024 (reduced from 4096 to cut memory use).
- `ci/*.gd`: test and check scripts used by the workflows.

## Current state

Working (owner has confirmed or they were checked in smoke tests):
- Character: run, idle, jump, slide, death all animate on the Mixamo character.
- Camera: follows the run with balanced up-down and side-to-side motion; deeper dip on slide; landing dip on jump.
- Death: stronger shake, lasts about the same as before; the body falls where it was hit (no forward jump).
- Pause: owner's background, title, and three buttons (Resume, Settings, Home) placed as on the concept.
- Settings: volume slider with Reset and Back, saved to `user://settings.cfg`.
- Loading screen with a progress bar, and back is ignored while loading.
- Lives system with side-brush and head-on rules; red edge glow on hit.
- Swipe controls, jump, slide, countdown only after resume from pause.

Not yet verified on a phone:
- Train hit rules (after the last fix).
- The app closing when back or swipe is used during a run. The loading-screen part is fixed; the cause in a run
  is not confirmed. Ask the owner the exact moment it happens, and check the Android log if needed.
- Frame rate on long runs.

Not built yet (in rough order):
1. **LAN multiplayer, phase 1: DONE in code, passes CI, NOT yet tested on phones.**
   `net.gd` (autoload `Net`: host, find rooms by broadcast, join by code or address, roster sync, host start) and
   `lobby.gd` (screens: MULTIPLAYER button in the menu, HOST ROOM shows the code and players, JOIN ROOM lists rooms
   on the Wi-Fi and has a code box, START and LEAVE). `ci/net_test.gd` + workflow `net.yml` (manual) runs two game
   copies on one machine: join by address and join by code both pass.
   **To check on phones:** two phones on one hotspot, one hosts, the other joins by the list and by code.
   Also confirm the Android build's manifest includes the internet permission (Godot 4 is expected to include it
   by default; the export file does not set it).
2. LAN multiplayer, phase 2: shared racing (positions passed through the host's phone).
3. LAN multiplayer, phase 3: gun power-ups; last runner standing wins.
4. Lane-edge hit rule (needs a visible curb or road edge first).
5. Ramps to climb trains, pits to jump, turns with swipe and camera tilt.
6. Slide wake-up timing: the owner said the slide starts slowly and ends abruptly. Ask which part is slow
   before changing it.
7. Start screen polish.

## Player model (coming from the owner)

- The owner is making a new player model in another chat. When it arrives, drop it in as
  `assets/playercriminal.fbx` (and its textures) and run `inspect.yml` before claiming the animations work.
  The current animation tuning was made for the Mixamo character, so a new model may need the rig checks again.

## Multiplayer plan details (for phase 1)

- Use Godot's `ENetMultiplayerPeer` for the connection. The host is the server; players are clients.
- Discovery: the host sends a small UDP broadcast on a fixed port every second with its room code and name.
  Phones listen and list rooms. Typing the code also works (match against the broadcasts).
- Host is authoritative for the room state (player list, start). Positions are sent to the host and relayed.
- Test it without two phones: run two copies of the game headless on the same computer, connected over
  `127.0.0.1`, in a smoke-style script. Put that in CI before calling phase 1 done.
- On newer Android versions, local-network access may need a permission prompt. Check this on a real phone.

## Working notes (lessons from this project)

- Edits: use exact-match Python edits with assertions (`count == 1`), so a missed match stops instead of
  silently changing the wrong place. Check indentation of tabs carefully (GDScript needs tabs).
- Always run smoke after a change, and read the output, not just the status.
- Do not change more than the owner asked for. Ask when a choice is theirs (for example the slide timing).
- Commit with the co-author lines used so far; push to `origin main`.
