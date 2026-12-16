# Jason's House - A Post-Chapter 1 Safehouse

# MAJOR CHAPTER 1 SPOILERS!!! IF YOU HAVE NOT FINISHED CHAPTER 1, YOU SHOULD LEAVE NOW!

A GTA VI mod that keeps Jason's house on Key Lento the way it was before the fire at the end of Chapter 1, inside and out, for the rest of the game.

## Requirements
- GTA VI build 1.0.2.1
- [VISE](https://github.com/letilav0/VISE) with its Luau scripts plugin (vise-luau)

## Install
1. Copy `scripts\jasons_house_safehouse.luau` into your VISE `scripts` folder (the one next to `vise.ini`).
2. Start the game (or, if it's running, VISE loads the script by itself).
3. Go to the house. You should see `Jason house: outside restored` and `Jason house: inside restored` in `vise.log`.

## Uninstall / switch off
Delete the file, or open it and set `local ENABLED = false`. The mod never writes to your save, so the game's own house comes back.

## How it works
When you are within 300 m of the house, the script:
- turns off the burnt map groups (`ky_35_billionaire_house_fire`, aftermath, broken steps and roof) and turns on the whole house (`ky_35_billionaire_house_1`, fixed steps, completed roof);
- sets the 48 layers (entity sets) of the interior `ky35_hse_1_gfa_bespoke` to the Chapter 1 layout: 9 on, the rest off.

It checks every couple of seconds and only changes what differs.

## Known limits
- Missions at the house after Chapter 1 may expect the burnt or rebuilt house. If a mission or cutscene looks wrong there, set `ENABLED = false` for that mission.
- Install it after the end of Chapter 1, or switch it off while you play that ending, so the fire scene plays as written.
- Made for build 1.0.2.1; other builds may use different names or layers.

No game files are included.
