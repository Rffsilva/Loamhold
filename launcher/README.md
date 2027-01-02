# Loamhold Launcher

Players download it once. It finds the newest main version of the game, fetches only the files that
changed, and starts it. It also replaces itself when there is a newer launcher.

- `src/net.rs` downloads, `src/zip.rs` reads single files out of a release's zip, `src/game.rs` puts
  an update together and exchanges it for the old one, `src/own.rs` updates the launcher, `src/window.rs`
  is what players see.
- It needs nothing of a release but its usual tag and file names (`loamhold-v1.2.3`,
  `Loamhold-1.2.3-mac.zip`, `Loamhold-1.2.3-windows.zip`) and that GitHub calls it the latest. It skips betas.
- The game goes to `~/Library/Application Support/Loamhold Launcher` or `%LOCALAPPDATA%\Loamhold Launcher`.
  Saves are where they always were.
- `cargo test` updates from a small server of its own. `loamhold-launcher --update` updates the real game
  without a window. Debug builds take another address for the releases in `LOAMHOLD_FEED`.
- To release: raise `version` in `Cargo.toml`, merge, then `tools/launcher` (it says how).
- The letters are Rubik (SIL Open Font License 1.1, The Rubik Project Authors).
