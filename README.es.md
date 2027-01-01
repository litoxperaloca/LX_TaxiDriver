<p align="center"><a href="https://github.com/litoxperaloca/LX_TaxiDriver"><img src=".github/img/portada.es.jpg" alt="Taxi Driver. Pedí un taxi en pleno apocalipsis." width="100%"></a></p>

<p align="center">
  <a href="https://github.com/litoxperaloca/LX_TaxiDriver/archive/refs/heads/main.zip"><img src=".github/img/b-zip.es.svg" alt="Descargar ZIP"></a>
  <a href="#mods"><img src=".github/img/b-todos.es.svg" alt="Todos los mods LX"></a>
</p>

<div align="center">

[English](README.md) · **Español** · [Русский](README.ru.md)

`Project Zomboid B42.23+` · `CC0` · [Novedades](CHANGELOG.md)

</div>

# LX Taxi Driver

Lo llamás por radio, viene manejando por las calles reales del mapa, espera a que suban todos y los lleva por el camino más corto. Para uno o para toda la pantalla, con teclado o con mando.

<table>
  <tr>
    <td width="33%" valign="top">Lo llamás con cualquier walkie, radio o transmisor, y te dice cuánto tarda.</td>
    <td width="33%" valign="top">Viene manejando por las calles reales y suben todos.</td>
    <td width="33%" valign="top">Se paga con tus cosas. Si no pagás, el taxista se baja.</td>
  </tr>
</table>

> [!NOTE]
> **Versión temprana.** Las dos primeras se jugaron en partida. El menú circular, los pagos, los tres tipos de taxi y los destinos nuevos de la 0.3.0 se probaron solo fuera del juego.

<h3><img src=".github/img/t-hace.es.svg" alt="Cómo se usa" width="100%"></h3>

1. Sirve cualquier walkie, radio común, radio de radioaficionado, radio militar o pieza suelta (transmisor o receptor de radio): en tu inventario, en un mueble al lado tuyo, en el piso o apoyada en el mundo. Si está lejos, caminás hasta ella. Tiene que estar prendida, con batería o corriente; las piezas sueltas no necesitan nada. Las teles, el reproductor de CD y la radio de los autos no cuentan. Tenés que estar a menos de 80 tiles de una calle.
2. El taxista te dice la calle, la distancia y el tiempo. Una flecha marca dónde te levanta. El mismo menú de la radio muestra cuánto falta y deja cancelar.
3. Cuando llega, se sube como a cualquier auto, en cualquier asiento menos el del taxista. También está **Subirse al taxi** en el clic derecho y en el menú circular.
4. La lista de destinos se abre sola, con la distancia, el tiempo y el precio de cada uno. El taxista espera hasta 12 segundos a un jugador que esté cerca.
5. En viaje, cualquier pasajero puede cambiar el destino o pedir que pare.
6. Al llegar se abre la cuenta. Pagás con tus cosas, o lo dejás para después y seguís viaje.

### A dónde va

- **Los otros jugadores** de la pantalla y **tus compañeros** de Bandits 2 o Amy de NextGen NPC. Si se mueven, el taxi los sigue.
- **Lo más cercano** por calle: comisaría, hospital, clínica, farmacia, armería, zona militar, estación de servicio, comida, ferretería, taller, bomberos o libros.
- Los 12 **pueblos**, y **volver** a donde te subiste.

### Tipos de taxi

| | Arranca en | Por km | |
|---|---|---|---|
| Común | 4 | 2.5 | |
| Con artillero | 12 | 4 | Tira desde el auto y te cubre al subir y al bajar |
| Van con dos mercenarios | 20 | 6 | Te van a buscar y te traen hasta la van. Más lenta |

