"""Builds the six Gnomeregan levels as tile maps (18 rows) and writes GnomeLevels.lua.
Legend: # ground  = girder  B brick  ? coin block  M power-up block  [ ] { } pipe
^ spikes  ~ sludge  - thin platform  C coin  F goal pole  @ start
t trogg  r robot  o ooze  d drone  V vertical lift  H horizontal lift  K boss"""
ROWS = 18
GROUND = 16          # first ground row (the player stands on top of it)

class Level:
    def __init__(self, name, width, back):
        self.name, self.w, self.back = name, width, back
        self.g = [["."] * width for _ in range(ROWS)]
    def set(self, x, y, ch):
        if 0 <= x < self.w and 0 <= y < ROWS: self.g[y][x] = ch
    def ground(self, x0, x1, top=GROUND):
        for x in range(x0, x1):
            for y in range(top, ROWS): self.set(x, y, "#")
    def pit(self, x0, x1, sludge=False):
        for x in range(x0, x1):
            for y in range(0, ROWS):
                if self.g[y][x] == "#": self.set(x, y, ".")
            if sludge: self.set(x, ROWS - 1, "~"); self.set(x, ROWS - 2, "~")
    def row(self, x, y, s):
        for i, ch in enumerate(s): self.set(x + i, y, ch)
    def pipe(self, x, h, top=GROUND):
        y0 = top - h
        self.set(x, y0, "["); self.set(x + 1, y0, "]")
        for y in range(y0 + 1, top): self.set(x, y, "{"); self.set(x + 1, y, "}")
    def stairs(self, x, n, up=True, top=GROUND):
        for i in range(n):
            h = i + 1 if up else n - i
            for y in range(top - h, top): self.set(x + i, y, "#")
    def enemy(self, x, kind, top=GROUND): self.set(x, top - 1, kind)
    def coins(self, x, y, n): self.row(x, y, "C" * n)
    def goal(self, x, top=GROUND): self.set(x, top - 1, "F")
    def lua(self):
        rows = ["".join(r) for r in self.g]
        assert all(len(r) == self.w for r in rows)
        body = ",\n\t\t\t".join('"%s"' % r for r in rows)
        return '\t{\n\t\tname = "%s", back = %d,\n\t\tmap = {\n\t\t\t%s,\n\t\t},\n\t},' % (self.name, self.back, body)

levels = []

# 1 -- the entrance: learn to jump, blocks, pipes, first troggs, small gaps, stairs to the pole
L = Level("The entrance", 190, 1)
L.ground(0, 190)
L.set(3, GROUND - 1, "@")
L.row(14, 12, "?"); L.row(18, 12, "BMB?B"); L.row(20, 8, "?")
L.enemy(22, "t")
L.pipe(28, 2); L.pipe(38, 3); L.enemy(34, "t"); L.pipe(48, 4); L.enemy(44, "t"); L.enemy(46, "t")
L.pit(60, 62)
L.row(66, 12, "B?B"); L.row(70, 8, "BBBBBBBB"); L.enemy(72, "t"); L.enemy(74, "t")
L.coins(71, 7, 6)
L.pit(80, 83)
L.row(86, 12, "BBM"); L.row(92, 12, "?"); L.row(95, 12, "?"); L.row(95, 8, "M"); L.row(98, 12, "?")
L.enemy(90, "r"); L.enemy(100, "t"); L.enemy(102, "t")
L.row(106, 12, "B"); L.row(109, 8, "BBB"); L.enemy(112, "t"); L.enemy(114, "t")
L.row(118, 8, "B??B"); L.row(119, 12, "BB")
L.stairs(126, 4); L.stairs(132, 4, up=False)
L.stairs(140, 4); L.pit(144, 146); L.stairs(146, 4, up=False)
L.pipe(154, 2); L.enemy(158, "t"); L.enemy(160, "t"); L.row(160, 12, "BB?B"); L.pipe(168, 2)
L.stairs(172, 8); L.ground(180, 190); L.goal(184)
levels.append(L)

