# Wakatobi Pixel Art Pipeline (`tools/pixel_pipeline`)

All grid-locked 2D pixel art in Wakatobi uses the **Wakatobi Master Palette** (`wakatobi_palette.json` / `wakatobi_palette.gpl`), sampled directly from `Wakatobi-MC.png`, `Bay.png`, `rumah_1..4.png`, `Tileset.tres`, `kasuami.png`, `sup_parende.png`, and `ikan_kakatua.png`.

- **LibreSprite Source Files (`.ase`):** `assets/textures/characters/sources/`
- **Godot-Ready NPC SpriteSheets (`$` prefix, `72×128`, `24×32`/frame):** `assets/textures/characters/$npc_*.png`
- **MCP & CLI Engine:** `C:\NewOS\Project\GameDev\AI-Tools\LibreSpriteMCP\`
- **Manual Workflow:** Edit `.ase` files using `C:\NewOS\Project\GameDev\AI-Tools\LibreSpriteMCP\open_in_libresprite.bat` (preloads `wakatobi_palette.gpl`), then export to `assets/textures/characters/$npc_*.png` via `cli.py export-sheet`.
