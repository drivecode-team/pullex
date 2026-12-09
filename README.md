# Pullex 🚀

A flexible **Pull-To-Refresh** & **Load-More** widget for Flutter.  
Forked from [flutter_pulltorefresh](https://github.com/xxzj990-game/flutter_pulltorefresh) and updated for **Flutter 3 & Dart 3**, with null safety and built-in localizations.

---

## ✨ What's New in 1.1.0

- `onRefreshAsync` and `onLoadingAsync`: return a `Future` and the header and footer complete or fail on their own (see Async Callbacks below)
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

## ⏳ Async Callbacks

`onRefreshAsync` and `onLoadingAsync` take a callback that returns a `Future`. The header and footer complete or fail on their own when it settles, so there is no `refreshCompleted()` to forget:

```dart
PullexRefresh(
  controller: _controller,
  enablePullUp: true,
  onRefreshAsync: () async {
    final items = await _repository.fetchFirstPage();
    if (!mounted) return;
    setState(() => _items = items);
  },
  onLoadingAsync: () async {
    final page = await _repository.fetchNextPage();
    if (!mounted) return;
    setState(() => _items.addAll(page));
    if (page.isEmpty) _controller.loadNoData();
  },
  child: ListView.builder(
    itemCount: _items.length,
    itemBuilder: (context, i) => ListTile(title: Text(_items[i])),
  ),
)
```

### How the result is decided

- A value completes the refresh; for loading, it returns the footer to idle.
- An error fails the header or footer. An `Exception` fails it quietly; any other error is also reported to `FlutterError.onError`.
- Controller calls made while the Future is pending take precedence: `refreshCompleted()`, `refreshFailed()` and `refreshToIdle()` for the header, `loadComplete()`, `loadFailed()` and `loadNoData()` for the footer. Call `loadNoData()` before the Future completes to show "no more data".
- Once a controller call has decided the result, or the header or footer is removed, the Future's outcome changes nothing, but an error that is not an `Exception` is still reported.
- An exception you catch without rethrowing it or calling `refreshFailed()` counts as success: the refresh completes.
- A Future that never completes keeps the header refreshing; see Limiting the wait below.
- Pass either `onRefresh` or `onRefreshAsync`, not both (the same for loading). Debug builds fail an assert.

### Migrating from `onRefresh`

Before:

```dart
onRefresh: () async {
  try {
    final items = await _repository.fetchFirstPage();
    setState(() => _items = items);
    _controller.refreshCompleted();
  } catch (_) {
    _controller.refreshFailed();
  }
},
```

After: rename the parameter and drop the manual calls and the `try`:

```dart
onRefreshAsync: () async {
  final items = await _repository.fetchFirstPage();
  if (!mounted) return;
  setState(() => _items = items);
},
```

For loading, rename `onLoading` to `onLoadingAsync`, drop `loadComplete()` and `loadFailed()`, and keep `loadNoData()` for the last page. Because controller calls still win, you can migrate step by step: a leftover `refreshFailed()` in a `catch` still shows failed. Remove a `refreshCompleted()` in `finally` or `whenComplete` first, since it reports success when the request fails.

Await everything the refresh depends on. `() async { _repository.fetchFirstPage(); }` compiles, but the header completes before the data arrives and an error from `fetchFirstPage()` does not fail it. The `unawaited_futures` lint catches this. It is not part of `package:lints` or `flutter_lints`, so enable it in `analysis_options.yaml`:

```yaml
linter:
  rules:
    - unawaited_futures
```

### Showing the failure

`MaterialHeader`, the default header everywhere except iOS, looks the same when a refresh fails as when it completes, and an `Exception` is not reported. To tell the user, catch the exception, show a message and rethrow, so the header still ends in the failed state:

```dart
onRefreshAsync: () async {
  try {
    final items = await _repository.fetchFirstPage();
    if (!mounted) return;
    setState(() => _items = items);
  } on Exception {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not refresh')),
      );
    }
    rethrow;
  }
},
```

Without `rethrow` the refresh completes.

### Limiting the wait

pullex has no timeout of its own. Bound the request with `Future.timeout`:

```dart
onRefreshAsync: () async {
  final items = await _repository
      .fetchFirstPage()
      .timeout(const Duration(seconds: 15));
  if (!mounted) return;
  setState(() => _items = items);
},
```

`TimeoutException` is an `Exception`, so after 15 seconds the header fails quietly. `timeout` stops the waiting, not the request.

### Bloc and other event-driven state

Adding an event returns at once, so a callback that only adds an event would complete the header before the data arrives. Let the event carry a `Completer` and have the handler settle it:

```dart
import 'dart:async'; // Completer

class FeedRefreshed extends FeedEvent {
  const FeedRefreshed([this.done]);

  final Completer<void>? done;
}

// In the FeedBloc constructor:
on<FeedRefreshed>((event, emit) async {
  final done = event.done;
  try {
    emit(state.copyWith(isRefreshing: true, hasError: false));
    final items = await _repository.fetchFirstPage();
    done?.complete();
    emit(FeedState(items: items));
  } catch (error, stack) {
    if (done != null && !done.isCompleted) done.completeError(error, stack);
    emit(state.copyWith(isRefreshing: false, hasError: true));
  }
});

// In the widget:
onRefreshAsync: () {
  final done = Completer<void>();
  context.read<FeedBloc>().add(FeedRefreshed(done));
  return done.future.timeout(const Duration(seconds: 15));
},
```

The Future settles with this refresh only: states from other events, such as load more, do not end it, and it works even if the bloc is already loading. The handler completes the `Completer` before it emits, so the Future settles even if the bloc was closed and `emit` throws. An `Exception` from the handler fails the header quietly; any other error is also reported. The `timeout` is a safety net for a handler that never settles the `Completer`: the header stops, but the bloc may still be loading, so put the working timeout on the request inside the handler.

If you cannot change the event, wait on the state stream instead:

```dart
onRefreshAsync: () async {
  final bloc = context.read<FeedBloc>();
  final settled = bloc.stream
      .skipWhile((state) => !state.isRefreshing)
      .firstWhere((state) => !state.isRefreshing, orElse: () => bloc.state)
      .timeout(const Duration(seconds: 15));
  bloc.add(const FeedRefreshed());
  final state = await settled;
  if (!mounted) return;
  if (state.hasError) _controller.refreshFailed();
},
```

The stream is listened to before `add`, so the loading state is not missed, and `orElse` covers a bloc that closes with its screen. This only works if the loading state of this refresh differs from the current state: Bloc drops a state equal to the current one, so if the bloc is already loading, the stream never shows this refresh's loading state, the result is skipped, and the header fails at the timeout although the data arrived. Give the loading state something unique, such as a request id. This variant also reports no errors: the callback sees only `hasError`, so every handler error ends as a quiet failure.

---

## 🖼️ Examples

| Base Header | Custom Header | Load More Base Header | Material Header |
|-------------|---------------|----------------------|-----------------|
| ![Base Header](https://raw.githubusercontent.com/drivecode-team/pullex/main/assets/gif/base_header.gif) | ![Custom Header](https://raw.githubusercontent.com/drivecode-team/pullex/main/assets/gif/custom_header.gif) | ![Load More Base Header](https://raw.githubusercontent.com/drivecode-team/pullex/main/assets/gif/load_more_base_header.gif) | ![Material Header](https://raw.githubusercontent.com/drivecode-team/pullex/main/assets/gif/material_header.gif) |

| Stretch Circle Header | Two Level Refresh | Water Drop Header | Failed Refresh |
|-----------------------|-------------------|-------------------|----------------|
| ![Stretch Header](https://raw.githubusercontent.com/drivecode-team/pullex/main/assets/gif/stretch_header.gif) | ![Two Level Refresh](https://raw.githubusercontent.com/drivecode-team/pullex/main/assets/gif/two_level_refresh.gif) | ![Water Drop Header](https://raw.githubusercontent.com/drivecode-team/pullex/main/assets/gif/water_drop_header.gif) | ![Failed Refresh](https://raw.githubusercontent.com/drivecode-team/pullex/main/assets/gif/refresh_failed.gif) |

| Base Header (Dark) | Material Header (Dark) | Base Header (Text Scale 2.0) |  |
|--------------------|------------------------|------------------------------|--|
| ![Base Header Dark](https://raw.githubusercontent.com/drivecode-team/pullex/main/assets/gif/base_header_dark.gif) | ![Material Header Dark](https://raw.githubusercontent.com/drivecode-team/pullex/main/assets/gif/material_header_dark.gif) | ![Base Header Text Scale 2.0](https://raw.githubusercontent.com/drivecode-team/pullex/main/assets/gif/base_header_text_scale_2.gif) |  |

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

`onRefresh` and `onLoading` with `refreshCompleted()` / `loadComplete()` work as before. To let a `Future` finish them instead, see Async Callbacks above.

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

