# Pullex Example

A demo app for the [pullex](https://pub.dev/packages/pullex) package. Run it on Android, on iOS or in a browser:

```bash
cd example
flutter run            # a connected phone, simulator or emulator
flutter run -d chrome  # the web
```

Building the example for Android needs Flutter 3.47 or later (checked with 3.47.9 and 3.50.3). The package itself supports Flutter 3.27 and later.

## The screens

Each example is one independent screen that you can copy into your project:

| Example | Shows | Folder | Address |
|---|---|---|---|
| Base Header | `BaseHeader`, a failed refresh | `lib/ui/base_header/` | `/base-header` |
| Load More | `BaseHeader` with load more | `lib/ui/load_more_base_header/` | `/load-more` |
| Material | `MaterialHeader` and `WaterDropMaterialHeader` | `lib/ui/material_header/` | `/material-header` |
| Water Drop | `WaterDropHeader` | `lib/ui/water_drop_header/` | `/water-drop` |
| Stretch | `StretchCircleHeader` and its options | `lib/ui/stretch_header/` | `/stretch-header` |
| Two Level | `TwoLevelHeader` with a second screen behind the list | `lib/ui/two_level_refresh/` | `/two-level` |
| Custom | `CustomHeader` that follows the pull and the status | `lib/ui/custom_header/` | `/custom-header` |

Pull a list down with a finger or the mouse, or press the Refresh button in the app bar. In a browser, a mouse wheel or a trackpad scroll cannot pull a list past its top.

## The app around them

`lib/demo/` holds the list of examples, the controls and the addresses. The screens don't depend on it, so you don't need it in your project.

To translate the headers and footers in your app, add `PullexLocalizations.delegate` to `localizationsDelegates`. The demo has its own delegate instead, in `lib/demo/device_language.dart`, because its pages are in English while the headers and footers show the language of your device.

In a browser, the address holds the example and its settings, so a link opens the same example with the same settings. For example, `/#/two-level?theme=dark&platform=android` opens the Two Level example in the dark theme with Android scrolling:

| Setting | Values |
|---|---|
| `theme` | `light`, `dark` |
| `dir` | `ltr`, `rtl` |
| `platform` | `ios`, `android` |
| `textScale` | from `1` to `2` |

A setting that is not in the address follows your device.

---

Crafted with ❤️ by [DriveCode](https://drivecode.ai)
