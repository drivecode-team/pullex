# Pullex

Pull-to-refresh and load-more for any Flutter scroll view.
A maintained fork of [flutter_pulltorefresh](https://github.com/xxzj990-game/flutter_pulltorefresh) (`pull_to_refresh` on pub.dev) with the same API under new names, 2,500+ tests, screen reader support and no dependencies beyond the Flutter SDK.

---

## ✨ What's New in 1.1.0

- **Screen reader support.** A "Refresh" action on the scroll view, refresh and load statuses announced by TalkBack and VoiceOver, and a footer that reads as a button when it has `onClick`. Turn them off with `RefreshConfiguration`.
- **Async callbacks.** `onRefreshAsync` and `onLoadingAsync` take a function that returns a `Future`: the indicator completes when the future completes and shows the failed state when it throws.
- **Readable default indicators.** Text contrast of at least 4.5:1 in light and dark themes, centered wrapped text, a short cross-fade between statuses (off when the platform asks to reduce motion), and layouts that stay legible at large text scales. Golden tests in your app may need updating; the CHANGELOG also shows how to keep the 1.0.x colors.
- **46 fixes**, most of them in refresh and load-more state handling: switching or re-keying a `RefreshController`, a controller disposed while still in use, statuses that could get stuck, two-level header transitions, footer item counts and reading order for screen readers, corrected texts in several languages, and Traditional Chinese texts.
- `MaterialHeader` works under `CupertinoApp` and `WidgetsApp`.
- Minimum supported versions are now Dart 3.6 and Flutter 3.27.

See the [CHANGELOG](CHANGELOG.md) for the full list.

---

## 📑 Table of Contents

- [Features](#-features)
- [Requirements](#-requirements)
- [Installation](#-installation)
- [Basic Usage](#-basic-usage)
- [Async Callbacks](#-async-callbacks)
- [Examples](#-examples)
- [Localization](#-localization)
- [Accessibility](#-accessibility)
- [Migration](#-migration)
- [Example Project](#-example-project)
- [Known Issues](#-known-issues)
- [Contributing](#-contributing)
- [License](#-license)

---

## 🧰 Features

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
- ✅ Screen reader refresh action and status announcements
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
  pullex: ^1.1.1
```

## 🧩 Basic Usage
```dart
import 'package:flutter/material.dart';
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

With `PullexRefresh.builder`, put the header first among the slivers or right after `SliverAppBar(pinned: true)` and `SliverPersistentHeader(pinned: true)` slivers. After a pinned bar:

- Use a header that moves with the content, such as `BaseHeader`.
- Put `MaterialHeader` and `WaterDropMaterialHeader` first instead: after a pinned bar the list moves away during the pull and the spinner floats over the rows.
- `SliverAppBar(stretch: true)` hides the header during the pull, because the stretched bar takes its space.
- Use `TwoLevelHeader` only with the default `TwoLevelDisplayAlignment.fromBottom`.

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
    _controller.resetNoData();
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

For loading, rename `onLoading` to `onLoadingAsync`, drop `loadComplete()` and `loadFailed()`, and keep `loadNoData()` for the last page. A completed `onRefreshAsync` leaves the footer as it is, so replace `refreshCompleted(resetFooterState: true)` with `_controller.resetNoData()` in the refresh callback, after the new data is in place; otherwise a footer that showed "no more data" keeps showing it after the refresh. Because controller calls still win, you can migrate step by step: a leftover `refreshFailed()` in a `catch` still shows failed. Remove a `refreshCompleted()` in `finally` or `whenComplete` first, since it reports success when the request fails.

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

## 🎬 Examples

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
| Chinese (Simplified; Traditional for zh_Hant, zh_TW, zh_HK) | zh |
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
    // Traditional Chinese devices report zh_Hant_TW, zh_TW or zh_HK.
    // List these after 'zh' so other Chinese locales stay Simplified.
    const Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant'),
    const Locale('zh', 'TW'),
    const Locale('zh', 'HK'),
  ],
)
```

### Your own texts

The announcements and the texts of the built-in headers and footers come from the `RefreshString` of `PullexLocalizations`. To change them, implement `RefreshString` and load it from a delegate listed before `PullexLocalizations.delegate`. This one replaces the English texts:

```dart
class AppRefreshString implements RefreshString {
  @override
  String? idleRefreshText = 'Pull down to sync';
  @override
  String? canRefreshText = 'Release to sync';
  @override
  String? refreshingText = 'Syncing…';
  @override
  String? refreshCompleteText = 'Synced';
  @override
  String? refreshFailedText = 'Sync failed';
  @override
  String? canTwoLevelText = 'Release to open';
  @override
  String? idleLoadingText = 'Pull up to load more';
  @override
  String? canLoadingText = 'Release to load more';
  @override
  String? loadingText = 'Loading…';
  @override
  String? loadFailedText = 'Could not load';
  @override
  String? noMoreText = 'No more items';
}

class AppPullexLocalizationsDelegate
    extends LocalizationsDelegate<PullexLocalizations> {
  const AppPullexLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) => locale.languageCode == 'en';

  @override
  Future<PullexLocalizations> load(Locale locale) =>
      SynchronousFuture<PullexLocalizations>(
        PullexLocalizations(locale)..values['en'] = AppRefreshString(),
      );

  @override
  bool shouldReload(AppPullexLocalizationsDelegate old) => false;
}
```

Implement `RefreshString` rather than extending `EnRefreshString`: in an app in another language, the texts of an `EnRefreshString` subclass are marked as English, so screen readers may read them with an English voice.

### Languages without a translation

`PullexLocalizations.delegate` supports the 12 languages listed above. In any other language, such as Arabic, the indicators, the announcements and the action label fall back to English, and in debug builds Flutter reports that no `PullexLocalizations` delegate supports the locale, which fails widget tests. To avoid that report, list a delegate of your own for the language before `PullexLocalizations.delegate`, and set `semanticsRefreshActionLabel` to translate the [Refresh action](#refresh-action):

```dart
class ArabicPullexLocalizationsDelegate
    extends LocalizationsDelegate<PullexLocalizations> {
  const ArabicPullexLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) => locale.languageCode == 'ar';

  // Uses the English strings; add an 'ar' entry to `values` to translate.
  @override
  Future<PullexLocalizations> load(Locale locale) =>
      SynchronousFuture<PullexLocalizations>(PullexLocalizations(locale));

  @override
  bool shouldReload(ArabicPullexLocalizationsDelegate old) => false;
}
```

---

## ♿ Accessibility

`PullexRefresh` adds two screen reader features, both on by default: a Refresh action and status announcements. Each can be turned off in a `RefreshConfiguration`. Loading more still needs a scroll unless the footer has an `onClick`; see Tips.

### Refresh action

In Android and iOS apps, screen readers can refresh without the pull gesture: TalkBack lists "Refresh" in its actions menu, VoiceOver in the Actions rotor, and a double tap while the list itself has focus runs it too. The action is offered when `onRefresh` or `onRefreshAsync` is set, while pull-down is enabled and the header is idle. It refreshes without scrolling, so the reading position stays.

The label is translated into the 12 built-in languages ("Refresh" in English). When a screen shows more than one list, give each its own:

```dart
PullexRefresh(
  controller: _controller,
  semanticsRefreshActionLabel: 'Refresh inbox',
  onRefreshAsync: _reload,
  child: ListView(children: _tiles),
)
```

Web and desktop apps get no action, because the Flutter engine does not run custom semantics actions there. To turn it off, pass `enableSemanticsRefreshAction: false` to `RefreshConfiguration`.

### Status announcements

In Android, iOS and web apps, each `PullexRefresh` announces "Refreshing…", "Refresh completed", "Refresh failed", "Loading…", "Load failed" and "No more data" through a polite live region that screen readers read just before the list. A load that ends with more data to come clears "Loading…" without an announcement.

- A result is announced only after a refresh or load the list saw running. It stays on the node for 2 seconds; on Android and iOS it stays while a screen reader focuses it, for up to 10 seconds.
- The texts come from `PullexLocalizations`, not from texts passed to a header or footer: with `BaseHeader(refreshingText: 'Syncing…')` the screen shows "Syncing…" while "Refreshing…" is announced. See [Your own texts](#your-own-texts).
- macOS, Windows and Linux apps get no announcements, because the Flutter engine does not pass live regions to screen readers there.

To turn them off, for example when the app announces results itself, pass `enableSemanticsAnnouncements: false` to `RefreshConfiguration`.

### Tips

**Keep the reading position.** Start a refresh from your own button with `requestRefresh(needMove: false)`: the list does not scroll to the top, and the start of the refresh is announced. A refresh requested with `needCallback: false` and the default `needMove: true` is not announced at all, neither its start nor its result.

**Offer a refresh button.** Web and desktop apps have no Refresh action, and keyboard and switch users cannot pull. A button in `Scaffold.appBar` works with touch, keyboard, switch access and screen readers on every platform:

```dart
Scaffold(
  appBar: AppBar(
    title: const Text('Inbox'),
    actions: [
      IconButton(
        icon: const Icon(Icons.refresh),
        tooltip: 'Refresh',
        onPressed: () => _controller.requestRefresh(needMove: false),
      ),
    ],
  ),
  body: PullexRefresh(
    controller: _controller,
    onRefreshAsync: _reload,
    child: ListView(children: _tiles),
  ),
)
```

Keep the app bar in `Scaffold.appBar` rather than a `SliverAppBar` inside the refresher's scroll view. Inside it, screen readers reach "Refresh" before the screen title, and with `initialRefresh` the status is the first thing they read.

**Let users tap to load more.** Give the footer an `onClick` that calls `requestLoading()`. Screen readers then present the footer as a button labelled with its text, so replace "Pull up to load more", which describes a gesture:

```dart
PullexRefresh(
  controller: _controller,
  enablePullUp: true,
  footer: BaseFooter(
    idleText: 'Tap to load more',
    failedText: 'Load failed. Tap to retry',
    onClick: _hasMore ? () => _controller.requestLoading() : null,
  ),
  onLoadingAsync: _loadMore,
  child: ListView(children: _tiles),
)
```

Without `onClick`, the footer loads only when the list is scrolled to its end. Screen reader scroll gestures, such as VoiceOver's three-finger swipe and TalkBack's scroll actions, count as drags, so they load like a finger does. Moving screen reader focus onto the footer does not load; see [Known Issues](#-known-issues). Some other ways of reaching the end do not load, or load only after extra steps:

- After `loadFailed()`, a drag toward the end retries. Screen reader and keyboard users get no scroll toward the end while the list is already there, so they have to scroll away and back.
- With `enableBallisticLoad: false`, only a drag that reaches the end loads. Keyboard scrolling, `animateTo` and flings that reach the end do not.
- With `enableLoadingWhenFailed: false`, no scrolling retries after `loadFailed()`, for any user; only `requestLoading()` does.

**Expect "Refresh" twice with `MaterialHeader`.** In Android and iOS apps, while its spinner is visible, screen readers can read "Refresh" for the action on the list and again for the spinner, whose label was "Refresh" in 1.0.x too. To tell them apart, give the spinner a label of your own, such as `MaterialHeader(semanticsLabel: 'Refreshing')`.

**A left-to-right list in a right-to-left app.** When the Refresh action is off or missing (web, `enableSemanticsRefreshAction: false`, `enablePullDown: false`, no `onRefresh` or `onRefreshAsync`), a refresher under `Directionality(textDirection: TextDirection.ltr)` inside a labelled right-to-left `Semantics` has its status read after the list instead of before it. Wrap the refresher in a left-to-right semantics container:

```dart
Semantics(
  container: true,
  textDirection: TextDirection.ltr,
  child: PullexRefresh(
    controller: _controller,
    onRefreshAsync: _reload,
    child: ListView(children: _tiles),
  ),
)
```

### Widget tests in your app

In Android and iOS apps the Refresh action (when `onRefresh` or `onRefreshAsync` is set) adds a semantics node around the scroll view, and in Android, iOS and web apps the announcements add a live region node (plus an empty ordering node in right-to-left apps without the action). Widget tests run as Android unless they set another platform, so both nodes are there when the refresher has a refresh callback. App tests can notice them:

- `find.bySemanticsLabel('Refresh')` also matches the list, so it is no longer unique when the app has its own widget labelled "Refresh"; while `MaterialHeader` refreshes it matches the spinner too. `find.byTooltip` and `find.text` are not affected.
- `find.bySemanticsLabel` for a status text finds two matches while the status node holds it: for the whole refresh or load with "Refreshing…" and "Loading…", and for 2 seconds with a result such as "Refresh completed". `find.text` finds one. Search inside the indicator instead, for example `find.descendant(of: find.byType(BaseHeader), matching: find.bySemanticsLabel('Refresh completed'))`.
- Whole-tree semantics comparisons and traversal-order checks see the new nodes, and tap target guideline checks can fail for a refresher shorter than 48 px that does not touch the screen edges.
- `tester.takeAnnouncements()` does not record these announcements: they are live region label changes, not `SemanticsService` announcements.

`RefreshConfiguration(enableSemanticsRefreshAction: false, enableSemanticsAnnouncements: false)` restores the semantics tree of 1.0.x, apart from the footer, the header's position in the tree and the item count; see the [CHANGELOG](CHANGELOG.md).

---

## 🚚 Migration

### From `flutter_pulltorefresh`

Pullex is a maintained fork of `flutter_pulltorefresh`. The main renames:

| `flutter_pulltorefresh` | `pullex` |
|-------------------------|----------|
| `SmartRefresher` | `PullexRefresh` |
| `ClassicHeader` / `ClassicFooter` | `BaseHeader` / `BaseFooter` |
| `MaterialClassicHeader` | `MaterialHeader` |
| `LinkHeader` / `LinkFooter` | `HeaderLinkProxy` / `FooterLinkProxy` |
| `RefreshLocalizations` | `PullexLocalizations` |
| Enum values in `UpperCamelCase` (`RefreshStyle.Follow`) | `lowerCamelCase` (`RefreshStyle.follow`) |

`onRefresh` and `onLoading` with `refreshCompleted()` / `loadComplete()` work as before. To let a `Future` finish them instead, see [Async Callbacks](#-async-callbacks).

### From pullex 1.0.x

In 1.0.1 `PullexRefreshController` was renamed to `RefreshController`. Only the class name changed; the controller API and behavior are the same.

Before (1.0.0):

```dart
final controller = PullexRefreshController();
```

After:

```dart
final controller = RefreshController();
```

Upgrading to 1.1.0 from 1.0.3 or later needs no code changes. From 1.0.0–1.0.2, also rename the `RefreshStyle`, `LoadStyle`, `StretchDismissType` and `StretchCircleType` values, which 1.0.3 changed to `lowerCamelCase` (`RefreshStyle.Follow` → `RefreshStyle.follow`, `StretchCircleType.Raidal` → `StretchCircleType.radial`). Semantics and golden tests in your app may need updating; see "Upgrading from 1.0.x" in the [CHANGELOG](CHANGELOG.md).

---

## 📌 Example Project

`example/lib/ui/` has one screen per header. Run it with:

```bash
cd example
flutter run
```

---

## 🚧 Known Issues

**VoiceOver on iOS 27 stops at the last visible row.** Swiping from row to row stops at the last row on the screen in any Flutter list, with or without pullex.
- **Affects:** iOS 27 with VoiceOver, measured on iOS 27.2.1.
- **Status:** Flutter and iOS 27 limitation, not caused by pullex.
- **Workaround:** A three-finger swipe up scrolls the next rows into view, and at the end of the list it loads more.

**A footer without `onClick` does not load when screen reader focus reaches it.** Moving focus onto the footer scrolls it into view without loading, so at the end of the list screen reader users hear "Pull up to load more" and nothing loads.
- **Affects:** VoiceOver on iOS and TalkBack on Android, all pullex versions.
- **Status:** Planned for 1.2.0.
- **Workaround:** Give the footer an `onClick` that calls `requestLoading()`, as in "Let users tap to load more" under [Tips](#tips). Without it, scroll back and then forward again.

**TalkBack may read the English fallback with the app language's voice.** In languages without a built-in translation the texts fall back to English, and TalkBack may read them with the voice of the app's language.
- **Affects:** Android with TalkBack, apps built with Flutter 3.38 or later.
- **Status:** Flutter engine behavior.
- **Workaround:** Translate the texts with a `RefreshString` loaded from your own delegate, as in [Your own texts](#your-own-texts) and [Languages without a translation](#languages-without-a-translation).

**`requestRefresh(needMove: false)` tints a Material 3 `AppBar` while refreshing.** The header takes its height above the viewport, so the scroll offset grows by that height and the `AppBar` shows its scrolled-under color until the header is idle again. The screen reader Refresh action starts its refresh the same way.
- **Affects:** A Material 3 `AppBar` above a `PullexRefresh` whose header does not use `RefreshStyle.front`, on all platforms and pullex versions. `MaterialHeader` (the default outside iOS) and `WaterDropMaterialHeader` use it and do not tint.
- **Status:** Expected behavior; the color returns on its own.
- **Workaround:** None needed. `scrolledUnderElevation` does not change the color. `notificationPredicate: (_) => false` removes it, but then the `AppBar` also keeps its color when the list scrolls under it.

---

## 🤝 Contributing

Pull requests are welcome; for larger changes, open an issue first.

**Support.** Report bugs in the [issue tracker](https://github.com/drivecode-team/pullex/issues) with the output of `flutter --version`, the platform and OS version, and a minimal reproduction.

---

## 📜 License

MIT License — based on [flutter_pulltorefresh](https://github.com/xxzj990-game/flutter_pulltorefresh)  
by **Jpeng**

---

Crafted with ❤️ by **Drivecode Team**

