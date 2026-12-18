# Bridge Building (Roblox)

Snapshot exported from Roblox Studio (place 105064652171408).

- `src/` - every script as readable Luau, mirroring the Studio tree.
  `.server.luau` = Script, `.client.luau` = LocalScript, `.luau` = ModuleScript.
- `place/` - the objects of each service (map, GUIs, remotes, scripts) as binary `.rbxm`.
  `place/Terrain.rbxm` is a TerrainRegion; paste it with `workspace.Terrain:PasteRegion`
  at the corner cell in `terrain-corner.json` (stored as `Terrain.MaxExtents.Min`).

Notes:
- `src/` is for reading and editing; `place/` is a binary snapshot and does not update when `src/` changes.
- Edits made here must be copied back into Studio and playtested there.
- Service properties (e.g. Lighting settings) and game settings are not included.
- `BridgeWaveTest` is disabled in Studio.
