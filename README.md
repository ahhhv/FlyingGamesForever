<p align="center"><img src="docs/logo.png" width="288" alt="Flying Games Forever"></p>

# Flying Games Forever

Flight paths are long. Now they're fun.

When you take a flight path in WoW: Forever, a small arcade window asks if you fancy a game. Pick one and play until you land: the window closes on its own when the flight ends. You can also play at any time from the minimap button.

## Twenty retro games

- **Blocks**: fit the falling pieces and clear lines. Next-piece preview, ghost piece and levels.
- **Flap**: keep the gryphon flying between the towers, which narrow, speed up and start moving as you go.
- **Snake**: eat, grow, and don't hit the walls or yourself. Faster with every bite.
- **Bricks**: break the wall across six levels, with tough and metal bricks and capsules: long paddle, multi-ball, slow ball and extra life.
- **Gems**: swap neighbouring gems to line up three or more. Chains score more, there's no timer, and a hint button helps when you're stuck.
- **Bubbles**: aim, shoot and pop three of a colour before the ceiling comes down.
- **2048**: slide and merge the tiles all the way up to 2048.
- **Murloc**: hop a murloc across the road and the river to fill the five pools before time runs out.
- **Crates**: push every crate onto a goal, across 155 levels. Solved levels are remembered, and you can pick any level you've unlocked.
- **Balloons**: pop the bouncing balloons with your harpoon, across 15 levels with power-ups.
- **Solitaire**: Klondike, drawing one or three, with undo and auto-finish.
- **Mahjong**: clear a pyramid of 72 or 144 game-icon tiles in pairs.
- **Pairs**: find the matching game icons, in three sizes.
- **Mines**: the classic minesweeper, in three sizes.
- **Threads**: join the matching dots without crossing and fill the whole board, on random boards from 5x5 to 9x9.
- **Four in a Row**: line up four before the computer does, in three levels.
- **Raptor**: an endless runner like the browser's offline dinosaur, through the Barrens at sunset, as a raptor, a kodo or a murloc: jump cacti and rocks, pick up coins, beat your best score.
- **Asteroids**: a gnomish rocket among void rocks in glowing vector lines, with a goblin saucer and power-ups.
- **Chess** against the computer, in three levels; a game in progress is saved.
- **Invaders** (beta): the Scourge against Stormwind's wall, with diving undead, bosses, power-ups and three difficulties.

## Features

- Offered when a flight starts, and available any time from the minimap button (left-click to play, right-click for settings, drag to move it).
- In flight, the window only takes the keys the game uses. On the ground it keeps every key while you play, so you don't walk off.
- Entering combat pauses the game and hides the window; reopen it from the minimap button.
- Movable window that remembers its position, and can be made bigger or smaller: a slider in the settings, Ctrl + mouse wheel over the window, or dragging its bottom-right corner.
- R restarts the game you're playing (after asking), in every game.
- No slash commands: everything is in Esc > Options > AddOns > Flying Games Forever.
- Retro sound effects (can be turned off in the settings).
- English and Spanish.

## Controls

In every game: R restarts (after asking), Esc goes back to the menu.

| Game | Keys |
|---|---|
| Blocks | Left/Right move, Up rotate, Down drop faster, Space drop, P pause |
| Flap | Space, Up or click to flap |
| Snake | Arrows or WASD |
| Bricks | Left/Right, A/D or the mouse; Space launches |
| Gems | Click two neighbouring gems; H for a hint |
| Bubbles | Left/Right or the mouse to aim; Space, Up or click to shoot |
| 2048 | Arrows or WASD |
| Murloc | Arrows or WASD to hop |
| Crates | Arrows or WASD to move, Z undo, L level list |
| Balloons | Left/Right to move, Space/Up to shoot |
| Solitaire | Click a card and then where it goes; right-click or double-click sends it to its foundation; Z undo, D draw 1/3 |
| Mahjong | Click two free matching tiles; H hint, S shuffle, Z undo, 1/2 layout |
| Pairs | Click two cards; 1/2/3 size |
| Mines | Click to open, right-click to flag, click a number to open around it; 1/2/3 level |
| Threads | Drag from a dot to its pair; Z undo, C clear, 1-5 size (5x5 to 9x9) |
| Four in a Row | Click a column, or Left/Right and Space; 1/2/3 level, T who starts |
| Raptor | Space or Up jump, Down duck / drop faster; 1/2/3 or Left/Right on the start screen: runner |
| Asteroids | Left/Right turn, Up thrust, Space shoot |
| Chess | Click a piece, then its square; 1/2/3 level |
| Invaders | Left/Right move, Space shoot, P pause; 1/2/3 on the title screen: difficulty |

## Download

From CurseForge (project 1836344) or the [GitHub releases](https://github.com/ahhhv/FlyingGamesForever/releases).

## Releasing

Pushing to `main` with a new `## x.y.z` heading in `CHANGELOG.md` tags and publishes the version to CurseForge and GitHub (see `.github/workflows/release.yml`); a `-betaN` suffix publishes it as a beta. It uses the `FG_API_KEY` repository secret and `## X-Curse-Project-ID` in the `.toc`.

The pixel art is generated by the Python scripts in `tools/` (not included in the addon package).

## Credits

The Crates levels are **Microban** by David W. Skinner (http://users.bentonrea.com/~sasquatch/sokoban/), included with credit to the author.

## License

GPL-3.0-or-later.
