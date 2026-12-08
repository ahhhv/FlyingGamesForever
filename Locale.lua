-- Flying Games Forever
-- Copyright (C) 2026 jamiforever
-- Licensed under the GNU General Public License v3.0 or later (see LICENSE).
local _, ns = ...

local L = setmetatable({}, { __index = function(_, k) return k end })
ns.L = L

-- English texts that aren't their own key
L["CAP_L"] = "L"   -- long paddle
L["CAP_M"] = "M"   -- multi-ball
L["CAP_S"] = "S"   -- slow ball
L["CAP_V"] = "+1"  -- extra life

local locale = GetLocale()
if locale == "esES" or locale == "esMX" then
	-- window and menu
	L["You're flying! Fancy a game?"] = "¡Estás volando! ¿Echas una partida?"
	L["Pick one. It closes on its own when you land."] = "Elige uno. Se cierra solo al aterrizar."
	L["No thanks"] = "No, gracias"
	L["Menu"] = "Menú"
	L["Close"] = "Cerrar"
	L["Esc: back to the menu"] = "Esc: volver al menú"

	-- games
	L["Blocks"] = "Bloques"
	L["Fit the falling pieces and clear lines."] = "Encaja las piezas que caen y completa líneas."
	L["Flap"] = "Aleteo"
	L["Keep the gryphon flying between the towers."] = "Mantén al grifo volando entre las torres."

	L["Snake"] = "Serpiente"
	L["Eat, grow and don't bite yourself."] = "Come, crece y no te muerdas."
	L["Arrows or WASD: turn   P: pause"] = "Flechas o WASD: girar   P: pausa"
	L["Bricks"] = "Ladrillos"
	L["Break the wall. Catch the capsules."] = "Rompe el muro y atrapa las cápsulas."
	L["Left/Right, A/D or mouse: move   Space: launch   P: pause"] = "Izq./Der., A/D o ratón: mover   Espacio: lanzar   P: pausa"
	L["Lives"] = "Vidas"
	L["Level %d"] = "Nivel %d"
	L["Gems"] = "Gemas"
	L["Line up three or more of a kind."] = "Junta tres o más iguales."
	L["Click two neighbouring gems to swap them   H: hint"] = "Clic en dos gemas vecinas para cambiarlas   H: pista"
	L["Hint"] = "Pista"
	L["No moves left"] = "No quedan movimientos"
	L["Space or click to start"] = "Espacio o clic para empezar"
	L["Space or click to play again"] = "Espacio o clic para jugar otra vez"

	L["Fancy a game?"] = "¿Echas una partida?"
	L["Pick one."] = "Elige uno."
	L["Not during combat."] = "En combate no se puede jugar."
	L["Game paused for combat. Open it again from the minimap button."] = "Partida en pausa por el combate. Vuelve a abrirla desde el botón del minimapa."
	L["Click: play"] = "Clic: jugar"
	L["Right-click: settings"] = "Clic derecho: ajustes"
	L["Drag: move this button"] = "Arrastrar: mover este botón"
	L["Minimap button"] = "Botón en el minimapa"
	L["A button on the minimap to play at any time."] = "Un botón en el minimapa para jugar en cualquier momento."
	L["Open the games window."] = "Abre la ventana de juegos."

	L["Bubbles"] = "Burbujas"
	L["Aim, shoot and pop three of a colour."] = "Apunta, dispara y explota tres del mismo color."
	L["Left/Right or mouse: aim   Space, Up or click: shoot   P: pause"] = "Izq./Der. o ratón: apuntar   Espacio, Arriba o clic: disparar   P: pausa"
	L["Slide and merge the tiles up to 2048."] = "Desliza y junta las fichas hasta llegar a 2048."
	L["Arrows or WASD: slide   N: new game"] = "Flechas o WASD: deslizar   N: partida nueva"
	L["Press an arrow to start"] = "Pulsa una flecha para empezar"
	L["2048! You did it!"] = "¡2048! ¡Lo has conseguido!"
	L["Any arrow to keep going"] = "Cualquier flecha para seguir"

	L["Murloc"] = "Múrloc"
	L["Cross the road and the river to the pools."] = "Cruza el camino y el río hasta las charcas."
	L["Arrows or WASD: hop   P: pause"] = "Flechas o WASD: saltar   P: pausa"
	L["Mrglglgl!"] = "¡Mrglglgl!"
	L["Crates"] = "Cajas"
	L["Push every crate onto a goal."] = "Empuja todas las cajas a su sitio."
	L["Arrows: move   Z: undo   R: restart   L: levels"] = "Flechas: mover   Z: deshacer   R: reiniciar   L: niveles"
	L["Level solved!"] = "¡Nivel superado!"
	L["Space: next level"] = "Espacio: siguiente nivel"
	L["You've solved them all!"] = "¡Los has resuelto todos!"
	L["Pick a level"] = "Elige un nivel"
	L["Levels: Microban, by David W. Skinner"] = "Niveles: Microban, de David W. Skinner"
	L["Moves"] = "Movimientos"
	L["Pushes"] = "Empujes"

	L["Sounds"] = "Sonidos"
	L["Play the games' sounds."] = "Reproduce los sonidos de los juegos."

	L["Stage"] = "Fase"


	L["Balloons"] = "Globos"
	L["Pop the bouncing balloons with your harpoon."] = "Revienta los globos que rebotan con tu arpón."
	L["Left/Right: move   Space/Up: shoot   P: pause"] = "Izq./Der.: mover   Espacio/Arriba: disparar   P: pausa"
	L["Space: level 1   C: continue at level %d"] = "Espacio: nivel 1   C: seguir en el nivel %d"
	L["Level clear!"] = "¡Nivel superado!"
	L["You popped them all!"] = "¡Los has reventado todos!"
	L["Time's up!"] = "¡Se acabó el tiempo!"
	L["Popped!"] = "¡Te han dado!"
	L["Space: try this level again"] = "Espacio: reintentar el nivel"
	L["Time"] = "Tiempo"
	L["Harpoon"] = "Arpón"
	L["Double harpoon"] = "Arpón doble"
	L["Sticky harpoon"] = "Arpón fijo"
	L["Gun"] = "Pistola"
	L["Shield"] = "Escudo"
	L["Clock"] = "Reloj"
	L["Dynamite"] = "Dinamita"


	L["Pairs"] = "Parejas"
	L["Find the matching pairs of game icons."] = "Encuentra las parejas de iconos del juego."
	L["Click two cards to turn them over   1/2/3: size   N: new game"] = "Clic en dos cartas para darles la vuelta   1/2/3: tamaño   N: partida nueva"
	L["All pairs found!"] = "¡Todas las parejas encontradas!"
	L["%d moves in %d seconds   N: new game"] = "%d movimientos en %d segundos   N: partida nueva"
	L["Mahjong"] = "Mahjong"
	L["Clear the pyramid by removing matching free tiles."] = "Vacía la pirámide quitando fichas libres iguales."
	L["Click two free matching tiles   H: hint   S: shuffle   Z: undo   1/2: layout   N: new"] = "Clic en dos fichas libres iguales   H: pista   S: barajar   Z: deshacer   1/2: pirámide   N: nueva"
	L["Board cleared!"] = "¡Tablero despejado!"
	L["In %d seconds   N: new game"] = "En %d segundos   N: partida nueva"
	L["S: shuffle   Z: undo   N: new game"] = "S: barajar   Z: deshacer   N: partida nueva"
	L["Tiles"] = "Fichas"
	L["Shuffle"] = "Barajar"
	L["Mines"] = "Buscaminas"
	L["Clear the field without touching a mine."] = "Despeja el campo sin pisar ninguna mina."
	L["Click: open   Right-click: flag   Click a number: open around it   1/2/3: level   N: new"] = "Clic: abrir   Clic derecho: bandera   Clic en un número: abrir alrededor   1/2/3: nivel   N: nueva"
	L["Mines left"] = "Minas"
	L["Easy"] = "Fácil"
	L["Medium"] = "Medio"
	L["Hard"] = "Difícil"
	L["Field cleared!"] = "¡Campo despejado!"
	L["Boom!"] = "¡Bum!"
	L["N: new game"] = "N: partida nueva"
	L["Solitaire"] = "Solitario"
	L["Klondike: build the suits from Ace to King."] = "Klondike: completa los palos del As al Rey."
	L["Click a card, then where it goes   Right-click: to its foundation   Z: undo   D: draw 1/3   N: new"] = "Clic en una carta y luego en su destino   Clic derecho: a su palo   Z: deshacer   D: robar 1/3   N: nueva"
	L["Solved!"] = "¡Resuelto!"
	L["Draw 1"] = "Robar 1"
	L["Draw 3"] = "Robar 3"
	L["New"] = "Nueva"
	L["Undo"] = "Deshacer"

	L["Score"] = "Puntos"
	L["Lines"] = "Líneas"
	L["Level"] = "Nivel"
	L["Next"] = "Siguiente"
	L["Paused"] = "Pausa"
	L["Game over"] = "Fin de la partida"
	L["Space to start"] = "Espacio para empezar"
	L["Space to play again"] = "Espacio para jugar otra vez"
	L["Space or click to flap"] = "Espacio o clic para aletear"

	L["Left/Right: move\nUp: rotate\nDown: drop faster\nSpace: drop\nP: pause"] = "Izq./Der.: mover\nArriba: girar\nAbajo: bajar rápido\nEspacio: soltar\nP: pausa"
	L["P: pause"] = "P: pausa"
	L["Space, Up or click: flap   P: pause"] = "Espacio, Arriba o clic: aletear   P: pausa"

	-- options
	L["Offer games when I take off"] = "Ofrecer juegos al despegar"
	L["When a flight path starts, a window asks whether you want to play."] = "Al empezar un vuelo, una ventana te pregunta si quieres jugar."
	L["Games"] = "Juegos"
	L["Open"] = "Abrir"
	L["Window position"] = "Posición de la ventana"
	L["Reset"] = "Restablecer"
	L["Put the window back in the middle of the screen."] = "Vuelve a colocar la ventana en el centro de la pantalla."
end
