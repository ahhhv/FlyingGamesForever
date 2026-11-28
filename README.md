# Flying Games Forever

Retro mini-games for flight paths in WoW: Forever.

When a flight path starts, a window asks whether you want to play:

- **Blocks**: fit the falling pieces and clear lines.
- **Flap**: keep the gryphon flying between the towers.
- **Paddle**: paddle tennis against the machine, first to 7.
- **Snake**: eat, grow and don't hit the walls or yourself.
- **Bricks**: break the wall across six levels and catch the capsules (long paddle, multi-ball, slow ball, extra life).
- **Gems**: swap neighbouring gems to line up three or more; it ends when there are no moves left.

The window closes on its own when you land, and the games are only available while flying.

## Controls

| Game   | Keys |
|--------|------|
| Blocks | Left/Right (or A/D) move, Up rotate, Down drop faster, Space drop, P pause |
| Flap   | Space, Up or click to flap, P pause |
| Paddle | Up/Down or W/S move, P pause |
| Snake  | Arrows or WASD turn, P pause |
| Bricks | Left/Right, A/D or the mouse move, Space launch, P pause |
| Gems   | Click two neighbouring gems to swap them, H or the Hint button for a hint |

Esc goes back to the menu. The window only takes the keys a game uses; every other key works as usual.

## Settings

Esc > Options > AddOns > Flying Games Forever:

- Offer games when I take off
- Open the games (during a flight)
- Reset the window position

## Releasing

Pushing to `main` with a new `## x.y.z` heading in `CHANGELOG.md` tags and publishes the version to CurseForge (see `.github/workflows/release.yml`). It needs the `FG_API_KEY` repository secret and `## X-Curse-Project-ID` in the `.toc`.

## License

GPL-3.0-or-later.
