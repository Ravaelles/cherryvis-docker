# UMS engine swap experiment (THIS BRANCH ONLY - parked, do not merge)

Goal: run the CherryVis browser viewer on the Ravaelles/openbw UMS-capable
engine (`support-ums-maps` tip, currently `c3ba716`) instead of upstream
`4091cad`, so single-player UMS replays (e.g. `(ERDE)LT SKILL T_*.rep`)
play in the browser.

## What this branch changes

Only the `Dockerfile` builder: it clones `Ravaelles/openbw` instead of
`OpenBW/openbw` and checks out `c3ba716`. Nothing else. The image was
NOT rebuilt on this branch.

## Pre-swap diagnosis (2026-12-01, before this branch existed)

Two independent symptoms, one harmless and one fatal:

1. `CVis path: (empty)` + `GET /get/cvis/?cvis= 404` - EXPECTED, not a bug.
   `replays/views.py` never generates `.cvis` data; it only serves a
   `<replay>.rep.cvis/` sidecar directory if one sits next to the replay.
   Bot-vs-bot games have one (BWAPI writes the trace); single-player UMS
   games do not (`!umsMode`), so the viewer shows `No CVis debug infos`.
   The 404 is just the missing optional debug overlay.
2. `Uncaught 20189400` in `test.js` - THE REAL FAILURE. The OpenBW WASM
   module throws while loading/simulating the UMS replay. The number is a
   heap address, not an error code: `build_js.sh` compiles with
   `-s DISABLE_EXCEPTION_CATCHING=1`, so the real `error()` message is lost.

## Known blockers (verified 2026-12-01, no rebuild attempted)

1. TorchCraft's `openbw_patch.diff` does NOT apply to our fork.
   `git apply --check` on `support-ums-maps` tip says:
   - FAIL: `korean.h` (constexpr/whitespace drift), `sync.h` (stack-fix drift)
   - OK: `actions.h` (the CherryVis `sync_messages` hunks), `ui/*`, rest.
   Reason: our fork is `4091cad` + 15 upstream commits (to `4b046d5`) + ~32
   UMS commits (`bwgame.h` +367/-23, trigger/switch/death support, map-unit
   creation). Fix: rebase just those two hunks, keep `sync_messages` intact.
2. Rebuild uses `trzeci/emscripten:1.38.13` (`ASM_JS=1` era). The newer
   `bwgame.h` must still compile under that SDK. Untested.
3. Even a successful build may NOT play UMS single-player replays. Our UMS
   work targets live headless play (map units, trigger execution); the
   browser replay path (`_load_replay` + triggers during replay sim) is a
   different code path and was never tested with UMS. OpenBW upstream never
   supported UMS triggers in replays either.
4. Sound: this repo deliberately does NOT commit `test.wasm`. The
   sound-enabled WASM lives only in the running `cvis` container, the backup
   `/sc-ai/CherryVis/sound-preserved-2026-11-11/` and image
   `cvis:with-sound-2026-11-11`. Any rebuild from `Dockerfile` loses sound
   unless the soundbuild recipe is applied (see `FIXES.md`).

## How to resume

1. Rebase `openbw_patch.diff` onto `c3ba716` (fix the 2 hunks above).
2. `docker build`, run, open `?replays.pattern=/my-replays/*.rep`, load a UMS rep.
3. If it still crashes, rebuild `test.js` with `DISABLE_EXCEPTION_CATCHING=0`
   (debug flags are commented in `build_js.sh`), read the real `error()`
   string, then decide: small action-parsing gap (fixable in days) vs
   missing trigger engine on the replay path (weeks/months - stop here,
   same conclusion as 2026-12-01).

## References

- UMS engine: `Ravaelles/openbw` branches `feature/support-ums-maps`,
  `feature/use-steamhammer-as-native-ai`; integration branch: `develop`.
  `master`/`main` stay a clean upstream mirror - do not merge this there.
- CherryVis stable line: `develop` (= `feature/reproducible-fixes` tip).
- Single vs multi-player replay difference: `~950KB` melee bot replays work;
  `~83KB` single-player UMS reps crash the pinned `4091cad` WASM.