Los dos últimos necesitan [Bandits 2](https://steamcommunity.com/sharedfiles/filedetails/?id=3268487204).

### Pagar

El taxímetro cuenta fichas. Tus cosas valen fichas: un fajo de 100 dólares vale 10, un atado de cigarrillos 6, una caja de balas unas 12. Lo que tenés puesto, en la mano o como favorito no se ofrece nunca. En la misma ventana podés llevarte cosas del baúl del taxista: armas, balas, medicinas, latas. Lo que pagás de más queda a favor para el próximo viaje.

Si te vas sin pagar, avisa dos veces y después se baja con una escopeta de dos caños. También podés **traicionar al taxista**: tira muchísimo mejor, pero lleva encima las llaves del auto, y el baúl se abre cuando cae. En los dos casos, por 24 horas de juego no te mandan otro taxi. Sin Bandits 2, solo se va.

Anda con teclado y con mando, de 1 a 4 jugadores en una pantalla. Cada menú y cada mensaje sale en la mitad del jugador que corresponde, y cada uno puede tener su propio taxi.

<h3><img src=".github/img/t-mando.es.svg" alt="El menú circular" width="100%"></h3>

Está todo en un solo menú circular. Se abre desde el de gestos (cruceta abajo en el mando), desde el del vehículo (cruceta arriba, o V), o con **F7** en el teclado (si otro mod ya usa esa tecla, pasa a una libre y te avisa). Se elige con el stick derecho y A; B vuelve. Lo que no se puede en ese momento sale apagado y dice por qué: sin una radio, por ejemplo, no se puede llamar.

<h3><img src=".github/img/t-instalar.es.svg" alt="Instalación" width="100%"></h3>

**Necesita:** [ZombieBuddy](https://steamcommunity.com/sharedfiles/filedetails/?id=3619862853).<br>
**Opcional:** [Bandits 2](https://steamcommunity.com/sharedfiles/filedetails/?id=3268487204).<br>
Hace falta ZombieBuddy 2.3.0 o más nuevo.

1. **Bajá el ZIP.** Todavía no está en Steam: [descargalo de acá](https://github.com/litoxperaloca/LX_TaxiDriver/archive/refs/heads/main.zip), descomprimilo y copiá la carpeta a tus mods, como se explica más abajo. En Steam, suscribite a [ZombieBuddy](https://steamcommunity.com/sharedfiles/filedetails/?id=3619862853).
2. **Poné el LX abajo.** En **Mods**, en el menú principal, activá todos y dejá este después de ZombieBuddy. El `mod.info` ya lo declara. Con activarlo una vez alcanza para todos los jugadores. Las partidas guardadas tienen su propia lista: cambiala también ahí.
3. **Decile que sí a ZombieBuddy.** La primera vez pregunta si puede cargar la parte en Java de este mod. Es normal: hasta que no lo aprobás, no carga nada.

<details>
<summary><b>Instalar a mano</b></summary>

1. Descargá [el ZIP](https://github.com/litoxperaloca/LX_TaxiDriver/archive/refs/heads/main.zip) y descomprimilo.
2. Cambiale el nombre a la carpeta `LX_TaxiDriver-main` por `LX_TaxiDriver` y copiala a tu carpeta de mods:
   - Windows: `C:\Users\<vos>\Zomboid\mods\`
   - Linux: `~/Zomboid/mods/`
   - macOS: `~/Library/Application Support/Zomboid/mods/`
3. Tiene que quedar `...\Zomboid\mods\LX_TaxiDriver\42\mod.info`. Abrí el juego, entrá a **Mods** y activalo.

</details>

<h3><img src=".github/img/t-opciones.es.svg" alt="Opciones" width="100%"></h3>

Opciones → MODS → **LX Taxi Driver**: velocidad de crucero, desde qué distancia sale el taxi, cuánto espera, si la radio tiene que estar prendida, el atajo cuando la calle está cortada, el precio (en 0, los viajes son gratis), el taxímetro y la tecla.

### Notas

- El taxi gasta nafta. Con el tanque lleno hace el viaje más largo; con poca, para y carga de un bidón.
- El taxi maneja de verdad: esquiva autos abandonados, baja la velocidad en curvas y con gente adelante, y hace marcha atrás si se traba. Si no hay por dónde pasar, aparece del otro lado. Eso se puede apagar; entonces para ahí.
- El asiento del taxista está ocupado, pero el juego no dibuja a nadie adentro de los vehículos, así que no lo vas a ver.
- El motor atrae zombis, como cualquier otro. La bocina no.
- Los choques no lastiman a los pasajeros.
- El baúl es del taxista. Si dejás cosas en los asientos, las baja al piso antes de irse.
- Se puede guardar en medio de un viaje: sigue al cargar.
- No anda en multijugador en línea.

<a name="mods"></a>

<h3><img src=".github/img/t-suite.es.svg" alt="Más mods para dos" width="100%"></h3>

**Los mods preguntan por «el jugador». Siempre contesta el 1.** La pantalla dividida es la modalidad con más bugs de la B42 estable, y los mods que valen la pena están pensados para un jugador o para online. Con mando es peor: el apuntado nuevo ni siquiera deja dispararle a un zombi en el suelo. Los mods LX cierran esa brecha. Cada uno funciona por separado: instalá solo los que precises.

<p align="center">
<a href="https://github.com/litoxperaloca/LX_SplitAim"><img src=".github/img/m-split-aim.jpg" alt="Split Aim. Volvé a pegarle al que está en el piso." width="15%"></a>
<a href="https://github.com/litoxperaloca/LX_BanditsSplit"><img src=".github/img/m-bandits-split.jpg" alt="Bandits Split. Los bandidos ya saben que son dos." width="15%"></a>
<a href="https://github.com/litoxperaloca/LX_Extraction_mode_Splitscreen_gamepad"><img src=".github/img/m-extraction.jpg" alt="Extraction Mode. Entren los dos. Salgan los dos." width="15%"></a>
<img src=".github/img/m-taxi-driver-aca.jpg" alt="Taxi Driver. Pedí un taxi en pleno apocalipsis." width="15%">
<a href="https://github.com/litoxperaloca/LX_JUAN_DE_LOS_MUERTOS"><img src=".github/img/m-juan-de-los-muertos.jpg" alt="Juan de los Muertos. Matamos a sus seres queridos. ¿En qué le puedo servir?" width="15%"></a>
<a href="https://github.com/litoxperaloca/LX_ALifeSplit"><img src=".github/img/m-a-life-split.jpg" alt="A-Life Split. Los NPC ven a los dos. Y actúan en consecuencia." width="15%"></a>
<a href="https://github.com/litoxperaloca/LX_CoopFixes"><img src=".github/img/m-coop-fixes.jpg" alt="Co-op Fixes. El parche que hay que poner primero." width="15%"></a>
<a href="https://github.com/litoxperaloca/LX_HeliPackSplit"><img src=".github/img/m-heli-pack.jpg" alt="Heli Pack Split. El jugador 2 también vuela." width="15%"></a>
<a href="https://github.com/litoxperaloca/LX_SPLITSCREEN_JOYRIDE"><img src=".github/img/m-joyride.jpg" alt="Joyride Split. Uno maneja. El otro dispara desde el techo." width="15%"></a>
<a href="https://github.com/litoxperaloca/LX_SPLITSCREEN_GAMEPAD_CompanionCommand"><img src=".github/img/m-companion-command.jpg" alt="Companion Command. Una cuadrilla para cada uno." width="15%"></a>
<a href="https://github.com/litoxperaloca/LX_SPLITSCREEN_CONTEXTMENU_BUILDING"><img src=".github/img/m-quick-build.jpg" alt="Quick Build. Construí sin abrir la ventana gigante." width="15%"></a>
<a href="https://github.com/litoxperaloca/LX_SPLITSCREEN_WELCOME_PACKAGE"><img src=".github/img/m-starter-kit.jpg" alt="Starter Kit. Escopeta, machete y mochila desde el minuto uno." width="15%"></a>
<a href="https://github.com/litoxperaloca/LX_SPLITSCREEN_SKILLS_IMPROVE"><img src=".github/img/m-skills-boost.jpg" alt="Skills Boost. Arrancá peleando, no subiendo niveles." width="15%"></a>
<a href="https://github.com/litoxperaloca/LX_NextGenNPCSplit"><img src=".github/img/m-nextgen-npc.jpg" alt="NextGen NPC Split. Amy cocina para los dos." width="15%"></a>
<a href="https://github.com/litoxperaloca/LX_SPLITSCREEN_GAMEPAD_Living_NPC"><img src=".github/img/m-living-npc.jpg" alt="Living NPC Split. Dos familias. Una pantalla." width="15%"></a>
<a href="https://github.com/litoxperaloca/LX_SPLITSCREEN_GAMEPAD_ReviveFriend"><img src=".github/img/m-revive-friend.jpg" alt="Revive Friend Split. Un botón para levantar a tu amigo." width="15%"></a>
<a href="https://github.com/litoxperaloca/LX_SPLITSCREEN_GAMEPAD_YoTeLlevo"><img src=".github/img/m-yo-te-llevo.jpg" alt="Yo Te Llevo Split. Herido en la pierna, al hombro del otro." width="15%"></a>
<a href="https://github.com/litoxperaloca/LX_SPLITSCREEN_GAMEPAD_LAST_HOSPITAL"><img src=".github/img/m-last-hospital.jpg" alt="Last Hospital Split. La misma historia, contada a los dos." width="15%"></a>
<a href="https://github.com/litoxperaloca/LX_SPLITSCREEN_GAMEPAD_Stay-With-Me"><img src=".github/img/m-stay-with-me.jpg" alt="Stay With Me Split. Ella se queda con los dos." width="15%"></a>
<a href="https://github.com/litoxperaloca/LX_SPLITSCREEN_GAMEPAD_GirlfriendMod"><img src=".github/img/m-girlfriend.jpg" alt="Girlfriend Mod Split. Una pareja para cada uno." width="15%"></a>
<a href="https://github.com/litoxperaloca/LX_TheodoreSplit"><img src=".github/img/m-theodore.jpg" alt="Theodore Split. Tu hijo por fin los ve a los dos." width="15%"></a>
<a href="https://github.com/litoxperaloca/LX_NPCBasesSplit"><img src=".github/img/m-npc-bases.jpg" alt="NPC Bases Split. El mapa se sigue poblando mientras viajan." width="15%"></a>
<a href="https://github.com/litoxperaloca/LX_HydeCoSplit"><img src=".github/img/m-underground.jpg" alt="Knox Underground Split. Bajen los dos. Cada uno con su máscara." width="15%"></a>
<a href="https://github.com/litoxperaloca/LX_SPLITSCREEN_TEXTURE_OPTIMIZER"><img src=".github/img/m-texture-optimizer.jpg" alt="Texture Optimizer. Aparece un auto y la pantalla no se congela." width="15%"></a>
<a href="https://github.com/litoxperaloca/LX_GunworksSplit"><img src=".github/img/m-gunworks.jpg" alt="Gunworks Split. La granada cae donde apuntás." width="15%"></a>
<a href="https://github.com/litoxperaloca/LX_LifestyleSplit"><img src=".github/img/m-lifestyle.jpg" alt="Lifestyle Split. Bailen juntos. El mundo ya se terminó." width="15%"></a>
<a href="https://github.com/litoxperaloca/LX_RasBodySplit"><img src=".github/img/m-ras-body.jpg" alt="ra’s Body Split. El jugador 2 vuelve tal como lo dejaste." width="15%"></a>
<a href="https://github.com/litoxperaloca/LX_SPLITSCREEN_GAMEPAD_BanditsVehiclesExp"><img src=".github/img/m-bandits-vehicles.jpg" alt="Bandits Vehicles Split. Vienen en auto. Y ahora van por los dos." width="15%"></a>
<a href="https://github.com/litoxperaloca/LX_BetterPerformanceOnLowPCs"><img src=".github/img/m-low-pc.jpg" alt="Better Performance. Que la pila de muertos no te frene el juego." width="15%"></a>
<a href="https://github.com/litoxperaloca/LX_SPLITSCREEN_PERFORMANCE"><img src=".github/img/m-split-performance.jpg" alt="Split-Screen Performance. El juego pinta todo dos veces. Este mod lo reparte." width="15%"></a>
</p>

<details>
<summary><b>Qué hace cada uno</b></summary>

- [LX Split Aim](https://github.com/litoxperaloca/LX_SplitAim). Volvé a pegarle al que está en el piso.
- [LX Bandits Split-Screen Fix](https://github.com/litoxperaloca/LX_BanditsSplit). Los bandidos ya saben que son dos.
- [LX Extraction Mode Split-Screen + Gamepad](https://github.com/litoxperaloca/LX_Extraction_mode_Splitscreen_gamepad). Entren los dos. Salgan los dos.
- [LX Juan de los Muertos](https://github.com/litoxperaloca/LX_JUAN_DE_LOS_MUERTOS). Matamos a sus seres queridos. ¿En qué le puedo servir?
- [LX A-Life Split-Screen Fix](https://github.com/litoxperaloca/LX_ALifeSplit). Los NPC ven a los dos. Y actúan en consecuencia.
- [LX Coop Fixes](https://github.com/litoxperaloca/LX_CoopFixes). El parche que hay que poner primero.
- [LX Heli Pack Split-Screen Fix](https://github.com/litoxperaloca/LX_HeliPackSplit). El jugador 2 también vuela.
- [LX Joyride Split-Screen + Gamepad](https://github.com/litoxperaloca/LX_SPLITSCREEN_JOYRIDE). Uno maneja. El otro dispara desde el techo.
- [LX Companion Command Split-Screen + Gamepad](https://github.com/litoxperaloca/LX_SPLITSCREEN_GAMEPAD_CompanionCommand). Una cuadrilla para cada uno.
- [LX Split-Screen Quick Build](https://github.com/litoxperaloca/LX_SPLITSCREEN_CONTEXTMENU_BUILDING). Construí sin abrir la ventana gigante.
- [LX Split-Screen Welcome Package](https://github.com/litoxperaloca/LX_SPLITSCREEN_WELCOME_PACKAGE). Escopeta, machete y mochila desde el minuto uno.
- [LX Split-Screen Skills Boost](https://github.com/litoxperaloca/LX_SPLITSCREEN_SKILLS_IMPROVE). Arrancá peleando, no subiendo niveles.
- [LX NextGen NPC Split-Screen + Gamepad](https://github.com/litoxperaloca/LX_NextGenNPCSplit). Amy cocina para los dos.
- [LX Living NPC Split-Screen + Gamepad](https://github.com/litoxperaloca/LX_SPLITSCREEN_GAMEPAD_Living_NPC). Dos familias. Una pantalla.
- [LX Revive Friend Split-Screen + Gamepad](https://github.com/litoxperaloca/LX_SPLITSCREEN_GAMEPAD_ReviveFriend). Un botón para levantar a tu amigo.
- [LX Yo Te Llevo Split-Screen + Gamepad](https://github.com/litoxperaloca/LX_SPLITSCREEN_GAMEPAD_YoTeLlevo). Herido en la pierna, al hombro del otro.
- [LX Last Hospital Split-Screen + Gamepad](https://github.com/litoxperaloca/LX_SPLITSCREEN_GAMEPAD_LAST_HOSPITAL). La misma historia, contada a los dos.
- [LX Stay With Me Split-Screen + Gamepad](https://github.com/litoxperaloca/LX_SPLITSCREEN_GAMEPAD_Stay-With-Me). Ella se queda con los dos.
- [LX Girlfriend Mod Split-Screen + Gamepad](https://github.com/litoxperaloca/LX_SPLITSCREEN_GAMEPAD_GirlfriendMod). Una pareja para cada uno.
- [LX Theodore Split-Screen Fix](https://github.com/litoxperaloca/LX_TheodoreSplit). Tu hijo por fin los ve a los dos.
- [LX NPC Bases Split-Screen Fix](https://github.com/litoxperaloca/LX_NPCBasesSplit). El mapa se sigue poblando mientras viajan.
- [LX HydeCo Underground Split-Screen Fix](https://github.com/litoxperaloca/LX_HydeCoSplit). Bajen los dos. Cada uno con su máscara.
- [LX Split-Screen Texture Optimizer](https://github.com/litoxperaloca/LX_SPLITSCREEN_TEXTURE_OPTIMIZER). Aparece un auto y la pantalla no se congela.
- [LX Gunworks Split-Screen + Gamepad](https://github.com/litoxperaloca/LX_GunworksSplit). La granada cae donde apuntás.
- [LX Lifestyle Split-Screen + Gamepad](https://github.com/litoxperaloca/LX_LifestyleSplit). Bailen juntos. El mundo ya se terminó.
- [LX ra's Body Mod Split-Screen Fix](https://github.com/litoxperaloca/LX_RasBodySplit). El jugador 2 vuelve tal como lo dejaste.
- [LX Bandits Vehicles Split-Screen + Gamepad](https://github.com/litoxperaloca/LX_SPLITSCREEN_GAMEPAD_BanditsVehiclesExp). Vienen en auto. Y ahora van por los dos.
- [LX Better Performance on Low PCs](https://github.com/litoxperaloca/LX_BetterPerformanceOnLowPCs). Que la pila de muertos no te frene el juego.
- [LX Split-Screen Performance](https://github.com/litoxperaloca/LX_SPLITSCREEN_PERFORMANCE). El juego pinta todo dos veces. Este mod lo reparte.

</details>

¿Encontraste un error? [Contalo acá](https://github.com/litoxperaloca/LX_TaxiDriver/issues) y sumá el final de tu archivo `console.txt`.

Si estos mods te arreglaron el coop, podés invitarme un café.

<a href="https://ko-fi.com/T2O829VMQJ"><img src=".github/img/b-cafe.es.svg" alt="Invitame un café"></a>

### Licencia

**CC0 1.0 Universal**, dominio público. Hacé lo que quieras: copialo, modificalo, metelo en un modpack, publicalo, vendelo. No hace falta permiso ni crédito (aunque siempre se agradece). Ver [`LICENSE`](LICENSE).

<p align="center"><sub>Mods hechos por <a href="https://github.com/litoxperaloca">litoxperaloca</a>, sin relación con The Indie Stone. Project Zomboid es de ellos y cada mod original es de su autor.</sub></p>
