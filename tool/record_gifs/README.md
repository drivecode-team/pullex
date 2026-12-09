# README GIF recorder

Records the GIFs in `assets/gif/` from the real pullex widgets. Each scene in
`record_gifs_test.dart` is a widget test that drives a scripted pull, saves
every frame at 30 fps as a PNG under `build/record_gifs/<scene>/`, and the
script turns each frame folder into `assets/gif/<scene>.gif` with ffmpeg.

## Requirements

- macOS with the Flutter SDK, whose cache provides the Roboto and
  MaterialIcons fonts that the goldens use (`flutter precache` if missing).
- `ffmpeg` on the `PATH`.

## Usage

From the package root:

```bash
tool/record_gifs/record_gifs.sh                      # every scene
tool/record_gifs/record_gifs.sh base_header two_level_refresh
```

Set `FLUTTER` or `FFMPEG` to use binaries that are not on the `PATH`.

The scenes are tagged `gif` and live outside `test/`, so a plain
`flutter test` never runs them. The folder is listed in `.pubignore`, and the
GIFs are never part of the published package.
