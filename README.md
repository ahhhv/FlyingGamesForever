<p align="center"><img src="docs/logo.png" width="288" alt="Flying Games Forever"></p>

# Flying Games Forever

Flight paths are long. Now they're fun.

When you take a flight path in WoW: Forever, a small arcade window asks if you fancy a game. Pick one and play until you land: the window closes on its own when the flight ends. You can also play at any time from the minimap button.

## Fifteen retro games

- **Blocks**: fit the falling pieces and clear lines. Next-piece preview, ghost piece and levels.
- **Flap**: keep the gryphon flying between the towers.
- **Paddle**: paddle tennis against the machine, first to 7.
- **Snake**: eat, grow, and don't hit the walls or yourself. Faster with every bite.
- **Bricks**: break the wall across six levels, with tough and metal bricks and capsules: long paddle, multi-ball, slow ball and extra life.
- **Gems**: swap neighbouring gems to line up three or more. Chains score more, there's no timer, and a hint button helps when you're stuck.
- **Bubbles**: aim, shoot and pop three of a colour before the ceiling comes down.
- **2048**: slide and merge the tiles up to 2048.
- **Bombs**: blast the blocks and the enemies, collect power-ups and find the exit.
- **Maze**: eat every dot while four ghosts chase you; the big dots turn the tables.
- **Murloc**: hop a murloc across the road and the river to fill the five pools before time runs out.
- **Crates**: push every crate onto a goal, across 155 levels. Solved levels are remembered, and you can pick any level you've unlocked.
- **Runes**: watch the four elemental runes light up and repeat the sequence, one more each round.
- **Invaders**: shoot down the waves before they land, behind shields that wear away.
- **Rifleman** (beta): a run and gun across three stages, each with a boss.

## Features

- Offered when a flight starts; the rest of the time, the minimap button (left-click to play, right-click for settings, drag to move it).
- On the ground the window keeps every key while you play, so you don't walk off. Combat puts the game on hold.
- The window only takes the keys the game uses; everything else works as usual. Esc goes back to the menu.
- Movable window that remembers its position.
- No slash commands: everything is in Esc > Options > AddOns > Flying Games Forever.
- Retro sound effects (can be turned off in the settings).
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
| Bubbles | Left/Right or the mouse aim; Space, Up or click shoot |
| 2048 | Arrows or WASD; N for a new game |
| Bombs | Arrows or WASD move, Space drops a bomb |
| Maze | Arrows or WASD |
| Murloc | Arrows or WASD to hop |
| Crates | Arrows or WASD to move, Z undo, R restart, L level list |
| Runes | Arrows, WASD or click the runes |
| Invaders | Left/Right or A/D to move, Space to shoot |
| Rifleman | Arrows to move and aim (Up/Down in the air), Space to jump (Down + Space drops from a platform), Z/J to shoot, X/K for a grenade |

## Download

From CurseForge (project 1836344) or the [GitHub releases](https://github.com/ahhhv/FlyingGamesForever/releases).

## Releasing

Pushing to `main` with a new `## x.y.z` heading in `CHANGELOG.md` tags and publishes the version to CurseForge and GitHub (see `.github/workflows/release.yml`). It uses the `FG_API_KEY` repository secret and `## X-Curse-Project-ID` in the `.toc`.

## Credits

The Crates levels are **Microban** by David W. Skinner (http://users.bentonrea.com/~sasquatch/sokoban/), included with credit to the author.

## License

GPL-3.0-or-later.
