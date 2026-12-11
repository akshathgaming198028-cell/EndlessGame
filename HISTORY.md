# Heist Escape: project history, what worked, what didn't, lessons

Companion to `HANDOFF.md` (which says where things stand now). This file says how we got here and what to avoid.
66 commits so far. Commits are the record; this file lists the turning points.

## Timeline

1. **Start:** base project from a MIT-licensed runner, then a switch to our own code and controls
   (Kenney CC0 models, Godot 4.3, GitHub Actions builds the APK).
2. **Builds:** fixed the export settings (ETC2/ASTC texture compression), cut the APK from 47 MB to about 31 MB
   by removing unused models, fixed a signing key so updates install over the top.
3. **Character:** the longest fight in the project. Many attempts to make the rig stand up and animate:
   a re-export, retargeting by global and local rest poses, removing hip rotations, upright corrections, spine
   overrides. The character lay down, floated, or bent. **Fix that worked:** use Mixamo's own character file with
   its own animations, copy the animations plainly, drop only the hip position track, and lower the model onto the road.
4. **Controls and pause:** tap-to-start replaced by Play and Retry buttons. Pause and buttons switched to
   position-based taps, because Godot's built-in button presses didn't fire reliably on touch.
5. **Grey screen:** a script used a variable before it was created. The game would not load. Found by the
   start-up test, not the build.
6. **Camera, jump, slide, death:** several rounds of tuning, mostly by eye, with the owner's feedback.
7. **Pause and settings:** Resume, Settings, Home with the owner's background; volume slider with reset;
   custom loading screen replacing the engine splash.
8. **Lives and hits:** head-on ends the run; side brush costs a life; second ends it. Red edge glow on hit.
9. **Rooms server (online):** built and tested locally (13 checks), then dropped in favour of offline LAN play.
10. **Decisions:** stay with Godot (Unity rejected for now); multiplayer offline over LAN; handoff documents
    written into the repo so any session can continue.

## What worked

- Measuring in CI before changing the rig (bone angles, foot heights per animation). It stopped guessing.
- The start-up test (`ci/smoke.gd`). It caught the grey-screen bug and a broken pause build.
- Position-based touch detection for buttons. Reliable on phones.
- Using the owner's own assets directly (pause background, cut-out buttons from the concept screenshot).
- Fixed signing key: updates install over old builds.
- Testing the server locally with a real run of its code before deploying it.
- Checking hosting options with current documentation before choosing (Render, Vercel, Nakama). It ruled out
  paths that would have failed later.

## What didn't work, and the mistakes

Each one is a lesson. The rule for next time is in bold.

1. **Repeated rig guesses.** Six different fixes were tried on one rig without measuring between them.
   Lesson: **measure first, change one thing, measure again.** Never stack a second fix on an unmeasured first one.
2. **A broken build reported as successful.** The APK build doesn't run the game, so a script that fails to
   parse still produced a green build. This happened twice: the grey screen, and the pause buttons after a
   type change (`Button` vs `TextureRect`). Lesson: **always run the start-up test and read its output, and
   search it for `SCRIPT ERROR`, `Parse Error` and `Compile Error`, before saying a build works.**
3. **A "fix" that changed things nobody asked for.** The "thrown clear" change moved the body forward on death.
   The owner had said the earlier version was stable. Lesson: **when the owner says something was stable,
   compare against that commit (`git diff <commit> -- main.gd`) and revert only what changed.**
4. **Overshooting values.** Death shake was made far too strong, then too long; run sway went from too small to
   too big, twice. Lesson: **change one number at a time, by a small step, and match the owner's words exactly**
   ("balanced, 0.1% more than up and down" meant equal amplitudes, not a new feel).
5. **Claims before testing on a phone.** "Train spare then crash is fixed" was said without a phone test.
   Lesson: **say "fixed in code, not yet tested on a phone" until the owner confirms.**
6. **Not using the reference the owner gave.** The first pause screen was drawn in code instead of using the
   owner's screenshot. The owner had to correct it. Lesson: **when the owner gives a picture, use its real
   pieces (crop, resize, reuse) before drawing anything.**
7. **Stale or wrong-indent patches.** Edits failed on a grep-based anchor and on tab counts. They were caught
   by assertions and redone. Lesson: **use exact-match edits with a count check (`count == 1`), and keep GDScript
   indentation as tabs.**
8. **Testing against the wrong scene.** The start-up test loaded the game scene but not the splash, so a
   splash error would have been missed. Lesson: **the test must start every scene the game can open first.**
9. **Wrong output folder.** Test images were first saved to `/tmp` instead of the scratchpad. Lesson: **follow
   the environment's scratchpad rule for temporary files.**
10. **Environment limits found late.** The package install (`npm install`) was blocked; the server was tested
    with a copy of `ws` from elsewhere on the machine. Lesson: **check what the sandbox can install and reach
    before planning around it.**
11. **Possible causes given as fact.** The "app closes when back is pressed" fix (splash ignoring back) is real,
    but the owner's report may have a different cause. Lesson: **say what was fixed and what was only a guess,
    and ask for the exact moment it happens.**
12. **Godot isn't installed in the sandbox.** Networking and game code can't be run locally; each check is a
    GitHub Actions run (about 2 minutes). Lesson: **plan multi-step changes so each step can be checked in one run.**

## Owner feedback, in short

- Wants simple explanations, short steps, and things they can do on a phone.
- Is frustrated by "introduce a problem, then give a fix". Wants things measured and checked before they're called done.
- Prefers a few real changes that work over many half-changes.
- Likes things that are stable and free, and dislikes anything that might break later.

## Open questions for the owner

- The exact moment the app closes during a run (in-game back, swipe, or on return from another app).
- Which part of the slide is slow (the start, or the end).
- Whether the lane-edge rule should wait until a curb or road edge is added.
