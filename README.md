<p align="center"><img src="docs/logo.png" width="288" alt="Flying Games Forever"></p>

# Flying Games Forever

Flight paths are long. Now they're fun.

When you take a flight path in WoW: Forever, a small arcade window asks if you fancy a game. Pick one and play until you land: the window closes on its own when the flight ends.

## Six retro games

- **Blocks**: fit the falling pieces and clear lines. Next-piece preview, ghost piece and levels.
- **Flap**: keep the gryphon flying between the towers.
- **Paddle**: paddle tennis against the machine, first to 7.
- **Snake**: eat, grow, and don't hit the walls or yourself. Faster with every bite.
- **Bricks**: break the wall across six levels, with tough and metal bricks and capsules: long paddle, multi-ball, slow ball and extra life.
- **Gems**: swap neighbouring gems to line up three or more. Chains score more, there's no timer, and a hint button helps when you're stuck.

## Features

- Only while flying: nothing pops up the rest of the time.
- The window only takes the keys the game uses; everything else works as usual. Esc goes back to the menu.
- Movable window that remembers its position.
- No slash commands: everything is in Esc > Options > AddOns > Flying Games Forever.
- English and Spanish.

## Controls

| Game | Keys |
|---|---|
| Blocks | Left/Right move, Up rotate, Down drop faster, Space drop, P pause |
| Flap | Space, Up or click to flap |
| Paddle | Up/Down or W/S |
| Snake | Arrows or WASD |
| Bricks | Left/Right, A/D or the mouse; Space launches |
| Gems | Click two neighbouring gems; H for a hint |

## Download

From CurseForge (project 1836344) or the [GitHub releases](https://github.com/ahhhv/FlyingGamesForever/releases).

## Releasing

Pushing to `main` with a new `## x.y.z` heading in `CHANGELOG.md` tags and publishes the version to CurseForge and GitHub (see `.github/workflows/release.yml`). It uses the `FG_API_KEY` repository secret and `## X-Curse-Project-ID` in the `.toc`.

## License

GPL-3.0-or-later.
