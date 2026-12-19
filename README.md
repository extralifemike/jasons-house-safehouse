# Jason's House - A Post-Chapter 1 Safehouse

# MAJOR CHAPTER 1 SPOILERS!!! IF YOU HAVE NOT FINISHED CHAPTER 1, YOU SHOULD LEAVE NOW!

A GTA VI mod that gives Jason his house on Key Lento back after Chapter 1: the house as it was before the fire, inside and out, **and working as a real safehouse again**. The game's own map icon, bed (Jason gets in and sleeps), wardrobe, shower and the rest all work, the way they do in Chapter 1.

New in v1.3: **no save editor needed.** The safehouse tool now brings its own small save packer (`jh-savepack.exe`, 11 KB), so there is nothing else to download.

v1.2: the real safehouse. A small tool marks the house as Jason's in your save, so the game itself switches the safehouse back on. The mod's own SLEEP and WARDROBE prompts from v1.1 are now only a fallback.

## Requirements
- GTA VI build 1.0.2.1 on VODKA
- [VISE](https://github.com/letilav0/VISE) with its Luau scripts plugin (vise-luau)
- Optional: the GTA VI disc golf mod (its spawner plugin and basket model) to get a disc golf basket and a disc in the yard.

## Install
1. Unzip `jasons-house-safehouse-v1.3.zip` into your VODKA folder (the one with `vise.ini`). You get:
   - `scripts\jasons_house_safehouse.luau`: the mod
   - `JasonsHouse-Tools\Own-JasonsHouse.bat`, `Own-JasonsHouse.ps1` and `jh-savepack.exe`: the safehouse tool
2. Close the game. Double-click `JasonsHouse-Tools\Own-JasonsHouse.bat`.
   - It finds your saves and the game by itself (or asks for them).
   - The list marks the saves that already have the house with `[has the house]`. Saves from Chapter 1 always show it, because the house is still Jason's there.
   - Pick the save to give Jason his house. Each save is listed with its slot name (for example `SARC0015`). When the game starts it loads your newest save, often the autosave, so either pick that one or load the save you picked from the Load menu.
   - It backs up **all** your saves to `Documents\JasonsHouse-backups` first, then writes the changed save as a new version next to the old one.
3. Start the game and load **that** save. Go to the house.

If you pick a save that already has the house, the tool says so and changes nothing. You can run it again on any save at any time.

From then on the game keeps the house as Jason's in every save you make from that game.

## What the safehouse tool changes
Only two things in the save you pick, both copied from how every Chapter 1 save has them:
- Jason's house as an owned property in the inventory (property `0x85e736e9` under `property_storage`, with its parking container and garage).
- The house's estate entry (`0x4fdf20e8`) switched on.

It decrypts and re-encrypts the save with `jh-savepack.exe`, using your own game files (no keys are included), reads the result back to check it, and only then writes it. If anything doesn't check out it stops and writes nothing.

**If Windows or your antivirus warns about `jh-savepack.exe`:** it is small, new and unsigned, and it loads your game's own file into memory to use the game's save encryption, which some antivirus programs treat as suspicious. Its full source is in `JasonsHouse-Tools/source`, so you can read it or build it yourself.

**Undo:** delete the new version folder it names (for example `...\SARC0012~...\v3`; the old `v2` is still there), or put back the backup from `Documents\JasonsHouse-backups`.

## Settings (top of `scripts\jasons_house_safehouse.luau`)
- `ENABLED`: `false` switches the mod off.
- `OWN_PROMPTS`, `OWN_MAP_ICON`: fallback for a save where the house is **not** owned. Set both to `true` to get the v1.1 features instead: a SLEEP prompt (clock +8 hours), a WARDROBE prompt (3 outfits kept in your save; needs `game_ui.luau` in `scripts\lib`) and a safehouse icon. Leave them `false` with the safehouse tool, or you get two of everything.
- `YARD_DISC_GOLF`: `false` leaves out the basket and disc.

## How it works
When you are within 300 m of the house, the script:
- turns off the burnt map groups (`ky_35_billionaire_house_fire`, aftermath, broken steps and roof) and turns on the whole house (`ky_35_billionaire_house_1`, fixed steps, completed roof);
- sets the 48 layers (entity sets) of the interior `ky35_hse_1_gfa_bespoke` to the Chapter 1 layout: 9 on, the rest off.

It checks every couple of seconds and only changes what differs. Everything you can use in the house comes from the game's own real-estate system, which runs because the save says Jason owns the house.

## Known limits
- The roof-repair ladder from the early optional mission is still on the side of the house.
- Missions at the house after Chapter 1 may expect the burnt or rebuilt house. If a mission or cutscene looks wrong there, set `ENABLED = false` for that mission.
- The bed and the shower only work for Jason. Lucia can visit and use the wardrobe.
- The couch can't be sat on.
- Install it after the end of Chapter 1, or switch it off while you play that ending, so the fire scene plays as written.
- Made for build 1.0.2.1; other builds may use different names, layers or save layouts.

No game files are included.

## Credits
- [VISE](https://github.com/letilav0/VISE) by letilav0.
- `jh-savepack.exe` is a C port of the save packer (`engine/xbox_crypt.py`) from [GTA6SaveEditor, Xbox (VODKA) edition](https://github.com/quzopl/astraxo-gta6-save-editor), based on Astra XO by JazzBuzz and Save Garage by NotHGM. Like the original it is licensed under the GNU GPL v3.0 (`JasonsHouse-Tools/LICENSE-GPL-3.0.txt`); its source is in `JasonsHouse-Tools/source`. It is not Astra XO and is not affiliated with it.
- The owned-property layout follows Save Garage's research.
