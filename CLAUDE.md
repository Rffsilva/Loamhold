# Loamhold: notes for Claude

The home of Loamhold, a voxel survival game made with
[Cubiq](https://github.com/Rffsilva/Cubiq-Engine). It moved here from
Rffsilva/Cubiq-game-studio at version 0.19.0, with its history.

- `game/` is the complete Cubiq project. Read `game/CLAUDE.md` before changing it.
- The website is https://cubiqengine.com/loamhold/. Its source is `site/public/loamhold/` in
  Rffsilva/Cubiq-Engine, published when that repository's `main` changes. `docs/` here only
  sends visitors of the old address, rffsilva.github.io/Loamhold, there.
- `server/` sets up the always-on game server behind "Play online" (loamhold.cubiqengine.com).
- The version at the bottom of the main menu is put in by `tools/cubiq package` (`game/scripts/version.luau`),
  so always package through it; "beta" comes from the name "Loamhold Beta".
- `launcher/` is the program that keeps players' game up to date (`launcher/README.md`). It follows main versions by
  itself: a game release needs no step for it. Its own release has the fixed tag `launcher`: never delete it, and
  never mark it as the latest. `tools/launcher` publishes it.
- `tools/cubiq` runs the engine. `workshop/` is this computer's own and is never committed.
- We make the game, not the engine. An engine problem becomes an issue on
  Rffsilva/Cubiq-Engine with the label `from-loamhold`: what happened, where in
  the engine it comes from, and how to check it.
- The game is called Loamhold everywhere. Art and sound are our own, made with
  Clay, Kata and Hum. Anything borrowed needs a licence that allows it and a credit.
- Other sessions push here too: fetch first, look at every branch, never force-push.
- This repository is public: no private names, addresses or paths.

## Releasing

There is always one main version and one beta. New work goes out as the beta; it becomes
the main version when the owner says so. The beta is packaged as its own game, "Loamhold Beta",
with its own saves: a main version that opens a newer version's save can lose things from it.
The website, the engine's website and `server/` skip pre-releases, so they stay on the main version.

For the beta: step 1, then
`tools/cubiq package game --platform mac,windows --name "Loamhold Beta" --id com.loamhold.game.beta`
and `tools/release --beta "What is new"`. The steps for a main version:

1. Raise `version` in `game/package.toml`; `tools/cubiq check game` must pass. Commit and push.
2. `tools/cubiq package game --platform mac,windows`
3. `tools/release "What is new"` makes the tag `loamhold-v<version>` and uploads both builds.
4. Raise the version in the download links of `README.md`, and in Cubiq-Engine those of
   `site/public/loamhold/index.html` and `site/public/demos.html`, before step 5: its site
   check fails on a download that is gone. Update what the page says about the game too.
   The website also moves its links to the newest release by itself.
5. Until 1.0, releases older than the current main version and beta are deleted once the
   new downloads work. Keep the tags.
