# Classic Radios

![Classic Radios](preview.png)

A Kronos mod for **Black Ops 7 Zombies** by lolaso293. Version 1.0.

Audio logs work like the radios of the older Zombies games: they stay in the map, they show no prompt, and you can play them as many times as you want.

## What it does

- **Replay them:** when an audio log ends, use it again. It never leaves its place, not even the first time you collect it.
- **The ones you already have come back:** the game leaves out the audio logs you collected in other matches. The mod puts them back where they belong.
- **No prompt:** the pickup card doesn't show on audio logs, so you have to find them. Reach and button are the game's own. Documents and artifacts keep their prompt.
- **Quest audio logs still need their quest:** the ones that appear during an Easter egg step appear at that step, as always.
- **Your progress counts:** new audio logs are saved to your intel as usual.

## Not included

Four audio logs have no radio of their own in the map, so they work as in the base game:

- Totenreich 6, 7 and 8 (the Richtofen Easter egg radio)
- Rex Infernus 3 (played from the piano)

## Installation

Download `classic_radios.zip` from the [latest release](https://github.com/lolaso293/classic_radios/releases/latest), unzip it, copy the `classic_radios` folder into `cod25\kronos\mods\` and start the game with Kronos.

## Co-op

Not tested in co-op yet.

- The host needs the mod for the radios to stay and replay.
- Each player needs it to hide their own prompt.

## Notes

- Tested in solo on Totenreich and Paradox Junction. The other maps haven't been fully tested.
- Kowakujo's main quest tapes keep the game's own behavior; only their prompt is hidden.

## Mod folder

```
classic_radios/
  mod.json
  scripts/zm_classic_radios.gsc
  lua/classic_radios_post.lua
```

## Credits

Thanks to Sunn, whose Song Replay mod documents the Kronos local variable issue this mod works around.