# 2 -- the tunnels: pipes, robots, oozes, girders, coin runs
L = Level("The tunnels", 200, 2)
L.ground(0, 200)
L.set(3, GROUND - 1, "@")
L.row(10, 12, "BMBBB"); L.coins(10, 8, 5); L.enemy(16, "o")
L.pipe(22, 3); L.pipe(30, 4); L.enemy(27, "r"); L.pipe(40, 2); L.enemy(36, "t"); L.enemy(37, "t")
L.pit(46, 49)
L.row(50, 11, "===="); L.row(56, 8, "===="); L.coins(56, 7, 4); L.row(62, 11, "====")
L.pit(53, 66)
L.ground(66, 200)
L.enemy(70, "o"); L.enemy(74, "o"); L.row(72, 12, "B?B?B")
L.row(80, 8, "BBBBMBBB"); L.enemy(82, "r"); L.enemy(85, "t")
L.pipe(92, 5); L.coins(95, 9, 4); L.pipe(100, 3); L.enemy(98, "o")
L.pit(106, 110)
L.row(108, 10, "==="); L.enemy(114, "r"); L.enemy(116, "r")
L.row(120, 12, "?M?"); L.row(124, 8, "BBBB"); L.coins(124, 7, 4)
L.pipe(132, 4); L.enemy(136, "t"); L.enemy(138, "t"); L.enemy(140, "o"); L.pipe(144, 2)
L.pit(150, 153)
L.row(156, 12, "BBB"); L.enemy(160, "r"); L.row(164, 10, "=="); L.coins(164, 9, 2)
L.stairs(176, 8); L.ground(184, 200); L.goal(190)
levels.append(L)

# 3 -- the workshop: spikes, drones, then the first boss
L = Level("The workshop", 180, 3)
L.ground(0, 180)
L.set(3, GROUND - 1, "@")
L.row(10, 12, "BMB"); L.enemy(14, "t")
L.row(20, GROUND - 1, "^^^"); L.row(19, 11, "===="); L.enemy(26, "r")
L.row(30, 9, "?"); L.enemy(34, "d"); L.row(36, GROUND - 1, "^^^^"); L.row(35, 11, "======")
L.coins(36, 10, 4); L.enemy(44, "o"); L.enemy(46, "o")
L.pit(52, 56, sludge=True); L.row(52, 12, "--"); L.row(55, 10, "--")
L.row(60, 12, "B?B?B"); L.enemy(62, "d"); L.enemy(66, "r"); L.pipe(70, 3)
L.row(76, GROUND - 1, "^^^^^^"); L.row(76, 12, "======"); L.enemy(78, "d"); L.coins(77, 11, 4)
L.row(86, 12, "M"); L.enemy(90, "t"); L.enemy(92, "t"); L.enemy(94, "o")
L.pit(100, 105, sludge=True); L.set(102, 12, "V")
L.row(108, 8, "BBB?BBB"); L.enemy(110, "r"); L.enemy(114, "d")
L.stairs(122, 4); L.pit(126, 128); L.stairs(128, 4, up=False)
L.row(134, 12, "?M?")
# boss arena: walls and a flat floor; the pole appears when the boss is down
L.ground(140, 180)
for y in range(0, GROUND - 4): L.set(140, y, "#")
for y in range(0, GROUND): L.set(179, y, "#")
L.set(168, GROUND - 1, "K")
L.goal(175)
levels.append(L)

# 4 -- the sludge pits: thin platforms and lifts over sludge
L = Level("The sludge pits", 200, 1)
L.ground(0, 200)
L.set(3, GROUND - 1, "@")
L.row(9, 12, "BMB"); L.enemy(14, "o")
L.pit(20, 26, sludge=True); L.row(21, 12, "--"); L.row(24, 10, "--")
L.enemy(30, "t"); L.enemy(32, "t")
L.pit(38, 46, sludge=True); L.set(40, 12, "H")
L.row(50, 12, "?B?"); L.enemy(52, "r")
L.pit(58, 70, sludge=True); L.row(59, 13, "---"); L.row(63, 11, "---"); L.coins(63, 10, 3); L.row(67, 13, "---"); L.enemy(64, "d")
L.row(74, 12, "BMBB"); L.enemy(76, "o"); L.enemy(80, "o")
L.pit(86, 96, sludge=True); L.set(88, 13, "V"); L.set(93, 11, "V")
L.enemy(100, "r"); L.enemy(103, "t"); L.row(102, 8, "?BBB?"); L.coins(102, 7, 5)
L.pit(110, 124, sludge=True); L.set(111, 12, "H"); L.row(117, 10, "----"); L.coins(117, 9, 4); L.enemy(120, "d")
L.row(128, 12, "B?B"); L.enemy(132, "o"); L.enemy(134, "o"); L.pipe(138, 3)
L.pit(144, 152, sludge=True); L.row(145, 12, "--"); L.row(149, 10, "--"); L.enemy(148, "d")
L.row(156, 12, "M"); L.enemy(160, "r"); L.enemy(164, "t"); L.enemy(166, "t")
L.stairs(172, 8); L.ground(180, 200); L.goal(188)
levels.append(L)

