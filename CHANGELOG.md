# Changelog

All notable changes to **LX Taxi Driver**.

## v0.3.2

Two warnings gone from `console.txt`. Nothing changes in the game.

### Fixed

- The "Price of the rides (%)" option had an unescaped percent sign.
- The mod asked for the game's walking action by a file name that does not exist.

## v0.3.1

Gets along with the companion mods. Tested only outside the game.

### Fixed

- The gunner no longer shoots companions from other mods that use a zombie body: Stay With Me, Girlfriend Mod, Theodore and the rest of Family Core, and A-Life. If one of them is the closest, he looks for the next real zombie.
- F7 no longer clashes. If another mod already uses it, the wheel moves to the first free key (F8, F9, End, Home or Insert) and a message tells you which one. A key you chose yourself is never changed.
- In the Extraction Mode hideout, the gunner and the mercenaries stay in the car. That mod removes anyone with a zombie body from there, so they vanished.

## v0.3.0

### Added

- **TaxiDriver wheel**: a radial menu with everything the taxi can do. Open it from the emote wheel, from the vehicle wheel, or with F7. What you can't do right now is greyed out and says why.
- **New destinations**: the other players on the screen and your teammates (the taxi follows them if they move), the nearest police station, hospital, gun store and nine other kinds of place, and back to where you got in.
- **Fares**: a taximeter counts tokens per ride and per kilometre. You pay with your things; each one is worth some tokens. Anything you overpay is kept for the next ride.
- **Trunk**: the driver sells a gun, ammo, medicine and food from it.
- **Three kinds of taxi**: regular, with a gunner, and a van with two mercenaries who walk to you and bring you back. The last two need Bandits 2.
- If you don't pay, the driver warns you twice and then gets out with a double-barrelled shotgun. You can also betray him, and he is much better at it. Both need Bandits 2.
- The taxi uses fuel. With little left, it stops and the driver pours in a jerrycan.
- A small meter at the top of each player's screen, which each player can hide.
- Options for the price, the meter and the key.

### Changed

- A new destination no longer makes the taxi stop first, unless it has to turn around.
- The trunk belongs to the driver. What you leave on the seats is still put on the ground before he goes.
- The driver's messages sit lower, below the radial menus.

## v0.2.0

### Added

- Call the taxi from any radio: walkie-talkies, home radios, ham radios, army radios, and loose radio transmitters and receivers.
- It also works on radios on the floor, in a container next to you, or standing in the world. You walk to the ones that are out of reach.

### Changed

- A radio plugged into the mains only needs to be on; it no longer has to have a battery.
- With several radios selected, the menu uses the one that works.

## v0.1.0

First version. Not yet published.

- Call a taxi from any walkie-talkie, with an ETA based on the road distance.
- It drives to you, lets everyone get in and takes you to any of the 12 towns by the shortest road.
- Context and radial menus for keyboard and gamepad, on each player's half in split-screen.
- Options for speed, pick-up distance, waiting time, walkie-talkie power and the shortcut past blocked roads.
