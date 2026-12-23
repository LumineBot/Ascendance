# Ascendance backport

Backports content from the *Monster Hunter Wilds: Ascendance* beta client to the base game as a REFramework mod.  

> [!CAUTION]
> Use this mod at your own risk without any guarantee of any kind.  
> Please refrain from playing this in public multiplayer as it may ruin other people session.

> [!IMPORTANT]
> This mod is still heavily work in progress and may contains bug.  
> Please check the [existing open issues](https://github.com/LumineBot/Ascendance-Backport/issues?q=is%3Aissue+state%3Aopen) before [filing a bug report](https://github.com/LumineBot/Ascendance-Backport/issues/new?template=1_bug_report.yml).

## Features

The following has been fully or partially backported:

- Boost Bracer system.
- All weapons new and updated moveset.
- Seikret gliding.
- Quality of Life.
- Game options.

> [!NOTE]
> Light Bowgun and Heavy Bowgun magazines and compressed ammo's availability are added by the mod based on the pattern observed in the beta client. 
> This is because the beta client does not include such data apart from the playable weapons.
>
> Multiplayer is work to certain extent. See [#8](https://github.com/LumineBot/Ascendance-Backport/issues/8).

> [!NOTE]
> If this mod affect your game performance, change Garbage Collection Type from `Full` to `Step` in REFramework → ScriptRunner.
> See [#33](https://github.com/LumineBot/Ascendance-Backport/issues/33).

## Install

- Install [REFramework](https://github.com/praydog/REFramework/releases) (Select _MHWILDS.zip_) and make sure the Loose File Loader is enabled (press _Insert_ key to toggle REFramework menu inside the game).
- Download the latest release [here](https://github.com/LumineBot/Ascendance/releases/latest) (Select _Source code (zip)_) or download the dev release [here](https://github.com/LumineBot/Ascendance/archive/refs/heads/main.zip). Alternatively, clone the repository.
  - This mod scope is huge and likely not work along with other mods. Please uninstall other mods first.
  - It is highly recommended to cleanly uninstall the mod if you are updating from previous version. See the uninstall instruction below.
- Extract the content and copy the `natives` and `reframework` folders into the base game folder (`MonsterHunterWilds`), merge the folders if prompted.
- Settings are under *Script Generated UI → Ascendance* in the REFramework menu. Make sure it is enabled.

Alternatively, use [Fluffy Mod Manager](https://www.fluffyquack.com/) to install/uninstall the mod if you prefer it.  
Tested with Game Ver. 1.043.00.00 and [REFramework Nightly 01470](https://github.com/praydog/REFramework-nightly/releases/tag/nightly-01470-dc8a6f97ff939b69c6605fb3d76cbfeb9b72d0fd). The mod may or may not break with other version.

## Uninstall

Delete the files listed in `ascendance_files.txt` from the game folder, along with
`reframework/data/ascendance.json`.

Alternatively, Disable the mod from *Script Generated UI → Ascendance* in the REFramework menu, or turn off the REFramework completely to disable all mods.

## Controls

| Action | Input |
| --- | --- |
| Boost on | L3 + R3 together (keyboard: `G`) |
| Boost Action | hold R1, press Triangle + Circle (keyboard: `Z`) |
| Boost Trigger | R1 while the boost bracer sparkles and Boost is off |

Boost has no manual off in the beta: it ends when its timer runs out.  
These buttons can be re-mapped from the REFramework menu: *Script Generated UI → Ascendance*.

While riding a Seikret in the air, press R2 (`Space`) to start or stop gliding. Hold R1 (`Left Shift`) or press L3 to accelerate, then steer in the opposite direction for a quick turn. Press ○ (right mouse button) to flap and gain height.

You can change auto-glide and accelerated gliding in the game's Seikret Controls. The updraft setting only applies in areas with updrafts.

## Contributing

Please note that the repository is strictly for backporting Ascendance beta content as accurate and usable as possible.  
Therefore, please refrain from raising a pull request to add or implement arbitrary content or content from other series.  

## License

Public domain.
