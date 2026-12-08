# Pullex 🚀

A flexible **Pull-To-Refresh** & **Load-More** widget for Flutter.  
Forked from [flutter_pulltorefresh](https://github.com/xxzj990-game/flutter_pulltorefresh) and updated for **Flutter 3 & Dart 3**, with null safety and built-in localizations.

---

## ✨ What's New in 1.1.0

- Fixes in refresh and load-more state handling: switching or re-keying a `RefreshController`, calls made after the refresher is disposed, `initialRefreshStatus`, `requestRefresh()` / `requestLoading()` on slow frames, and two-level header transitions
- `MaterialHeader` works under `CupertinoApp` and `WidgetsApp`
- `WaterDropHeader` no longer overflows at large text scales
- Minimum supported versions are now Dart 3.6 and Flutter 3.27

See the [CHANGELOG](CHANGELOG.md) for the full list.

---

### 🔁 Migration from `PullexRefreshController` → `RefreshController`
⚠️ In **v1.0.1** the class **`PullexRefreshController`** was renamed to **`RefreshController`**.

### ❌ Before
```dart
final controller = PullexRefreshController();
```
### ✅ After
```dart
final controller = RefreshController();
```
> 💡 **Tip:** Only the class name changed; the controller API and behavior are the same.

---

## ⚙️ Features

- ✅ Null-safe, written for Flutter 3 and Dart 3
- ✅ Ready-to-use headers:
    - `BaseHeader`
    - `MaterialHeader`
    - `WaterDropMaterialHeader`
    - `WaterDropHeader`
    - `StretchHeader`
    - `StretchCircleHeader`
    - `TwoLevelHeader`
    - `CustomHeader`
- ✅ Ready-to-use footers: `BaseFooter`, `CustomFooter`
- ✅ `HeaderLinkProxy` / `FooterLinkProxy` for indicators placed outside the scroll view
- ✅ `RefreshConfiguration` for shared defaults in a subtree
- ✅ 12 built-in localizations
- ✅ No dependencies other than the Flutter SDK

---

## 📋 Requirements

- Dart 3.6 or later
- Flutter 3.27 or later

---

## 📦 Installation

Add to your `pubspec.yaml`:

```yaml
dependencies:
  pullex: ^1.1.0
```

## 🧩 Basic Usage
```dart
import 'package:pullex/pullex.dart';

final controller = RefreshController();

PullexRefresh(
  controller: controller,
  enablePullDown: true,
  enablePullUp: true,
  header: const MaterialHeader(),
  onRefresh: () async {
    // your refresh logic
    controller.refreshCompleted();
  },
  onLoading: () async {
    // your load more logic
    controller.loadComplete();
  },
  child: ListView.builder(
    itemCount: 30,
    itemBuilder: (_, i) => ListTile(title: Text('Item $i')),
  ),
);
```

Call `controller.dispose()` when the widget that owns the controller is disposed.

---

## 🖼️ Examples

| Base Header | Custom Header | Load More Base Header | Material Header |
|-------------|---------------|----------------------|-----------------|
| ![Base Header](https://raw.githubusercontent.com/drivecode-team/pullex/main/assets/gif/base_header.gif) | ![Custom Header](https://raw.githubusercontent.com/drivecode-team/pullex/main/assets/gif/custom_header.gif) | ![Load More Base Header](https://raw.githubusercontent.com/drivecode-team/pullex/main/assets/gif/load_more_base_header.gif) | ![Material Header](https://raw.githubusercontent.com/drivecode-team/pullex/main/assets/gif/material_header.gif) |

| Stretch Circle Header | Two Level Refresh | Water Drop Header |  |
|-----------------------|-------------------|-------------------|--|
| ![Stretch Header](https://raw.githubusercontent.com/drivecode-team/pullex/main/assets/gif/stretch_header.gif) | ![Two Level Refresh](https://raw.githubusercontent.com/drivecode-team/pullex/main/assets/gif/two_level_refresh.gif) | ![Water Drop Header](https://raw.githubusercontent.com/drivecode-team/pullex/main/assets/gif/water_drop_header.gif) |  |

---

## 🌍 Localization

Pullex supports 12 languages out of the box:

| Language | Code |
|----------|------|
| English  | en   |
| Chinese  | zh   |
| French   | fr   |
| Ukrainian| uk   |
| Italian  | it   |
| Japanese | ja   |
| German   | de   |
| Spanish  | es   |
| Dutch    | nl   |
| Swedish  | sv   |
| Portuguese (Brazil) | pt   |
| Korean   | ko   |

### Setup localization:

`PullexLocalizations.delegate` comes from `pullex`; the `Global*` delegates come from the `flutter_localizations` package.

```dart
MaterialApp(
  localizationsDelegates: [
    PullexLocalizations.delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
  ],
  supportedLocales: [
    const Locale('en'),
    const Locale('uk'),
    const Locale('fr'),
    const Locale('de'),
    const Locale('es'),
    const Locale('pt'),
    const Locale('it'),
    const Locale('nl'),
    const Locale('sv'),
    const Locale('ko'),
    const Locale('ja'),
    const Locale('zh'),
  ],
)
```

---

## 🚚 Migration from `flutter_pulltorefresh`

Pullex is a maintained fork of `flutter_pulltorefresh`. The main renames:

| `flutter_pulltorefresh` | `pullex` |
|-------------------------|----------|
| `SmartRefresher` | `PullexRefresh` |
| `ClassicHeader` / `ClassicFooter` | `BaseHeader` / `BaseFooter` |
| `MaterialClassicHeader` | `MaterialHeader` |
| `LinkHeader` / `LinkFooter` | `HeaderLinkProxy` / `FooterLinkProxy` |
| `RefreshLocalizations` | `PullexLocalizations` |
| Enum values in `UpperCamelCase` (`RefreshStyle.Follow`) | `lowerCamelCase` (`RefreshStyle.follow`) |

---

## 📌 Example Project

You can find a complete example in:

```
example/lib/ui/
```

Each header type has a dedicated example:

```
ui/base_header/base_header_example.dart
ui/custom_header/custom_header_example.dart
ui/load_more_base_header/load_more_base_header_example.dart
ui/material_header/material_header_example.dart
ui/stretch_header/stretch_header_example.dart
ui/two_level_refresh/two_level_refresh_example.dart
ui/water_drop_header/water_drop_header_example.dart
```

Run:

```bash
cd example
flutter run
```

---

## ❤️ Contributing

Contributions are welcome!  
Feel free to open issues or submit PRs to improve **Pullex**.

---

## 📜 License

MIT License — based on [flutter_pulltorefresh](https://github.com/xxzj990-game/flutter_pulltorefresh)  
by **Jpeng**

---

**Pullex — built for modern Flutter 🚀**  
Crafted with ❤️ by **Drivecode Team**

