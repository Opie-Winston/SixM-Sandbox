# SixM Sandbox

**Opie Winston’s Save-Free Sandbox Prototype**

SixM Sandbox is an experimental Windows launcher and local test project for starting GTA VI in free roam without loading a Story Mode save. It keeps the offline sandbox profile separate from campaign data. Its goal is a repeatable startup and recovery flow that can later be tested with ReVIvedMP’s experimental Join and Host mode.

This standalone repository contains the launcher source, build fingerprints, and test instructions. The experimental runtime executables and matching runtime source are not distributed here. A stock runtime cannot run the prototype. Bring your own compatible game build and the matching experimental runtime. The [ReVIvedMP fork write-up](https://github.com/Opie-Winston/ReVIved-MP/blob/main/docs/Save-Free-Sandbox.md) records the related work and multiplayer test plan.

## Current status

| Feature | Local test result |
| --- | --- |
| Save-free startup | Reached free roam on the reference setup without loading a campaign slot. |
| Maps | Both the in-game map and the full pause-menu map worked on the map baseline. |
| Repeat terms prompt | Stopped repeating when the same locally initialized sandbox profile was carried forward. The launcher does not answer consent prompts. |
| Account Picker | Still requires confirmation. A direct skip without simulated input remains open. |
| Death recovery | Verified locally | The safe-return build recovered the player after death during the 720p test. Repeat the check on the newest build. |
| Arrest recovery | Updated candidate | BUSTED still blocked recovery in the last test. The new build repeats arrest cleanup after relocating the player. This revision still needs an in-game test. |
| ReVIvedMP multiplayer | Join, Host, and respawn synchronization with two clients remain to be validated. |

## Prerequisites

- Windows and PowerShell 7. Run the launcher with `pwsh.exe`.
- Your own compatible Xbox Series game build. The reference build is **1.0.2.1**. Keep its files together and identify `game_scarlett_master.exe`.
- A separate Windows Larp installation with its normal runtime libraries and shader cache. The map baseline was tested with the **v1.3.1 Windows AMD** package. That is the reference system. Compatibility with other GPUs and packages requires testing.
- An experimental runtime that implements `--sandbox`. Use the exact corresponding executable for the mode below.

| Mode | Runtime SHA-256 |
| --- | --- |
| MapBaseline | `177CBD36C696A27C36BA0200BAC8768408BCB9600CBFCFAF03276DCE795F526D` |
| Recovery | `284C4C41969D2B4ECEDD94AFA16923358EDB033F5811BB66C408A13369AA3BC5` |

## Set up the test

1. Download or clone this repository into a folder of its own. Keep your normal game launcher and campaign installation available.
2. Extract the full compatibility package into a separate folder. The examples use `E:\Sandbox\Larp`. Keep its `bin`, dependencies, and `cache` together.
3. For the **map baseline**, place the compatible experimental executable inside that installation’s `bin` folder. Verify its SHA-256 against the table. For the **recovery test**, use the separate runtime directory described below.
4. Run the PowerShell commands from this repository folder. Replace the example paths with your own. The game build folder can be on a different drive. The script supplies the full game path directly.

### Reference startup and map test

~~~powershell
pwsh -NoProfile -File .\Start-Sandbox.ps1 -Mode MapBaseline `
  -LarpRoot 'E:\Sandbox\Larp' `
  -GameExe 'E:\Game\game_scarlett_master.exe' `
  -RuntimeExe 'E:\Sandbox\Larp\bin\larp-freeroam-test.exe'
~~~

Wait for shader loading and choose **Player** if the Account Picker appears. Once outside, wait at least 30 seconds and check that no mission begins. Check the minimap in play, then open the full map from the pause menu. The reference setup used Series S, 1080p, the existing shader cache, and the baseline graphics configuration. The numerical 1000 FPS setting is a cap, not a measured frame rate.

### Offline profile and campaign isolation

Every run gets its own data directory under `sixm-sandbox`. After a normal exit with a saved local profile, the launcher records that run. On the next start it can reuse only the local player profile container, the profile settings container, and `storage/settings/settings.xml`. It leaves campaign slots such as `SARC*` behind. It never reads the normal campaign data directory. The allowlist currently matches the reference offline profile layout and title ID. Use `-FreshProfile` for a clean comparison. A genuinely new profile can still show first-run prompts.

### Death and arrest recovery test

Keep the recovery executable in its own runtime `bin` folder with the runtime support libraries it needs. Do not put the OptiScaler `dxgi.dll` proxy beside that executable. The recovery recipe uses the game's own upscaler at 1080p with a 60 FPS cap and frame generation off. It uses a separate pipeline cache and records Direct3D device-loss details. A previous startup crash occurred during graphics initialization before the recovery feature ran. This setup isolates that proxy from the test.

~~~powershell
pwsh -NoProfile -File .\Start-Sandbox.ps1 -Mode Recovery `
  -LarpRoot 'E:\Sandbox\Larp' `
  -GameExe 'E:\Game\game_scarlett_master.exe' `
  -RuntimeExe 'E:\Sandbox\Recovery\bin\larp-freeroam-safe-arrest.exe'
~~~

Once you reach free roam, test death and arrest in separate launches. Wait about ten seconds after each event. A passing result means you regain movement and camera control, can open the full pause map, and remain in free roam. If the game hangs, record whether the death or BUSTED screen stayed visible, whether the screen faded, and what the last recovery message in the log said. Before testing, stand on safe ground without a wanted level, then walk at least 35 metres to a second clear spot. The runtime can use the farther of two recorded safe points when returning the player.

## How startup works

The launcher validates the runtime by hash, selects Series S, and passes `--sandbox -- -skipToIIS`. The modified runtime’s free-roam hook uses direct startup and a broad story-script hold. Intro movie skipping is separate from the Account Picker. The launcher isolates game data and keeps the working shader cache in place. External mods are disabled in these offline tests.

The recovery mode enables `FATALITY_FREEROAM_RECOVERY=1`. It gives normal recovery five seconds before attempting a fallback. The newer candidate retains a detected arrest through the BUSTED fade, then attempts to reset the arrest state and restore control. After relocation, the latest revision clears wanted level, arrest state, and lingering tasks again at the safe point. This is distinct from recovery after death. The fallback should be checked on repeated events and does not establish a multiplayer respawn contract.

## ReVIvedMP integration

[ReVIvedMP 0.1.134](https://github.com/ReVIvedMP/ReVIved-MP/releases/tag/v0.1.134) introduced an experimental save-free option for Join and Host. First verify the offline sandbox baseline. Then test in the official launcher with a private server and matching client versions. Use separate offline profiles and exclude campaign slots on both machines. Confirm that both players can spawn, move and open the map. Repeat death and arrest and check that the other client sees the recovered player return without a reconnect or duplicate character. These checks are pending for this prototype.

## Report a test result

Each run prints its folder and writes `play.log` and `play.log.err`. Report the mode, GPU and driver, game build, runtime hash, and what happened at the Account Picker, in free roam, and after death or arrest. Include only the relevant log lines and remove account names or local paths before sharing. Do not post game files, saves, or personal profile data.

## License and credits

The launcher is released under the [GNU GPL v3.0](LICENSE). The runtime hook is based on Fatality, and the offline profile handling takes inspiration from [VI:MP](https://github.com/VI-MP/VI-MP). SixM Sandbox is an independent community prototype. It contains no Rockstar game files.
