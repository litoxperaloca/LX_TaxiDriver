<p align="center"><a href="https://github.com/litoxperaloca/LX_TaxiDriver"><img src=".github/img/portada.ru.jpg" alt="Taxi Driver. Такси посреди апокалипсиса." width="100%"></a></p>

<p align="center">
  <a href="https://github.com/litoxperaloca/LX_TaxiDriver/archive/refs/heads/main.zip"><img src=".github/img/b-zip.ru.svg" alt="Скачать ZIP"></a>
  <a href="#mods"><img src=".github/img/b-todos.ru.svg" alt="Все моды LX"></a>
</p>

<div align="center">

[English](README.md) · [Español](README.es.md) · **Русский**

`Project Zomboid B42.23+` · `CC0` · [Что нового](CHANGELOG.md)

</div>

# LX Taxi Driver

Вызовите его по рации: оно приедет по настоящим улицам карты, подождёт всех и отвезёт кратчайшей дорогой. Для одного игрока или для всего экрана, с клавиатуры или геймпада.

<table>
  <tr>
    <td width="33%" valign="top">Вызовите его по любой рации, радио или передатчику, и оно скажет, сколько ждать.</td>
    <td width="33%" valign="top">Приедет по настоящим улицам, и сядут все.</td>
    <td width="33%" valign="top">Платите вещами. Не заплатите, и водитель выйдет из машины.</td>
  </tr>
</table>

> [!NOTE]
> **Ранняя версия.** Первые две проверены в игре. Круговое меню, оплата, три вида такси и новые места назначения из 0.3.0 проверены только вне её.

<h3><img src=".github/img/t-hace.ru.svg" alt="Как пользоваться" width="100%"></h3>

1. Подойдёт любая рация, обычное, любительское или армейское радио, а также отдельный радиопередатчик или приёмник: в инвентаре, в контейнере рядом, на полу или стоящее в мире. Устройство должно быть включено и иметь батарейку или электричество; отдельным деталям это не нужно. Телевизоры, CD-плеер и автомагнитолы не подходят. До улицы должно быть не больше 80 тайлов.
2. Водитель назовёт улицу, расстояние и время. Стрелка укажет место посадки. В том же меню видно, сколько осталось, и можно отменить вызов.
3. Садитесь как в обычную машину, на любое место, кроме водительского. Пункт **Сесть в такси** есть и в меню по правой кнопке, и в круговом меню.
4. Список мест с расстоянием, временем и ценой откроется сам. Водитель ждёт до 12 секунд игрока, который стоит рядом.
5. В пути любой пассажир может сменить место назначения или попросить остановиться.
6. По приезде откроется счёт. Платите вещами: у каждой своя цена в жетонах. Там же можно взять вещи из багажника водителя.

### Куда едет

- **К другим игрокам** на экране и **к вашим товарищам** из Bandits 2 или к Эми из NextGen NPC. Если они двигаются, такси едет за ними.
- **В ближайшее место** по дорогам: полиция, больница, клиника, аптека, оружейный магазин, военный объект, заправка, продукты, инструменты, автомастерская, пожарная часть или книги.
- В 12 **городов** и **обратно**, туда, где вы сели.

### Виды такси

| | Посадка | За км | |
|---|---|---|---|
| Обычное | 4 | 2.5 | |
| Со стрелком | 12 | 4 | Стреляет из машины и прикрывает при посадке и высадке |
| Фургон с двумя наёмниками | 20 | 6 | Идут за вами и приводят к фургону. Едет медленнее |