# 5 -- the assembly line: lifts, drones, girders high up
L = Level("The assembly line", 200, 2)
L.ground(0, 200)
L.set(3, GROUND - 1, "@")
L.row(10, 12, "BMBB"); L.enemy(15, "r")
L.pit(22, 30); L.set(23, 12, "H"); L.enemy(26, "d")
L.row(34, 11, "======"); L.row(42, 7, "======"); L.coins(42, 6, 6); L.enemy(44, "r", top=7)
L.pit(36, 50, sludge=True); L.set(37, 14, "V")
L.enemy(54, "d"); L.enemy(58, "o"); L.row(56, 12, "?M?")
L.pit(64, 78); L.set(65, 12, "H"); L.set(72, 10, "H"); L.enemy(70, "d")
L.row(82, 8, "BBBBB"); L.enemy(84, "t"); L.enemy(86, "t"); L.enemy(88, "r")
L.pipe(94, 4); L.pipe(100, 6); L.enemy(98, "o"); L.coins(100, 8, 2)
L.pit(106, 116, sludge=True); L.set(107, 13, "V"); L.set(112, 10, "V"); L.enemy(110, "d")
L.row(120, 12, "B?B?B"); L.enemy(124, "r"); L.enemy(127, "r")
L.row(132, 10, "===="); L.row(138, 7, "===="); L.row(144, 10, "===="); L.enemy(140, "t", top=7)
L.pit(131, 150, sludge=True)
L.row(154, 12, "M"); L.enemy(158, "d"); L.enemy(162, "o")
L.stairs(170, 8); L.ground(178, 200); L.goal(188)
levels.append(L)

# 6 -- the core: everything, then the master engineer
L = Level("The core", 200, 3)
L.ground(0, 200)
L.set(3, GROUND - 1, "@")
L.row(8, 12, "BMB"); L.enemy(12, "r"); L.enemy(14, "d")
L.row(20, GROUND - 1, "^^^^"); L.row(19, 11, "======"); L.enemy(22, "o", top=11)
L.pit(30, 38, sludge=True); L.set(31, 12, "H"); L.enemy(34, "d")
L.row(42, 12, "?M?"); L.enemy(46, "r"); L.enemy(48, "r"); L.enemy(50, "t")
L.pipe(54, 4); L.row(58, GROUND - 1, "^^^"); L.pipe(61, 5); L.enemy(59, "d")
L.pit(66, 80, sludge=True); L.set(67, 13, "V"); L.row(71, 10, "---"); L.set(75, 12, "V"); L.enemy(72, "d")
L.row(84, 8, "BB?BB"); L.enemy(86, "o"); L.enemy(88, "o"); L.enemy(90, "r")
L.row(96, GROUND - 1, "^^^^^^"); L.row(96, 11, "======"); L.coins(96, 10, 6); L.enemy(98, "d")
L.row(106, 12, "M"); L.stairs(110, 4); L.pit(114, 118, sludge=True); L.stairs(118, 4, up=False)
L.enemy(124, "t"); L.enemy(126, "t"); L.enemy(128, "r"); L.row(126, 12, "?B?")
L.row(134, 12, "?M?")
L.ground(140, 200)
for y in range(0, GROUND - 4): L.set(140, y, "#")
for y in range(0, GROUND): L.set(199, y, "#")
L.row(150, 11, "---"); L.row(186, 11, "---")
L.set(186, GROUND - 1, "K")
L.goal(195)
levels.append(L)

with open("/home/claude/flyinggamesforever/GnomeLevels.lua", "w") as f:
    f.write("-- Generated by gnome_levels.py: the six Gnomeregan levels (18 rows each).\nlocal _, ns = ...\nns.GN_LEVELS = {\n")
    for L in levels: f.write(L.lua() + "\n")
    f.write("}\n")
for L in levels:
    print(L.name, L.w)
print("\n".join("".join(r[0:90]) for r in levels[0].g))
