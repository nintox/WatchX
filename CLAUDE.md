# WatchX: working rules

## Testing: always in the WoW folder, never outside it

- Test only in the game, from its own AddOns folder, with `/reload`:
  `<World of Warcraft>/_forever_/Interface/AddOns/WatchX`
  (on a Mac: `/Applications/World of Warcraft/_forever_/Interface/AddOns/WatchX`).
- Never install lupa, another Lua interpreter or any other package: the user does that (lupa is there since
  2027-01-01).
- Before every upload to GitHub, run the tests here and see them pass: `python3 tools/source_checks.py`, then
  `PY=python3 bash tests/run_all.sh`. Don't upload while one fails. `cloudsync_test` can't run in Claude Code's
  sandbox (its `mktemp` is refused): that one alone doesn't stop an upload.
- Passing tests are not a test in the game: see the last two points below.
- The game runs its own copy, not this repo. After a change:
  1. Compare the installed files with the repo (ignore CR: the installed ones have CRLF). If the installed version is
     another than the repo's, say so, and don't overwrite newer files with older ones.
  2. Back up the files you replace, outside the AddOns folder.
  3. Copy in only the files that changed.
  4. Tell the user what to check after `/reload`, in a few short steps.
- Call a change untested until the user has seen it work in the game.
- A CurseForge update puts its own copy back: the changed files must then be copied in again.