Для двух последних нужен [Bandits 2](https://steamcommunity.com/sharedfiles/filedetails/?id=3268487204).

### Оплата

Счётчик считает жетоны, а ваши вещи их стоят: пачка в 100 долларов 10, пачка сигарет 6, коробка патронов около 12. Надетое, взятое в руки и избранное не предлагается никогда. В том же окне можно взять вещи из багажника водителя: оружие, патроны, лекарства, консервы. Переплата останется на следующую поездку.

Если уйти не заплатив, водитель дважды предупредит, а потом выйдет с двустволкой. Его можно и **предать**: стреляет он намного лучше, но ключи от машины при нём, а багажник откроется, когда он упадёт. В обоих случаях 24 игровых часа такси к вам не приедет. Без Bandits 2 он просто уедет.

От 1 до 4 игроков на одном экране. Каждое меню и сообщение появляется на половине своего игрока, и у каждого может быть своё такси.

<h3><img src=".github/img/t-mando.ru.svg" alt="Круговое меню" width="100%"></h3>

Все действия собраны в одном круговом меню. Оно открывается из меню жестов (крестовина вниз на геймпаде), из меню машины (крестовина вверх или V) или клавишей **F7** (если её уже занял другой мод, меню перейдёт на свободную и сообщит об этом). Выбор правым стиком и A, B возвращает назад. То, что сейчас недоступно, показано серым с причиной: например, без рации вызвать нельзя.

<h3><img src=".github/img/t-instalar.ru.svg" alt="Установка" width="100%"></h3>

**Требует:** [ZombieBuddy](https://steamcommunity.com/sharedfiles/filedetails/?id=3619862853).<br>
**По желанию:** [Bandits 2](https://steamcommunity.com/sharedfiles/filedetails/?id=3268487204).<br>
Нужен ZombieBuddy 2.3.0 или новее.

1. **Скачайте ZIP.** В Steam мода пока нет: [скачайте его здесь](https://github.com/litoxperaloca/LX_TaxiDriver/archive/refs/heads/main.zip), распакуйте и скопируйте папку к своим модам, как описано ниже. В Steam подпишитесь на [ZombieBuddy](https://steamcommunity.com/sharedfiles/filedetails/?id=3619862853).
2. **LX ставьте ниже.** В разделе **Mods** главного меню включите все, этот после ZombieBuddy. В `mod.info` это уже указано. Достаточно включить один раз для всех игроков. У сохранений свой список модов: измените его и там.
3. **Разрешите загрузку в ZombieBuddy.** В первый раз он спросит, можно ли загрузить Java-часть этого мода. Это нормально: пока вы не разрешите, ничего не загрузится.

<details>
<summary><b>Установка вручную</b></summary>

1. Скачайте [ZIP](https://github.com/litoxperaloca/LX_TaxiDriver/archive/refs/heads/main.zip) и распакуйте его.
2. Переименуйте папку `LX_TaxiDriver-main` в `LX_TaxiDriver` и скопируйте её в папку модов:
   - Windows: `C:\Users\<вы>\Zomboid\mods\`
   - Linux: `~/Zomboid/mods/`
   - macOS: `~/Library/Application Support/Zomboid/mods/`
3. Должно получиться `...\Zomboid\mods\LX_TaxiDriver\42\mod.info`. Запустите игру, откройте **Mods** и включите мод.

</details>

<h3><img src=".github/img/t-opciones.ru.svg" alt="Настройки" width="100%"></h3>

Настройки → МОДЫ → **LX Taxi Driver**: крейсерская скорость, расстояние подачи, время ожидания, должна ли рация быть включена, объезд перекрытых дорог, цена (при 0 поездки бесплатны), счётчик и клавиша.

### Примечания

- Такси тратит бензин. Полного бака хватает на самую длинную поездку; когда остаётся мало, водитель останавливается и заливает канистру.
- Оно едет по-настоящему: объезжает брошенные машины, притормаживает в поворотах и перед людьми, сдаёт назад, если застряло. Если проехать нельзя, появится с другой стороны. Это можно отключить, тогда оно остановится там.
- Место водителя занято, но игра не рисует людей внутри машин, поэтому его не видно.
- Двигатель привлекает зомби, как любой другой. Гудок нет.
- Аварии не ранят пассажиров.
- Багажник принадлежит водителю. Вещи, оставленные на сиденьях, он выложит на землю перед отъездом.
- Сохраняться в пути можно: поездка продолжится после загрузки.
- В сетевой игре не работает.

<a name="mods"></a>

<h3><img src=".github/img/t-suite.ru.svg" alt="Ещё моды для двоих" width="100%"></h3>

**Моды спрашивают, кто «игрок». Всегда отвечает первый.** Разделённый экран — режим с наибольшим числом ошибок в стабильной B42, а лучшие моды рассчитаны на одного игрока или на онлайн. С геймпадом ещё хуже: новое прицеливание не даёт даже выстрелить в лежащего зомби. Моды LX закрывают этот разрыв. Каждый работает отдельно: ставьте только то, что нужно.

<p align="center">
<a href="https://github.com/litoxperaloca/LX_SplitAim"><img src=".github/img/m-split-aim.jpg" alt="Split Aim. Снова попадайте по тому, кто ползёт у ваших ног." width="15%"></a>
<a href="https://github.com/litoxperaloca/LX_BanditsSplit"><img src=".github/img/m-bandits-split.jpg" alt="Bandits Split. Бандиты наконец знают, что вас двое." width="15%"></a>
<a href="https://github.com/litoxperaloca/LX_Extraction_mode_Splitscreen_gamepad"><img src=".github/img/m-extraction.jpg" alt="Extraction Mode. Вошли вдвоём. Вышли вдвоём." width="15%"></a>
<img src=".github/img/m-taxi-driver-aca.jpg" alt="Taxi Driver. Такси посреди апокалипсиса." width="15%">
<a href="https://github.com/litoxperaloca/LX_JUAN_DE_LOS_MUERTOS"><img src=".github/img/m-juan-de-los-muertos.jpg" alt="Juan de los Muertos. Убиваем ваших близких. Чем могу помочь?" width="15%"></a>
<a href="https://github.com/litoxperaloca/LX_ALifeSplit"><img src=".github/img/m-a-life-split.jpg" alt="A-Life Split. NPC видят вас обоих. И действуют соответственно." width="15%"></a>
<a href="https://github.com/litoxperaloca/LX_CoopFixes"><img src=".github/img/m-coop-fixes.jpg" alt="Co-op Fixes. Этот мод ставьте первым." width="15%"></a>
<a href="https://github.com/litoxperaloca/LX_HeliPackSplit"><img src=".github/img/m-heli-pack.jpg" alt="Heli Pack Split. Второй игрок тоже летает." width="15%"></a>
<a href="https://github.com/litoxperaloca/LX_SPLITSCREEN_JOYRIDE"><img src=".github/img/m-joyride.jpg" alt="Joyride Split. Один ведёт. Другой стреляет с крыши." width="15%"></a>
<a href="https://github.com/litoxperaloca/LX_SPLITSCREEN_GAMEPAD_CompanionCommand"><img src=".github/img/m-companion-command.jpg" alt="Companion Command. По отряду на каждого." width="15%"></a>
<a href="https://github.com/litoxperaloca/LX_SPLITSCREEN_CONTEXTMENU_BUILDING"><img src=".github/img/m-quick-build.jpg" alt="Quick Build. Стройте без гигантского окна." width="15%"></a>
<a href="https://github.com/litoxperaloca/LX_SPLITSCREEN_WELCOME_PACKAGE"><img src=".github/img/m-starter-kit.jpg" alt="Starter Kit. Дробовик, мачете и рюкзак с первой минуты." width="15%"></a>
<a href="https://github.com/litoxperaloca/LX_SPLITSCREEN_SKILLS_IMPROVE"><img src=".github/img/m-skills-boost.jpg" alt="Skills Boost. Начните с боя, а не с прокачки." width="15%"></a>
<a href="https://github.com/litoxperaloca/LX_NextGenNPCSplit"><img src=".github/img/m-nextgen-npc.jpg" alt="NextGen NPC Split. Эми готовит на вас обоих." width="15%"></a>
<a href="https://github.com/litoxperaloca/LX_SPLITSCREEN_GAMEPAD_Living_NPC"><img src=".github/img/m-living-npc.jpg" alt="Living NPC Split. Две семьи. Один экран." width="15%"></a>
<a href="https://github.com/litoxperaloca/LX_SPLITSCREEN_GAMEPAD_ReviveFriend"><img src=".github/img/m-revive-friend.jpg" alt="Revive Friend Split. Одна кнопка, чтобы поднять друга." width="15%"></a>
<a href="https://github.com/litoxperaloca/LX_SPLITSCREEN_GAMEPAD_YoTeLlevo"><img src=".github/img/m-yo-te-llevo.jpg" alt="Yo Te Llevo Split. Рана в ноге? Забирайся на плечо." width="15%"></a>
<a href="https://github.com/litoxperaloca/LX_SPLITSCREEN_GAMEPAD_LAST_HOSPITAL"><img src=".github/img/m-last-hospital.jpg" alt="Last Hospital Split. Одна история на двоих." width="15%"></a>
<a href="https://github.com/litoxperaloca/LX_SPLITSCREEN_GAMEPAD_Stay-With-Me"><img src=".github/img/m-stay-with-me.jpg" alt="Stay With Me Split. Она остаётся с вами обоими." width="15%"></a>
<a href="https://github.com/litoxperaloca/LX_SPLITSCREEN_GAMEPAD_GirlfriendMod"><img src=".github/img/m-girlfriend.jpg" alt="Girlfriend Mod Split. Каждому своя пара." width="15%"></a>
<a href="https://github.com/litoxperaloca/LX_TheodoreSplit"><img src=".github/img/m-theodore.jpg" alt="Theodore Split. Ваш сын наконец видит вас обоих." width="15%"></a>
<a href="https://github.com/litoxperaloca/LX_NPCBasesSplit"><img src=".github/img/m-npc-bases.jpg" alt="NPC Bases Split. Карта заселяется, пока вы путешествуете." width="15%"></a>
<a href="https://github.com/litoxperaloca/LX_HydeCoSplit"><img src=".github/img/m-underground.jpg" alt="Knox Underground Split. Спускайтесь вдвоём. У каждого своя маска." width="15%"></a>
<a href="https://github.com/litoxperaloca/LX_SPLITSCREEN_TEXTURE_OPTIMIZER"><img src=".github/img/m-texture-optimizer.jpg" alt="Texture Optimizer. Появилась машина, а экран не замер." width="15%"></a>
<a href="https://github.com/litoxperaloca/LX_GunworksSplit"><img src=".github/img/m-gunworks.jpg" alt="Gunworks Split. Граната падает туда, куда вы целитесь." width="15%"></a>
<a href="https://github.com/litoxperaloca/LX_LifestyleSplit"><img src=".github/img/m-lifestyle.jpg" alt="Lifestyle Split. Танцуйте вместе. Мир уже кончился." width="15%"></a>
<a href="https://github.com/litoxperaloca/LX_RasBodySplit"><img src=".github/img/m-ras-body.jpg" alt="ra’s Body Split. Второй игрок вернётся таким, каким вы его оставили." width="15%"></a>
<a href="https://github.com/litoxperaloca/LX_SPLITSCREEN_GAMEPAD_BanditsVehiclesExp"><img src=".github/img/m-bandits-vehicles.jpg" alt="Bandits Vehicles Split. Они едут на машинах. И теперь за вами обоими." width="15%"></a>
<a href="https://github.com/litoxperaloca/LX_BetterPerformanceOnLowPCs"><img src=".github/img/m-low-pc.jpg" alt="Better Performance. Пусть гора трупов не тормозит игру." width="15%"></a>
<a href="https://github.com/litoxperaloca/LX_SPLITSCREEN_PERFORMANCE"><img src=".github/img/m-split-performance.jpg" alt="Split-Screen Performance. Игра рисует всё дважды. Мод распределяет эту работу." width="15%"></a>
</p>

<details>
<summary><b>Что делает каждый</b></summary>

- [LX Split Aim](https://github.com/litoxperaloca/LX_SplitAim). Снова попадайте по тому, кто ползёт у ваших ног.
- [LX Bandits Split-Screen Fix](https://github.com/litoxperaloca/LX_BanditsSplit). Бандиты наконец знают, что вас двое.
- [LX Extraction Mode Split-Screen + Gamepad](https://github.com/litoxperaloca/LX_Extraction_mode_Splitscreen_gamepad). Вошли вдвоём. Вышли вдвоём.
- [LX Juan de los Muertos](https://github.com/litoxperaloca/LX_JUAN_DE_LOS_MUERTOS). Убиваем ваших близких. Чем могу помочь?
- [LX A-Life Split-Screen Fix](https://github.com/litoxperaloca/LX_ALifeSplit). NPC видят вас обоих. И действуют соответственно.
- [LX Coop Fixes](https://github.com/litoxperaloca/LX_CoopFixes). Этот мод ставьте первым.
- [LX Heli Pack Split-Screen Fix](https://github.com/litoxperaloca/LX_HeliPackSplit). Второй игрок тоже летает.
- [LX Joyride Split-Screen + Gamepad](https://github.com/litoxperaloca/LX_SPLITSCREEN_JOYRIDE). Один ведёт. Другой стреляет с крыши.
- [LX Companion Command Split-Screen + Gamepad](https://github.com/litoxperaloca/LX_SPLITSCREEN_GAMEPAD_CompanionCommand). По отряду на каждого.
- [LX Split-Screen Quick Build](https://github.com/litoxperaloca/LX_SPLITSCREEN_CONTEXTMENU_BUILDING). Стройте без гигантского окна.
- [LX Split-Screen Welcome Package](https://github.com/litoxperaloca/LX_SPLITSCREEN_WELCOME_PACKAGE). Дробовик, мачете и рюкзак с первой минуты.
- [LX Split-Screen Skills Boost](https://github.com/litoxperaloca/LX_SPLITSCREEN_SKILLS_IMPROVE). Начните с боя, а не с прокачки.
- [LX NextGen NPC Split-Screen + Gamepad](https://github.com/litoxperaloca/LX_NextGenNPCSplit). Эми готовит на вас обоих.
- [LX Living NPC Split-Screen + Gamepad](https://github.com/litoxperaloca/LX_SPLITSCREEN_GAMEPAD_Living_NPC). Две семьи. Один экран.
- [LX Revive Friend Split-Screen + Gamepad](https://github.com/litoxperaloca/LX_SPLITSCREEN_GAMEPAD_ReviveFriend). Одна кнопка, чтобы поднять друга.
- [LX Yo Te Llevo Split-Screen + Gamepad](https://github.com/litoxperaloca/LX_SPLITSCREEN_GAMEPAD_YoTeLlevo). Рана в ноге? Забирайся на плечо.
- [LX Last Hospital Split-Screen + Gamepad](https://github.com/litoxperaloca/LX_SPLITSCREEN_GAMEPAD_LAST_HOSPITAL). Одна история на двоих.
- [LX Stay With Me Split-Screen + Gamepad](https://github.com/litoxperaloca/LX_SPLITSCREEN_GAMEPAD_Stay-With-Me). Она остаётся с вами обоими.
- [LX Girlfriend Mod Split-Screen + Gamepad](https://github.com/litoxperaloca/LX_SPLITSCREEN_GAMEPAD_GirlfriendMod). Каждому своя пара.
- [LX Theodore Split-Screen Fix](https://github.com/litoxperaloca/LX_TheodoreSplit). Ваш сын наконец видит вас обоих.
- [LX NPC Bases Split-Screen Fix](https://github.com/litoxperaloca/LX_NPCBasesSplit). Карта заселяется, пока вы путешествуете.
- [LX HydeCo Underground Split-Screen Fix](https://github.com/litoxperaloca/LX_HydeCoSplit). Спускайтесь вдвоём. У каждого своя маска.
- [LX Split-Screen Texture Optimizer](https://github.com/litoxperaloca/LX_SPLITSCREEN_TEXTURE_OPTIMIZER). Появилась машина, а экран не замер.
- [LX Gunworks Split-Screen + Gamepad](https://github.com/litoxperaloca/LX_GunworksSplit). Граната падает туда, куда вы целитесь.
- [LX Lifestyle Split-Screen + Gamepad](https://github.com/litoxperaloca/LX_LifestyleSplit). Танцуйте вместе. Мир уже кончился.
- [LX ra's Body Mod Split-Screen Fix](https://github.com/litoxperaloca/LX_RasBodySplit). Второй игрок вернётся таким, каким вы его оставили.
- [LX Bandits Vehicles Split-Screen + Gamepad](https://github.com/litoxperaloca/LX_SPLITSCREEN_GAMEPAD_BanditsVehiclesExp). Они едут на машинах. И теперь за вами обоими.
- [LX Better Performance on Low PCs](https://github.com/litoxperaloca/LX_BetterPerformanceOnLowPCs). Пусть гора трупов не тормозит игру.
- [LX Split-Screen Performance](https://github.com/litoxperaloca/LX_SPLITSCREEN_PERFORMANCE). Игра рисует всё дважды. Мод распределяет эту работу.

</details>

Нашли ошибку? [Напишите здесь](https://github.com/litoxperaloca/LX_TaxiDriver/issues) и приложите конец файла `console.txt`.

Если эти моды починили ваш кооп, можете угостить меня кофе.

<a href="https://ko-fi.com/T2O829VMQJ"><img src=".github/img/b-cafe.ru.svg" alt="Угостить кофе"></a>

### Лицензия

**CC0 1.0 Universal**, общественное достояние. Делайте что угодно: копируйте, меняйте, добавляйте в сборки, публикуйте, продавайте. Разрешение и указание автора не нужны, но всегда приятны. См. [`LICENSE`](LICENSE).

<p align="center"><sub>Моды сделал <a href="https://github.com/litoxperaloca">litoxperaloca</a>, без связи с The Indie Stone. Project Zomboid принадлежит им, а каждый оригинальный мод — его автору.</sub></p>
