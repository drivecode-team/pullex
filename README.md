# Pullex

Pull-to-refresh and load-more for any Flutter scroll view.
A maintained fork of [flutter_pulltorefresh](https://github.com/peng8350/flutter_pulltorefresh) (`pull_to_refresh` on pub.dev) with the same API under new names, 2,500+ tests, screen reader support and no dependencies beyond the Flutter SDK.

---

## ✨ What's New

**1.1.7**

- On Android, Windows and Linux, `MaterialHeader` now springs back in about half a second after a pull that was too short to refresh. Before, it took about 3 seconds, and longer on 120 Hz screens.
- Scrolling to the top with TalkBack or VoiceOver no longer starts a refresh or opens the second floor of a `TwoLevelHeader`. One case is still open, see [Known Issues](#-known-issues).

**1.1.6**

- The header now stays fully in view when a pull starts a refresh. On iOS, mostly with Flutter 3.50 or later, part of it could slide out of view for a moment, and a Material 3 `AppBar` above the list could flash.

**1.1.5**

- If you call `requestRefresh()` while "Refresh completed" or "Refresh failed" is shown, the header now stays open until the new refresh ends. Calls made once the header is already closing can still go wrong, see [Known Issues](#-known-issues).
- `HeaderLinkProxy` with a `height` but no `refreshStyle` no longer fails with a layout error during a refresh.
- With `LoadStyle.showWhenLoading`, the footer now stays open if a new load starts before the footer of the last one has closed.

**1.1.4**

- After a refresh completes or fails, the header keeps showing the result until it has collapsed, instead of sometimes springing back with "Pull down to refresh".

**1.1.3**

- A `BaseFooter` with `LoadStyle.showWhenLoading` no longer flashes "Pull up to load more" when a load ends while the list is still moving.

**1.1.2**

- A pull released just before a slow frame now refreshes, with the header in full view.
- With `hideFooterWhenNotFull` on a short list, `loadNoData()` now shows the "No more data" footer and `requestLoading()` calls `onLoading`.
- `hideFooterWhenNotFull` now also stops loads on short horizontal lists.

**1.1.1**

- In `PullexRefresh.builder`, a header under a pinned app bar now refreshes on Android, Windows and Linux too. See [Header under a pinned app bar](#header-under-a-pinned-app-bar).
- Screen readers offer the "Refresh" action only when you set `onRefresh` or `onRefreshAsync`.

**1.1.0**

- **Screen reader support:** a "Refresh" action, and refresh and load statuses read aloud.
- **Async callbacks:** return a `Future` from `onRefreshAsync` or `onLoadingAsync`, and the indicator finishes by itself.
- **Easier to read:** default headers and footers have stronger contrast and support large text.
- **46 fixes**, including refresh and load-more states that could get stuck.
- Requires Dart 3.6 and Flutter 3.27 or later.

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
- [Commercial Support](#-commercial-support)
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
  pullex: ^1.1.7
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

See also the [usage notes](NOTICE.md) (English, Українська) and the [FAQ](FAQ.md).

### Header under a pinned app bar

With `PullexRefresh.builder` you place the header among the slivers yourself. Put it first, or right after a `SliverAppBar(pinned: true)` or `SliverPersistentHeader(pinned: true)`.

```dart
PullexRefresh.builder(
  controller: _controller,
  onRefreshAsync: _reload,
  builder: (context, physics) => CustomScrollView(
    physics: physics, // required for the pull to work
    slivers: [
      const SliverAppBar(pinned: true, title: Text('Inbox')),
      const BaseHeader(),
      SliverList.list(children: _tiles),
    ],
  ),
)
```

Not every header suits the place under a pinned bar:

| Header or bar | Under a pinned bar |
|---|---|
| `BaseHeader`, `WaterDropHeader`, `StretchHeader`, `StretchCircleHeader`, `CustomHeader` with the default `refreshStyle` | Works well |
| `MaterialHeader`, `WaterDropMaterialHeader` | Put them first, before the bar, and move the spinner below the bar with `offset` (see below). Under the bar, the spinner floats over the list items |
| `TwoLevelHeader` | Only with the default `TwoLevelDisplayAlignment.fromBottom` |
| Any header under `SliverAppBar(stretch: true)` | Avoid: the stretched bar can hide the header during the pull |

`MaterialHeader` and `WaterDropMaterialHeader` are drawn over the list from its top edge, so when they come first they cover the `SliverAppBar`. Set `offset` to move them below it:

```dart
PullexRefresh(
  controller: _controller,
  onRefreshAsync: _reload,
  header: MaterialHeader(
    offset: MediaQuery.paddingOf(context).top + kToolbarHeight, // status bar + app bar
  ),
  child: CustomScrollView(
    slivers: [
      const SliverAppBar(pinned: true, title: Text('Inbox')),
      SliverList.list(children: _tiles),
    ],
  ),
)
```

If the bar sets `expandedHeight`, use that instead of `kToolbarHeight`. If it has a `bottom`, such as a `TabBar`, add the bottom's height.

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

- **The Future completes:** the refresh or load succeeds.
- **The Future throws:** the header or footer shows the failed state. An `Exception` is not reported anywhere, so log it yourself if you need it. Any other error also goes to `FlutterError.onError`.
- **You catch the error yourself:** rethrow it or call `refreshFailed()` (`loadFailed()` for loading). Otherwise it counts as a success.
- **You call the controller first:** your call wins. For example, call `loadNoData()` before the Future completes to show "no more data".
- **The Future never completes:** the header keeps refreshing. See [Limiting the wait](#limiting-the-wait).

Pass either `onRefresh` or `onRefreshAsync`, not both. The same goes for loading.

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

Also check:

- **Loading:** rename `onLoading` to `onLoadingAsync` and drop `loadComplete()` and `loadFailed()`. Keep `loadNoData()` for the last page.
- **"No more data" footer:** replace `refreshCompleted(resetFooterState: true)` with `_controller.resetNoData()` after the new data is in place.
- **`finally` and `whenComplete`:** remove `refreshCompleted()` from them, because it reports success even when the request fails.
- **Missing `await`:** without it the header completes before the data arrives. The `unawaited_futures` lint catches this; enable it in `analysis_options.yaml`:

```yaml
linter:
  rules:
    - unawaited_futures
```

### Showing the failure

`MaterialHeader`, the default header everywhere except iOS, looks the same after a success and a failure. To tell the user about a failure, show a message and rethrow:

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

After 15 seconds the refresh fails. `timeout` stops the waiting, not the request.

### Bloc and other event-driven state

`bloc.add()` returns at once, before the data arrives. To keep the header refreshing until then, send a `Completer` with the event and complete it in the handler:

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

Complete the `Completer` before you emit the result, as above, so the header finishes even if the bloc was closed meanwhile. The `timeout` here is only a safety net; put the real one on the request inside the handler.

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

Start listening before `add`, as above, so the loading state is not missed. Bloc skips a state equal to the current one, so give each loading state something unique, such as a request id. Otherwise a refresh started while the bloc is already loading shows the failed state after the timeout, even though the data arrived.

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

Implement `RefreshString`; do not extend `EnRefreshString`. Texts of an `EnRefreshString` subclass are marked as English, so screen readers may read them with an English voice.

### Languages without a translation

In a language outside the list above, such as Arabic, all texts fall back to English. In debug builds Flutter also reports an unsupported locale, which fails widget tests. To avoid that, list your own delegate before `PullexLocalizations.delegate`. Set `semanticsRefreshActionLabel` to translate the [Refresh action](#refresh-action).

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

`PullexRefresh` gives screen readers a Refresh action and reads statuses aloud. Both are on by default:

| | Android, iOS | Web | macOS, Windows, Linux |
|---|---|---|---|
| Refresh action | ✅ | – | – |
| Status announcements | ✅ | ✅ | – |

The gaps are limits of the Flutter engine. There, [offer a refresh button](#tips).

### Refresh action

Screen reader users can refresh without the pull gesture: TalkBack lists "Refresh" in its actions menu, VoiceOver in the Actions rotor. The list does not scroll, so the reading position stays.

The action is available when `onRefresh` or `onRefreshAsync` is set, pull-down is enabled and no refresh is running.

The label is translated into the 12 built-in languages. When a screen has several lists, give each its own label:

```dart
PullexRefresh(
  controller: _controller,
  semanticsRefreshActionLabel: 'Refresh inbox',
  onRefreshAsync: _reload,
  child: ListView(children: _tiles),
)
```

To turn the action off, pass `enableSemanticsRefreshAction: false` to `RefreshConfiguration`.

### Status announcements

Screen readers read "Refreshing…", "Refresh completed", "Refresh failed", "Loading…", "Load failed" and "No more data".

The texts come from `PullexLocalizations`, not from the header or footer. With `BaseHeader(refreshingText: 'Syncing…')` the screen shows "Syncing…", but "Refreshing…" is read aloud. To change both, see [Your own texts](#your-own-texts).

To turn announcements off, pass `enableSemanticsAnnouncements: false` to `RefreshConfiguration`.

### Tips

**Offer a refresh button.** It helps everyone who cannot pull: keyboard and switch users, and screen reader users on web and desktop. `needMove: false` refreshes without scrolling the list:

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

With `BaseHeader`, the default on iOS, the header stays out of view during such a refresh. Show your own progress, or leave out `needMove: false`.

Prefer `Scaffold.appBar` to a `SliverAppBar` inside the list. With a `SliverAppBar`, screen readers reach "Refresh" before the screen title.

**Let users tap to load more.** Give the footer an `onClick` that calls `requestLoading()`. Screen readers then treat it as a button, so change its text from "Pull up" to "Tap":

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

Without `onClick`, the footer loads only when the list is scrolled to its end:

- Moving screen reader focus onto the footer does not load. See [Known Issues](#-known-issues).
- After `loadFailed()`, screen reader and keyboard users have to scroll away and back to retry.
- With `enableBallisticLoad: false`, only a drag to the end loads, not a fling or keyboard scrolling.
- With `enableLoadingWhenFailed: false`, only `requestLoading()` retries after `loadFailed()`.

**Tell the action and the spinner apart.** While `MaterialHeader` refreshes, screen readers can read "Refresh" twice: for the list and for the spinner. Give the spinner its own label: `MaterialHeader(semanticsLabel: 'Refreshing')`.

**Left-to-right list in a right-to-left app.** Without the Refresh action, for example on the web, the status can be read after the list instead of before it. If so, wrap the refresher:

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

The Refresh action and the announcements add semantics nodes, which your tests can notice:

- `find.bySemanticsLabel('Refresh')` also matches the list. `find.byTooltip` and `find.text` are not affected.
- `find.bySemanticsLabel('Refresh completed')` and other status texts can match twice. Search inside the indicator: `find.descendant(of: find.byType(BaseHeader), matching: find.bySemanticsLabel('Refresh completed'))`.
- Tests that compare the whole semantics tree or its reading order see the new nodes.
- Tap target checks can fail for a refresher shorter than 48 px.
- `tester.takeAnnouncements()` does not record these announcements.

`RefreshConfiguration(enableSemanticsRefreshAction: false, enableSemanticsAnnouncements: false)` removes these nodes. Other differences from 1.0.x are in the [CHANGELOG](CHANGELOG.md).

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

Upgrading to 1.1.x from 1.0.3 or later needs no code changes in most apps. From 1.0.0–1.0.2, also rename the `RefreshStyle`, `LoadStyle`, `StretchDismissType` and `StretchCircleType` values, which 1.0.3 changed to `lowerCamelCase` (`RefreshStyle.Follow` → `RefreshStyle.follow`, `StretchCircleType.Raidal` → `StretchCircleType.radial`). Semantics and golden tests in your app may need updating; see "Upgrading from 1.0.x" and the 1.1.1 "Changed" section in the [CHANGELOG](CHANGELOG.md).

---

## 📌 Example Project

The example app has seven screens, listed in [example/README.md](example/README.md). Run it on Android or iOS (building it for Android needs Flutter 3.47 or later):

```bash
cd example
flutter run
```

---

## 🚧 Known Issues

**VoiceOver on iOS 27 stops at the last visible row.** This happens in any Flutter list, with or without pullex.
- **Workaround:** swipe up with three fingers to scroll. At the end of the list this also loads more.

**A footer without `onClick` does not load when screen reader focus reaches it.** Users hear "Pull up to load more", but nothing loads. Affects VoiceOver on iOS and TalkBack on Android. A fix is planned for a later release.
- **Workaround:** give the footer an `onClick`, as in "Let users tap to load more" under [Tips](#tips).

**A screen reader scroll can still start a refresh if a listener stops scroll notifications.** This happens when your `PullexRefresh.builder` wraps the scroll view in a `NotificationListener<ScrollNotification>` that returns `true`. A TalkBack or VoiceOver scroll to the top can then start a refresh, or open the second floor (`twoLevelWidget`) of a `TwoLevelHeader`.
- **Workaround:** return `false` from the listener. If it has to return `true`, move it above `PullexRefresh`.

**TalkBack may read English texts with another language's voice.** This happens in languages without a built-in translation, in apps built with Flutter 3.38 or later. It comes from the Flutter engine.
- **Workaround:** write the texts as in [Your own texts](#your-own-texts) and load them from a delegate for your language, as in [Languages without a translation](#languages-without-a-translation).

**`requestRefresh(needMove: false)` tints a Material 3 `AppBar` while refreshing.** The list does not move on screen, but the header takes space above it. Flutter counts that as scrolling, so the `AppBar` shows its scrolled-under color. The screen reader Refresh action does the same. `MaterialHeader` and `WaterDropMaterialHeader` are not affected.
- **Workaround:** none needed; the color returns when the refresh ends.

**`requestRefresh()` while the header springs back after a result can go wrong.** After showing "Refresh completed" or "Refresh failed", the header takes about half a second to close. Calls made in that half second have two bugs. A fix is planned for a later release.
- With `needMove: false`, the header can stay partly hidden during the refresh. On iOS, the list can also scroll by itself, so its first rows move out of view.
- With `needMove: true`, the default, the header can get stuck on the old result, and pulls no longer refresh. This happens only if, before the new refresh starts, you report the same result again with `refreshCompleted()` or `refreshFailed()`, or give the `PullexRefresh` another controller.
- **Workaround:** call this function instead of `requestRefresh()`. If a result is shown, it waits until the header is idle. To keep the list in place, pass `needMove: false` in both calls:

```dart
void refreshOnceIdle(RefreshController controller) {
  final mode = controller.headerMode;
  if (mode?.value != RefreshStatus.completed &&
      mode?.value != RefreshStatus.failed) {
    controller.requestRefresh();
    return;
  }
  void onStatus() {
    if (mode?.value != RefreshStatus.idle) return;
    mode?.removeListener(onStatus);
    controller.requestRefresh();
  }

  mode?.addListener(onStatus);
}
```

**`requestLoading()` right after a load can run with the footer out of view.** With `LoadStyle.showWhenLoading`, the footer closes shortly after a load ends; for `BaseFooter` this is 0.3 seconds by default. `requestLoading()` first scrolls to the footer. If the old footer closes during that scroll, the new load runs, but its footer can stay partly or fully hidden. A fix is planned for a later release.
- **Workaround:** call `requestLoading()` once the footer has closed, for example half a second after the load ends.

**With `LoadStyle.showWhenLoading`, the footer can be out of view while a load runs.** It happens when the user pulls past the end of the list and lets go. The load itself runs normally, and the user can scroll down to the footer. A fix is planned for a later release.
- **Android:** part of the footer stays hidden until the load ends: a small part after a long pull, most of it after a short one.
- **iOS, and any list with `BouncingScrollPhysics`:** most or all of the footer can stay hidden until the load ends. This happens if the user holds the finger still or moves it back before letting go, and has pulled the list past its end by less than the footer's height or slightly more. With Flutter 3.50 or later, after holding the finger still, the list also scrolls back by itself, more than 200 pixels in some of our tests. After a longer pull, a small part of the footer can slide out of view for a moment.
- **Workaround:** use `LoadStyle.showAlways`, the default. The footer then stays at the end of the list between loads too.

**A cancelled pull can refresh later on iOS.** The user pulls past the refresh point, then quickly moves the finger back into the list and lets go, so nothing refreshes. A later fast swipe that reaches the top of the list then starts a refresh. A fix is planned for a later release.

**"No more data" on a short list appears late.** With `hideFooterWhenNotFull`, on a list that does not fill the viewport, the footer that `loadNoData()` shows stays hidden until the list next moves, for example when the user pulls or a refresh ends. A fix is planned for a later release.

**`TwoLevelHeader` after a slow frame and in horizontal lists.** The user pulls far enough to open the second floor (`twoLevelWidget`). If a frame right after the release takes about 0.6 s or more, the second floor does not open and nothing refreshes. In a horizontal list the second floor opens off screen. A fix is planned for a later release.
- **Workaround:** use `TwoLevelHeader` only in vertical lists.

**Lists with `center:`.** In a `CustomScrollView` with `center:`, a fast swipe among the items before the `center` sliver jumps the list to its top and starts a refresh. On Android, when the header is the first sliver, as `PullexRefresh(child: ...)` places it, a fast swipe towards those items stops at the `center` sliver. A fix is planned for a later release.
- **Workaround:** turn off pull-to-refresh for such a list with `enablePullDown: false`. With `PullexRefresh.builder`, also leave the header out of `slivers`. Loading more with the footer still works.

---

## 🤝 Contributing

Pull requests are welcome; for larger changes, open an issue first.

**Support.** Report bugs in the [issue tracker](https://github.com/drivecode-team/pullex/issues) with the output of `flutter --version`, the platform and OS version, and a minimal reproduction.

---

## 💼 Commercial Support

Pullex is maintained by [DriveCode](https://drivecode.ai), a Flutter studio. For commercial support, custom features or app development, [get in touch](https://drivecode.ai/#contact).

---

## 📜 License

MIT License — based on [flutter_pulltorefresh](https://github.com/peng8350/flutter_pulltorefresh)  
by **Jpeng**, through its Flutter 3 fork [pull_to_refresh_flutter3](https://github.com/xxzj990-game/flutter_pulltorefresh)

---

Crafted with ❤️ by [DriveCode](https://drivecode.ai)

