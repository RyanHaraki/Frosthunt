# Frosthunt

Hunt Utahraptors alone or with up to three friends in Frostpine Valley. The host runs the simulation.

## Play

Open the [latest release](https://github.com/RyanHaraki/Frosthunt/releases/latest) for Mac and Windows builds. Read the [field guide](Playtest.md) for controls, multiplayer setup and sound credits.

## Run from source

Use Godot 4.6.1 Standard. Import `Frosthunt/project.godot` in the project manager. Wait for the first asset import. Press F5 to launch the game.

To run a local hunt from the repository root, put Godot on your PATH and run these commands.

```sh
godot --headless --path Frosthunt --import
godot --path Frosthunt -- solo
```

## Export

Install the matching export templates. Run these commands from the repository root on macOS.

```sh
godot --headless --path Frosthunt --export-release Mac ../Frosthunt.app
godot --headless --path Frosthunt --export-release Windows ../Frosthunt.exe
```

Use the same build on all four computers. Use a trusted local network. The game has no account system or authentication.

## Project files

- [Frosthunt](Frosthunt) contains the game scripts, weapon profiles, imported asset settings and runtime assets.
- [Weapons.md](Weapons.md) explains how to add a weapon.
- The Blender files and preview media document earlier model and animation work. The Godot project contains the playable models.
