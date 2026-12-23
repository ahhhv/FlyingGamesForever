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
	L["R: restart   Esc: back to the menu"] = "R: reiniciar   Esc: volver al menú"
	L["Restart the game?"] = "¿Reiniciar la partida?"
	L["Yes"] = "Sí"
	L["No"] = "No"
	L["Enter: yes   Esc: no"] = "Enter: sí   Esc: no"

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
	L["Line up three or more rubies, sapphires, emeralds…"] = "Junta tres o más rubíes, zafiros, esmeraldas…"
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
	L["Aim, shoot and pop three elemental orbs alike."] = "Apunta, dispara y revienta tres orbes elementales iguales."
	L["Left/Right or mouse: aim   Space, Up or click: shoot   P: pause"] = "Izq./Der. o ratón: apuntar   Espacio, Arriba o clic: disparar   P: pausa"
	L["Slide and merge the tiles up to 2048."] = "Desliza y junta las fichas hasta llegar a 2048."
	L["Arrows or WASD: slide"] = "Flechas o WASD: deslizar"
	L["Press an arrow to start"] = "Pulsa una flecha para empezar"
	L["2048! You did it!"] = "¡2048! ¡Lo has conseguido!"
	L["Any arrow to keep going"] = "Cualquier flecha para seguir"

	L["Murloc"] = "Múrloc"
	L["Cross the road and the river to the pools."] = "Cruza el camino y el río hasta las charcas."
	L["Arrows or WASD: hop   P: pause"] = "Flechas o WASD: saltar   P: pausa"
	L["Mrglglgl!"] = "¡Mrglglgl!"
	L["Crates"] = "Cajas"
	L["Push every crate onto a goal."] = "Empuja todas las cajas a su sitio."
	L["Arrows: move   Z: undo   L: levels"] = "Flechas: mover   Z: deshacer   L: niveles"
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
	L["Left/Right: move   Space/Up: shoot   P: pause   1/2/3: difficulty (title)"] = "Izq./Der.: mover   Espacio/Arriba: disparar   P: pausa   1/2/3: dificultad (inicio)"
	L["Space: level 1   C: continue at level %d"] = "Espacio: nivel 1   C: seguir en el nivel %d"
	L["Level clear!"] = "¡Nivel superado!"
	L["You popped them all!"] = "¡Los has reventado todos!"
	L["Time's up!"] = "¡Se acabó el tiempo!"
	L["Popped!"] = "¡Te han dado!"
	L["Space: try this level again"] = "Espacio: reintentar el nivel"
	L["Space: try this level again (%d left)"] = "Espacio: reintentar el nivel (quedan %d)"
	L["Space: back to the start"] = "Espacio: volver al inicio"
	L["Difficulty: %s   (1/2/3)"] = "Dificultad: %s   (1/2/3)"
	L["Extra life!"] = "¡Vida extra!"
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
	L["Click two cards to turn them over   1/2/3: size"] = "Clic en dos cartas para darles la vuelta   1/2/3: tamaño"
	L["All pairs found!"] = "¡Todas las parejas encontradas!"
	L["%d moves in %d seconds   R: new game"] = "%d movimientos en %d segundos   R: partida nueva"
	L["Mahjong"] = "Mahjong"
	L["Clear the pyramid by removing matching free tiles."] = "Vacía la pirámide quitando fichas libres iguales."
	L["Click two free matching tiles   H: hint   S: shuffle   Z: undo   1/2: layout"] = "Clic en dos fichas libres iguales   H: pista   S: barajar   Z: deshacer   1/2: pirámide"
	L["Board cleared!"] = "¡Tablero despejado!"
	L["In %d seconds   R: new game"] = "En %d segundos   R: partida nueva"
	L["S: shuffle   Z: undo   R: new game"] = "S: barajar   Z: deshacer   R: partida nueva"
	L["Tiles"] = "Fichas"
	L["Shuffle"] = "Barajar"
	L["Mines"] = "Buscaminas"
	L["Clear the field without touching a mine."] = "Despeja el campo sin pisar ninguna mina."
	L["Click: open   Right-click: flag   Click a number: open around it   1/2/3: level"] = "Clic: abrir   Clic derecho: bandera   Clic en un número: abrir alrededor   1/2/3: nivel"
	L["Mines left"] = "Minas"
	L["Easy"] = "Fácil"
	L["Medium"] = "Medio"
	L["Hard"] = "Difícil"
	L["Field cleared!"] = "¡Campo despejado!"
	L["Boom!"] = "¡Bum!"
	L["R: new game"] = "R: partida nueva"
	L["Solitaire"] = "Solitario"
	L["Klondike: build the suits from Ace to King."] = "Klondike: completa los palos del As al Rey."
	L["Click a card, then where it goes   Right-click: to its foundation   Z: undo   D: draw 1/3"] = "Clic en una carta y luego en su destino   Clic derecho: a su palo   Z: deshacer   D: robar 1/3"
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


	-- Threads
	L["Threads"] = "Hilos"
	L["Join the matching dots and fill the whole board."] = "Une los puntos del mismo color y llena todo el tablero."
	L["Drag from a dot to its pair   Z: undo   C: clear   1-5: size"] = "Arrastra de un punto a su pareja   Z: deshacer   C: borrar   1-5: tamaño"
	L["Filled"] = "Lleno"
	L["Board complete!"] = "¡Tablero completo!"
	L["All joined, but there are empty cells left"] = "Todo unido, pero quedan casillas vacías"
	L["In %d seconds   R: new board"] = "En %d segundos   R: tablero nuevo"

	-- Four in a Row
	L["Four in a Row"] = "Cuatro en raya"
	L["Line up four discs before the computer does."] = "Pon cuatro fichas en línea antes que el ordenador."
	L["Click a column or Left/Right and Space   1/2/3: level   T: who starts"] = "Clic en una columna o Izq./Der. y Espacio   1/2/3: nivel   T: quién empieza"
	L["You win!"] = "¡Has ganado!"
	L["The computer wins"] = "Gana el ordenador"
	L["A draw"] = "Empate"
	L["Space or click: play again"] = "Espacio o clic: otra partida"
	L["Your turn"] = "Tu turno"
	L["Thinking..."] = "Pensando..."
	L["You"] = "Tú"
	L["CPU"] = "IA"
	L["You start"] = "Empiezas tú"
	L["CPU starts"] = "Empieza la IA"


	-- Raptor
	L["Jump the cacti and rocks for as long as you can."] = "Salta los cactus y las rocas todo lo que puedas."
	L["Space or Up: jump   Down: duck / drop   1/2/3: runner"] = "Espacio o Arriba: saltar   Abajo: agacharse / caer   1/2/3: corredor"
	L["Kodo"] = "Kodo"
	L["Murloc"] = "Múrloc"
	L["Game over!"] = "¡Fin de la partida!"
	L["New record!"] = "¡Nuevo récord!"
	L["Press Space to run"] = "Pulsa Espacio para correr"



	-- Asteroids
	L["Asteroids"] = "Asteroides"
	L["Steer a gnomish rocket through the Nether and blast the void rocks."] = "Pilota un cohete gnomo por el Vacío Abisal y revienta las rocas del vacío."
	L["Mouse: aim   Click: shoot   Right-click or Up: thrust   (or Left/Right and Space)"] = "Ratón: apuntar   Clic: disparar   Clic derecho o Arriba: acelerar   (o Izq./Der. y Espacio)"
	L["Space: start"] = "Espacio: empezar"
	L["%d points   Space: play again"] = "%d puntos   Espacio: otra partida"
	L["Lives %d   Wave %d"] = "Vidas %d   Oleada %d"
	L["Triple %d"] = "Triple %d"
	L["Rapid %d"] = "Rápido %d"
	L["Shield %d"] = "Escudo %d"


	-- Chess
	L["Chess"] = "Ajedrez"
	L["Chess against the computer, in three levels."] = "Ajedrez contra el ordenador, en tres niveles."
	L["Click a piece, then where it goes   1/2/3: level"] = "Clic en una pieza y luego en su destino   1/2/3: nivel"
	L["Your move"] = "Te toca"
	L["Check! Your move"] = "¡Jaque! Te toca"
	L["You: white"] = "Juegas: blancas"
	L["You: black"] = "Juegas: negras"
	L["Checkmate: you win!"] = "¡Jaque mate! Has ganado"
	L["Checkmate: you lose"] = "Jaque mate: has perdido"
	L["Stalemate: draw"] = "Rey ahogado: tablas"
	L["Fifty-move rule: draw"] = "Regla de los 50 movimientos: tablas"
	L["Threefold repetition: draw"] = "Triple repetición: tablas"
	L["Not enough material: draw"] = "Material insuficiente: tablas"



	-- Invaders
	L["Invaders"] = "Invasores"
	L["Hold Stormwind's wall against the Scourge."] = "Defiende la muralla de Ventormenta de la Plaga."
	L["Left/Right: move   Space: shoot   P: pause   1/2/3: difficulty (title)"] = "Izq./Der.: mover   Espacio: disparar   P: pausa   1/2/3: dificultad (inicio)"
	L["Best: %d   Space to start"] = "Récord: %d   Espacio para empezar"
	L["Wave %d"] = "Oleada %d"
	L["The Lich!"] = "¡El Exánime!"
	L["A frost wyrm!"] = "¡Un wyrm de escarcha!"
	L["The Lich falls!"] = "¡Cae el Exánime!"
	L["The wyrm falls!"] = "¡Cae el wyrm!"
	L["Spread shot"] = "Disparo triple"
	L["Laser"] = "Láser"
	L["Slow time"] = "Tiempo lento"
	L["Holy bomb!"] = "¡Bomba sagrada!"
	L["Perfect!"] = "¡Perfecto!"


	-- Wyrm
	L["Wyrm"] = "Dragoncito"
	L["Grow a dragon whelp through the zones of Azeroth."] = "Haz crecer a un dragoncito por las zonas de Azeroth."
	L["Arrows or WASD: turn   P: pause   1/2/3: difficulty (title)"] = "Flechas o WASD: girar   P: pausa   1/2/3: dificultad (inicio)"
	L["Elwynn Forest"] = "Bosque de Elwynn"
	L["Duskwood"] = "Bosque del Ocaso"
	L["The Barrens"] = "Los Baldíos"
	L["Winterspring"] = "Cuna del Invierno"
	L["Burning Steppes"] = "Las Estepas Ardientes"
	L["Baby murloc saved! +200"] = "¡Murloc bebé a salvo! +200"
	L["Baby murloc! Take it home"] = "¡Un murloc bebé! Llévalo a casa"
	L["Merge copper into silver, gold… all the way to a legendary."] = "Combina cobre en plata, oro… hasta llegar a un legendario."
	L["Minefield"] = "Campo minado"
	L["Clear a gnomish minefield without setting one off."] = "Limpia un campo de minas gnomas sin hacer saltar ninguna."
	L["Ley Lines"] = "Líneas ley"
	L["Connect each pair of arcane crystals and charge the whole board."] = "Une cada pareja de cristales arcanos y carga todo el tablero."
	L["Golden apple! +50"] = "¡Manzana dorada! +50"
	L["Ghost pepper!"] = "¡Pimiento fantasma!"
	L["Shrinking potion!"] = "¡Poción menguante!"
	L["A red whelp wants your food!"] = "¡Un dragoncito rojo quiere tu comida!"
	L["You beat the red whelp! +100"] = "¡Has vencido al dragoncito rojo! +100"


	-- Bricks
	L["Break through five dungeons and their bosses."] = "Abre paso por cinco mazmorras y sus jefes."
	L["Left/Right, A/D or mouse: move   Space: launch / shoot   P: pause"] = "Izq./Der., A/D o ratón: mover   Espacio: lanzar / disparar   P: pausa"
	L["The Deadmines"] = "Minas de la Muerte"
	L["Shadowfang Keep"] = "Castillo de Colmillo Oscuro"
	L["Scarlet Monastery"] = "Monasterio Escarlata"
	L["Blackrock Depths"] = "Profundidades de Roca Negra"
	L["Molten Core"] = "Núcleo de Magma"
	L["Edwin VanCleef"] = "Edwin VanCleef"
	L["Archmage Arugal"] = "Archimago Arugal"
	L["Herod"] = "Herod"
	L["Emperor Thaurissan"] = "Emperador Thaurissan"
	L["Ragnaros"] = "Ragnaros"
	L["%s: %s"] = "%s: %s"
	L["%s %d/2"] = "%s %d/2"
	L["%s defeated!"] = "¡%s derrotado!"
	L["Stunned!"] = "¡Aturdido!"
	L["Fireball"] = "Bola de Fuego"
	L["Frost Nova"] = "Nova de Escarcha"
	L["Blessing of Protection"] = "Bendición de protección"
	L["Arcane Missiles"] = "Misiles Arcanos"
	L["Arcane Explosion"] = "Explosión Arcana"
	L["Divine Shield"] = "Escudo divino"
	L["Reincarnation"] = "Reencarnación"


	-- Checkers
	L["Checkers"] = "Damas"
	L["Checkers (Spanish rules) against the computer, in three levels."] = "Damas (reglas españolas) contra el ordenador, en tres niveles."
	L["Click a piece, then where it goes   Z: undo   1/2/3: level"] = "Clic en una ficha y luego en su destino   Z: deshacer   1/2/3: nivel"
	L["You must capture!"] = "¡Tienes que comer!"
	L["No moves left: you lose"] = "Sin jugadas: has perdido"
	L["50 moves without progress: draw"] = "50 jugadas sin avanzar: tablas"

	-- options
	L["Offer games when I take off"] = "Ofrecer juegos al despegar"
	L["When a flight path starts, a window asks whether you want to play."] = "Al empezar un vuelo, una ventana te pregunta si quieres jugar."
	L["Games"] = "Juegos"
	L["Open"] = "Abrir"
	L["Window position"] = "Posición de la ventana"
	L["Reset"] = "Restablecer"
	L["Window size"] = "Tamaño de la ventana"
	L["Make the games window bigger or smaller. Also Ctrl + mouse wheel over the window, or drag its bottom-right corner."] = "Agranda o reduce la ventana de juegos. También con Ctrl + rueda del ratón sobre la ventana o arrastrando su esquina inferior derecha."
	L["Put the window back in the middle of the screen."] = "Vuelve a colocar la ventana en el centro de la pantalla."
end
