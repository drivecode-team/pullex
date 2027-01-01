# Changelog

## 1.1.7 – 2027-01-01

Most apps need no code changes to upgrade from 1.1.6. The exceptions are under "Changed".

### Fixed
- **Slow header after a short pull on Android, Windows and Linux.** When the user lets go of a pull that is too short to refresh, the header now springs back in about half a second. Before, it took about 3 seconds, and more than 5 on a 120 Hz screen. This affected `MaterialHeader` (the default header on these platforms), `WaterDropMaterialHeader`, a `CustomHeader` that calls `setState` in `onOffsetChange`, and any header that the app rebuilds on every frame.
- **Scrolling to the top with a screen reader.** A TalkBack or VoiceOver scroll action that reaches the top of the list no longer starts a refresh or opens the second floor of a `TwoLevelHeader`. Pulls with a finger work as before.

### Changed
- **Drags made by your code.** A drag that your app starts with `ScrollPosition.drag()` no longer starts a refresh if the list moves only in the same synchronous call. To refresh from code, call `requestRefresh()` on the controller.
- **Golden tests.** Images taken while one of the headers above springs back can change. Check and update them.
- **Your own springy `ClampingScrollPhysics`.** With the headers above, the list can now swing past the edge before it settles, as it already does with `BaseHeader`.

### Documentation
- Known Issues in the README no longer lists the screen reader bug. It lists one case that is still open, with a workaround: a listener in `PullexRefresh.builder` that stops scroll notifications.

## 1.1.6 – 2026-12-26

No code changes are needed to upgrade from 1.1.5.

### Fixed
- **Header at the start of a refresh.** The header now stays fully in view when the user lets go of a pull and the refresh starts. Before, part of it could slide out of view for up to about half a second, and a Material 3 `AppBar` above the list could briefly change to its scrolled-under color. This happened with bouncing scroll physics, the default on iOS. With Flutter 3.50 or later, it was common after holding the finger still before letting go. With any Flutter version, it could happen after moving the finger back quickly. If your app sets its own springy scroll physics, the list can still bounce as that spring does.

### Documentation
- Known Issues in the README no longer lists this bug. It lists a similar one that is still open, with a workaround: with `LoadStyle.showWhenLoading`, part or all of the footer can be out of view while a load runs. pullex 1.1.5 has it too.
- Known Issues also lists a newly found bug, with no workaround yet: scrolling back to the top with a screen reader can start a refresh, or open the second floor of a `TwoLevelHeader`. pullex 1.1.5 has it too.

## 1.1.5 – 2026-12-25

No code changes are needed to upgrade from 1.1.4.

### Fixed
- **`requestRefresh()` while a refresh result is shown.** If the header shows "Refresh completed" or "Refresh failed" and has not started to close, it now stays open for the new refresh. Before, it could close and turn `idle` while `onRefresh` was still running, or refresh out of view.
- **`HeaderLinkProxy` with a `height`.** Without a `refreshStyle`, a refresh no longer fails with a layout error. The proxy now keeps its height above the content while refreshing, as with `RefreshStyle.follow`.
- **`requestLoading()` right after a load.** With `LoadStyle.showWhenLoading`, the footer now stays open for a load that starts before the footer of the previous load has closed.

### Changed
- **`resetValue` of custom headers.** `resetValue` (`CustomHeader.onResetValue`) now also runs when a refresh starts while a result is still shown, so the header's animations start from the beginning. `requestRefresh(needCallback: false)` does not call it in that case. Check your header only if its `resetValue` does more than reset animations.

### Documentation
- Known Issues in the README lists two cases that these fixes do not cover, with workarounds: `requestRefresh()` while the header springs back, and `requestLoading()` just before the footer closes.
- Known Issues also lists a new visual bug: on iOS with Flutter 3.50 or later, part of the header can slide out of view for a moment when a refresh starts. pullex 1.1.4 has it too.

## 1.1.4 – 2026-12-22

No code changes are needed to upgrade from 1.1.3.

### Fixed
- **Header result after a refresh.** After a refresh completed or failed, the header could switch to "Pull down to refresh" while it was still on screen, and spring back showing that prompt instead of "Refresh completed" or "Refresh failed". This happened when the list reached the top edge just as the header started to collapse, for example when the user flung the list back to the top or let go of a short pull there. It affected `BaseHeader` (except with `RefreshStyle.front`), `WaterDropHeader` and `CustomHeader` on iOS and Android; a `CustomHeader` builder and `onModeChange` got the `idle` status too early. The header now keeps showing the result until it has collapsed.

### Maintenance
- The example app's Android project uses Android Gradle Plugin 9.3.1 and Gradle 9.5.0, so it builds with the current stable Flutter. Building the example for Android now needs Flutter 3.47 or later. The package itself still supports Flutter 3.27 and later.

### Documentation
- The README has a Commercial Support section.
- Known Issues in the README lists one more open bug, with a workaround: a refresh started by `requestRefresh()` while a refresh result is still shown can end before `onRefresh` finishes.

## 1.1.3 – 2026-12-14

No code changes are needed to upgrade from 1.1.2.

### Fixed
- **Footer prompt after a load.** A `BaseFooter` with `LoadStyle.showWhenLoading` no longer briefly shows "Pull up to load more" and its arrow when the list is still moving as the footer collapses after `loadComplete()`. This happened, for example, when the user let go of a pull-up while the finger was still moving and the load completed quickly. It was seen on iOS. The 1.1.0 fix for this flash covered only a list at rest. The prompt now comes back once the footer is off screen.

## 1.1.2 – 2026-12-11

Most apps need no code changes to upgrade from 1.1.1. The exception is under "Changed".

### Fixed
- **Refresh after a slow frame.** If a frame took a tenth of a second or more right after the user released a pull, the header refreshed partly or almost fully out of view. From about 0.6 s, the refresh did not start at all. The header now refreshes in full view, as it does without the slow frame.
- **`loadNoData()` with `hideFooterWhenNotFull`.** On a list that does not fill the viewport, the footer now shows its "No more data" status, as the option's documentation says. It appears once the list next moves, for example when the user pulls or a refresh ends. Before, the footer of a vertical list stayed hidden.
- **`requestLoading()` on a hidden footer.** With `hideFooterWhenNotFull` and a list that does not fill the viewport, `requestLoading()` now calls `onLoading` or `onLoadingAsync`, and completing the load returns the footer to idle. Before, on a vertical list the status turned `loading` with no callback, so the footer could stay stuck loading.
- **Horizontal lists with `hideFooterWhenNotFull`.** When a horizontal list does not fill the viewport, its hidden footer no longer starts a load, as in a vertical list. Before, on iOS, a drag past the end started one.

### Changed
- **`onModeChange` of a hidden footer.** A footer hidden by `hideFooterWhenNotFull` now reports its status changes to `onModeChange`, for example `CustomFooter.onModeChange`, and to a footer linked with `FooterLinkProxy`. Before, the hidden footer of a vertical list reported none. Check that your callback does nothing unwanted while the footer is off screen.

### Documentation
- The README links the original `flutter_pulltorefresh` repository and shows how to move `MaterialHeader` and `WaterDropMaterialHeader` below a `SliverAppBar` with `offset`.
- Known Issues in the README lists four more open bugs, with a workaround where one exists: a cancelled pull that refreshes later on iOS, a late "No more data" footer on short lists, `TwoLevelHeader` after a slow frame and in horizontal lists, and lists with `center:`.

## 1.1.1 – 2026-12-10

Most apps need no code changes to upgrade from 1.1.0. The exceptions are under "Changed".

### Fixed
- **Pull-to-refresh under a pinned app bar.** In `PullexRefresh.builder`, a header right after `SliverAppBar(pinned: true)` or `SliverPersistentHeader(pinned: true)` now refreshes on Android, Windows and Linux, as it already did on iOS. The README shows which headers suit this layout.
- **Screen reader "Refresh" action.** It is offered only when `onRefresh` or `onRefreshAsync` is set. Without a callback it could leave the header refreshing forever.
- **Error message.** The debug message about one controller shared by two `PullexRefresh` widgets now names the right class, `RefreshController`.

### Changed
If your app refreshes from a `RefreshController.headerMode` listener and passes no callback, add `onRefresh: () {}` to keep the screen reader action. Do not add an empty `onRefreshAsync`: it ends the refresh at once.

If your header comes right after a pinned bar:
- **Android, Windows, Linux:** with `enablePullDown: false` a pull now opens the header, but does not refresh. To turn the header off, remove it from the slivers.
- **iOS, macOS:** `maxOverScrollExtent`, `topHitBoundary` and `dragSpeedRatio` from `RefreshConfiguration` now apply.
- **macOS:** a shorter pull is enough to refresh.
- **`NestedScrollView` without a scroll view in its body:** a pull now refreshes on every platform.

### Documentation
- The README explains which headers suit a pinned app bar. The FAQ is in English only and matches the current API.
- The usage notes in NOTICE.md are rewritten in English and Ukrainian, without outdated advice.

## 1.1.0 – 2026-12-09

**Upgrading from 1.0.x.** From 1.0.3 or later no code changes are needed; from earlier versions, also rename the enum constants that 1.0.3 renamed to `lowerCamelCase`. Worth checking:
- Semantics tests see new nodes for the screen reader "Refresh" action and the status announcements, so finders for "Refresh" or a status text can match twice. `RefreshConfiguration(enableSemanticsRefreshAction: false, enableSemanticsAnnouncements: false)` turns both off.
- Golden tests of the built-in headers and footers need updating for the new default colors, centered text and status cross-fade. Pass the 1.0.x colors explicitly to keep them, as shown under Changed.
- Moving from `onRefresh` to `onRefreshAsync`: `refreshCompleted(resetFooterState: true)` becomes a call to `resetNoData()` inside the callback.

### Added
- `StretchHeader` and `StretchCircleHeader` accept a `key`.
- `ZhHantRefreshString`, the Traditional Chinese texts, available as `PullexLocalizations.values['zh_Hant']`.
- Screen reader "Refresh" action on `PullexRefresh` in Android and iOS apps: TalkBack lists it in the actions menu, VoiceOver in the Actions rotor, and a screen reader double tap while the list itself has focus runs it too. It is offered while pull-down is enabled and the header is idle, is labelled in all 12 built-in languages, and refreshes without scrolling, so the reading position stays. Turn it off with `RefreshConfiguration.enableSemanticsRefreshAction`.
- `PullexRefresh.semanticsRefreshActionLabel` names the action, for example when a screen shows more than one list.
- Screen reader status announcements in Android, iOS and web apps: each `PullexRefresh` announces "Refreshing…", "Refresh completed", "Refresh failed", "Loading…", "Load failed" and "No more data" through a polite live region read just before the list, in the language of `PullexLocalizations`. A result is announced only after a refresh or load that the list saw running, and stays on the node for 2 seconds, or while a screen reader focuses it on Android and iOS, for up to 10 seconds. Turn it off with `RefreshConfiguration.enableSemanticsAnnouncements`.
- `PullexRefresh.onRefreshAsync` and `onLoadingAsync`: return a Future, and the header or footer completes or fails on its own when it settles. A value completes the refresh or load and an error fails it. An `Exception` fails it quietly; any other error is also reported to `FlutterError.onError`. Controller calls made while the Future is pending take precedence. Pass either `onRefresh` or `onRefreshAsync`, not both, and the same for loading.

### Changed
- Minimum supported versions are now Dart 3.6 and Flutter 3.27. Since 1.0.1 the package already needed Flutter 3.27 (it uses `Color.withValues`) while its constraints claimed Dart 2.12 and Flutter 2.0; the constraints now state what it needs.
- Example app: header pickers use `SegmentedButton` instead of the deprecated `Radio` API; Android build updated to Gradle 8.14.
- In Android and iOS apps the "Refresh" action adds a semantics node around the scroll view, and in Android, iOS and web apps the status announcements add a live region node (plus an empty ordering node in right-to-left apps without the action). App tests can notice them: whole-tree semantics comparisons see the new nodes, tap target guideline checks can fail for a refresher shorter than 48 px that does not touch the screen edges, finders for the label "Refresh" see two matches while `MaterialHeader` refreshes, and finders for a status text such as "Refresh completed" see two matches while the status node holds it (up to 2 seconds; search inside the header or footer instead). `RefreshConfiguration(enableSemanticsRefreshAction: false, enableSemanticsAnnouncements: false)` restores the semantics tree and these results of 1.0.x, apart from the footer, the header's position in the tree and the item count.
- App semantics tests can notice three changes to the list, which come with the item count fix under Fixed: with `enablePullUp`, `scrollChildCount` is one more than the child scroll view's own count, when it has one (apps that already added the footer to that count should pass the total to `PullexRefresh.semanticChildCount`); the header's nodes are children of the scroll view's outer node instead of the list; and the footer is one semantics node the size of the footer, also without `onClick`. Buttons inside it stay separate nodes, and the texts of a footer without `onClick` are read as one label (before, such a footer could give several nodes sized to its contents). Two more come with the VoiceOver reading order fix: a footer with `onClick` also has the `didGainAccessibilityFocus` and `didLoseAccessibilityFocus` actions, so a strict `matchesSemantics` for it needs `hasDidGainAccessibilityFocusAction: true, hasDidLoseAccessibilityFocusAction: true`; and a footer further below the screen than the cache area is not in the semantics tree, so `find.bySemanticsLabel` does not find it there.
- New default look of the built-in headers and footers:
  - Status text and icons now meet WCAG contrast on light and dark themes: `#616161` on light themes and `#9E9E9E` on dark ones (was `#9E9E9E` everywhere). The brightness follows the app theme in Material, Cupertino and plain widgets apps. `TwoLevelHeader`'s text and icons default to `#212121` (was `#555555` text and `#9E9E9E` icons), which reads on its red decoration in both themes. `WaterDropHeader`'s drop defaults to `#858585` (was `#9E9E9E`), and its completed and failed rows use the same grey as `BaseHeader`.
  - A status text that wraps is centered line by line.
  - The status cross-fades when it changes (the new one in 200 ms, the old one out in 100 ms). With reduced motion (`MediaQuery.disableAnimations`) it switches at once. Screen readers read only the new status.
  - With `IconPosition.top` and `IconPosition.bottom` the icon stays above or below the text at large text scales. When the content has to shrink, the gap between icon and text first narrows to 4 px.
  - The default `textStyle` color and default icon colors are no longer `Colors.grey`; they hold a color that follows the brightness, so `const BaseHeader().textStyle == const TextStyle(color: Colors.grey)` is now `false`. A style derived from the default, such as `const BaseHeader().textStyle.copyWith(fontSize: 18)`, follows the brightness too. Colors you set are never changed.
  - Golden tests that render these indicators with their defaults need updating. Tests that read the status text right after a status change may need to pump about 300 ms, because the previous text stays in the widget tree while it fades out. In semantics tests the `BaseHeader` status is now always one node.
  - `WaterDropMaterialHeader`'s drop and the shape of `StretchHeader` and `StretchCircleHeader` are visible in dark themes whose `ThemeData.primaryColor` is Flutter's default and matched the background (1:1 on Material 3, where it equals `ColorScheme.surface`, and 1.2:1 on Material 2, `Colors.grey[900]` on `Colors.grey[850]`). There they default to `ColorScheme.primary` blended over the background at the highest opacity, in 5% steps up to 60% on Material 3 and 100% on Material 2, that reaches 3:1 against the background and keeps the white indicator on top at 3:1 or more: `#8578A3` for the default Material 3 dark theme, `#2196F3` for the default Material 2 dark theme. If no opacity reaches both, `ThemeData.primaryColor` stays. Light themes, a `ThemeData.primaryColor` you set and colors you pass to the headers are unchanged.
  - To keep the previous colors, pass them explicitly: `BaseHeader(textStyle: TextStyle(color: Colors.grey), idleIcon: Icon(Icons.arrow_downward, color: Colors.grey), releaseIcon: Icon(Icons.refresh, color: Colors.grey), completeIcon: Icon(Icons.done, color: Colors.grey), failedIcon: Icon(Icons.error, color: Colors.grey))`, the same for `BaseFooter` and its icons, and for `TwoLevelHeader` with `TextStyle(color: Color(0xFF555555))` and its four icons in `Colors.grey`. For `WaterDropHeader` pass `waterDropColor: Colors.grey`, and `complete:` and `failed:` widgets for the rows. The cross-fade and the centering have no switch.

### Fixed
- Screen readers no longer offer a tap action on a footer without `onClick`; with `onClick` the footer is a button labelled with what it shows, in every load status. Taps on the footer behave as before.
- `BaseFooter` with `LoadStyle.showWhenLoading` or `LoadStyle.hideAlways` no longer flashes the "Pull up to load more" prompt and icon while it collapses after `loadComplete()`. Custom footers still receive `LoadStatus.idle` at that moment.
- `MaterialHeader`, the default header on Android, no longer throws under `CupertinoApp` or `WidgetsApp`; without `MaterialLocalizations` its semantics label falls back to "Refresh".
- `WaterDropHeader`'s completed and failed rows no longer overflow or touch the screen edges at large text scales: a row that does not fit shrinks its icon and text together and keeps 8 px from each side. Rows that fit keep their layout.
- `BaseHeader` and `BaseFooter` no longer clip a status text that wraps onto more lines than the indicator is tall at large text scales. With the icon to the left or right, content that does not fit first tries a wider layout with fewer lines, so the text stays readable (14 px or more at text scale 3.0 on a 320 dp wide screen in Ukrainian, French and German); only then do the icon and text shrink together, keeping 8 px from each side of the indicator. Content that already fits keeps its layout.
- Changing `StretchCircleHeader.radialRotationDuration` on a mounted header now changes the sweep speed, also during a refresh.
- Replacing a `PullexRefresh` by a new key while keeping its `RefreshController` no longer fails the "one controller with multiple PullexRefresh widgets" assertion or leaves the controller unbound. Two refreshers that really share a controller are now reported at the end of the frame.
- Passing a different `RefreshController` to a mounted `PullexRefresh` hands the refresher over to it: pulls, `requestRefresh()`, `requestLoading()` and footer statuses follow the new controller, and the old one can be used by another `PullexRefresh`. Switching away from an already disposed controller no longer throws. Switching while `requestRefresh()` or `requestLoading()` is still scrolling no longer leaves the list unable to scroll or the header or footer stuck open.
- `requestRefresh()`, `requestLoading()`, `requestTwoLevel()` and `twoLevelComplete()` no longer throw when the `PullexRefresh` is removed or the controller is disposed before they finish. Called after the `PullexRefresh` was removed, they do nothing (`requestRefresh()` and `requestLoading()` return `null`).
- `RefreshController(initialRefreshStatus: ...)` is no longer reset to idle when the header mounts for the first time. A header re-created for the same controller (for example in a `TabBarView`) still starts idle.
- `requestTwoLevel()` no longer interrupts a running or finishing refresh, or an already open second floor; it leaves the status unchanged and calls no `onTwoLevel`. Likewise, `requestRefresh()` while the second floor is open, opening or closing leaves it as it is and calls no `onRefresh`.
- `refreshCompleted()` or `refreshFailed()` called while `requestRefresh()` is still scrolling to the header, or right after `requestRefresh(needMove: false)`, now ends the refresh instead of being followed by `refreshing` and an extra `onRefresh` call. `loadComplete()`, `loadFailed()` and `loadNoData()` do the same for `requestLoading()`, including right after `requestLoading(needMove: false)`.
- `loadComplete()`, `loadFailed()` and `loadNoData()` request the frame that applies the new status, so a footer without a running animation no longer keeps showing "loading" until something else redraws the app.
- `requestRefresh()` and `requestLoading()` show the header or footer even when the next frame comes later than 50 ms (slow devices, a heavy first frame with `initialRefresh: true`). The header used to end up scrolled out of view.
- Front-style headers (`MaterialHeader`, `RefreshStyle.front`) in a right-to-left vertical list are painted at the same height as in a left-to-right one instead of up to a header height lower.
- Front-style headers are now visible in a horizontal list that grows to the left (right-to-left, or a reversed left-to-right list) instead of being painted outside the viewport.
- A `Scrollable` child whose `viewportBuilder` returns a `ShrinkWrappingViewport`, or a viewport with a `const` or fixed-length slivers list, no longer throws. A viewport rebuilt around a `const` list uses the default cache extent; with `ShrinkWrappingViewport` the header can be pulled only with bouncing scroll physics. With `enableTwoLevel: true` and `enablePullDown: false` a `Scrollable` child now gets a header, like any other child.
- With non-bouncing scroll physics (Android) and `maxOverScrollExtent` left unset, a header that the default overscroll limit stopped short of its trigger distance can now be pulled far enough to trigger: `HeaderLinkProxy` reaches refresh and `TwoLevelHeader` reaches the second floor. Headers that could already reach their triggers keep the same overscroll limit.
- `RefreshController(initialRefreshStatus: RefreshStatus.refreshing)` now shows the header as refreshing, without calling `onRefresh`. It used to keep the status while the header stayed hidden. A `refreshCompleted()` or `refreshFailed()` that arrives before the end of the first frame now closes the header; `MaterialHeader` used to stay open with its spinner and ignore further pulls.
- Dragging back from the end of the list after the footer showed "Release to load more" returns the footer to its previous status instead of keeping the prompt after the release.
- With `enableScrollWhenRefreshCompleted: true`, touching the list while the header springs back after a completed or failed refresh no longer switches it to idle while it is still visible; scrolling it out of view still does.
- `refreshCompleted()` or `refreshFailed()` called while a header plays its ready animation after the release (for example `WaterDropHeader`) now ends the refresh instead of being followed by `refreshing` and an `onRefresh` call.
- A pull past `twiceTriggerDistance` no longer switches between `canRefresh` and `canTwoLevel` on every drag frame.
- `requestRefresh()` and `requestLoading()` run the header's `readyToRefresh` and the footer's `readyToLoad` once, like a pull does, so headers and footers with a ready animation look the same either way.
- `requestTwoLevel()` reports `twoLeveling` only when the second floor is fully open, and `twoLevelComplete()` called while the second floor is still opening is no longer followed by `twoLeveling`.
- A header at least as tall as `headerTriggerDistance` no longer leaves the list scrolled into its content after a slow pull and release, at any frame rate. While refreshing, such a header may still sit partly above the top edge when it was released just past the trigger.
- Changing `headerBuilder`, `footerBuilder`, `springDescription`, `shouldFooterFollowWhenNotFull`, `enableBallisticLoad` or `enableLoadingWhenNoData` of a `RefreshConfiguration` now applies to an already visible `PullexRefresh`. Builders and `springDescription` are compared by identity, so pass functions and constants that do not change between builds: an inline closure or a non-`const` spring makes every rebuild of the configuration rebuild the refreshers below it.
- Changing a `RefreshConfiguration` setting that does not affect scrolling (for example `headerTriggerDistance`), or rebuilding it with inline builder closures, no longer replaces the `ScrollPosition` of the `PullexRefresh` below it, so listeners added to that position keep working. Changes to `springDescription`, `maxOverScrollExtent`, `maxUnderScrollExtent`, `dragSpeedRatio`, the hit boundaries and the `enableScrollWhen…` flags still apply right away.
- The footer no longer starts loading, or throws "Build scheduled during frame" in debug builds, when a list about as tall as the viewport is laid out again while it settles, for example when `requestRefresh()` is called while the header still springs back after a refresh. Drags, flings and `animateTo` calls that reach the end of the list still load.
- A header mounted again while the controller is refreshing (returning to a `TabBarView` tab that is not kept alive, turning `enablePullDown` off and on, or switching to another header type) still starts idle, but `headerMode` listeners now hear of it after the frame, so a listener that calls `setState` no longer fails with "setState() called during build".
- `TwoLevelHeader` now forwards its key.
- Screen readers now focus the `MaterialHeader` indicator where it is drawn when `offset` is set, instead of `offset` pixels above it.
- Corrected indicator texts: the Korean release prompts now say "release" instead of "pull", French and Italian no longer show the untranslated word "secondfloor", and wording errors in Japanese, German and Dutch are fixed.
- Built-in headers, footers and status announcements use Traditional Chinese in Traditional Chinese locales: the Hant script, and Taiwan and Hong Kong unless the script is Hans. Before, these locales showed Simplified Chinese. Apps that customized `values['zh']` keep their own strings in these locales, and an app's own `values['zh_Hant']` entry is used when it sets one. For these locales to reach pullex, list `Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant')`, `Locale('zh', 'TW')` and `Locale('zh', 'HK')` after `Locale('zh')` in `supportedLocales`, as the README localization setup now does.
- With non-bouncing scroll physics (Android), the header can be pulled in a scroll view that lays out another widget after its viewport, for example a `ScrollView` whose `buildViewport` returns a `Stack` with an overlay.
- Footers now call `resetValue()` when the status becomes `LoadStatus.idle` or `LoadStatus.canLoading`, as headers do for `idle` and `canRefresh`, so `CustomFooter.onResetValue` is called.
- `FooterLinkProxy` now forwards `readyToLoad`, `endLoading` and `resetValue` to the linked footer, like `HeaderLinkProxy` does for headers.
- The documentation of `enableScrollWhenRefreshCompleted` now states that scrolling is locked only from the end of the header's closing animation (by default its `completeDuration`) until it is idle again; while the completed or failed status is shown, the list can be scrolled either way, as before.
- `onRefresh`, `onLoading` and `onTwoLevel` passed in a rebuild are the ones called. With the default header or footer, a `const` one, or any instance reused across builds, a pull used to call the callback from an earlier build. `enableTwoLevel` and `enablePullDown` changed in a rebuild now take effect for such headers too, and `refresher` in a custom header's or footer's state returns the current `PullexRefresh`.
- Disposing a `RefreshController` while its `PullexRefresh` is still on screen, or passing an already disposed controller to a mounted `PullexRefresh`, no longer throws "Null check operator used on a null value" on the next scroll or frame. The refresher keeps scrolling and calls no further `onRefresh` or `onLoading`.
- Reusing a `RefreshController` after its `PullexRefresh` is re-keyed without a header and footer, or after `PullexRefresh.builder` switches to a scroll view without them, no longer throws "Cannot get renderObject of inactive element" when the list is laid out or scrolled, and `requestRefresh()` and `requestLoading()` return `null` instead of throwing. Switching to such a scroll view while `requestRefresh()` or `requestLoading()` scrolls, or calling `requestTwoLevel()` or `twoLevelComplete()` once it is shown, now leaves the header and footer idle instead of stuck in `refreshing`, `loading`, `twoLevelOpening` or `twoLevelClosing`.
- TalkBack no longer numbers list items past the item count, such as "5 of 4" for a visible footer. The refresh header is no longer one of the list items, and the footer is always one item, also when its content has several texts or a spinner. Because the footer now counts, a list with `enablePullUp` whose footer is hidden is announced with one more item than it shows. An explicit `PullexRefresh.semanticChildCount` is used as given and should include the footer.
- `RefreshController.requestTwoLevel` no longer leaves the header in `twoLevelOpening` (with `isTwoLevel` stuck at `true`) when the refresher has no header, for example with only a footer, or when the header is removed while the request is waiting or scrolling. `requestRefresh` no longer leaves the status at `refreshing` without calling `onRefresh` when the header is removed while it scrolls.
- `refreshToIdle()` now cancels a `requestRefresh()` that has not started its refresh yet, as `refreshCompleted()` and `refreshFailed()` already did: `onRefresh` is not called, the request's future completes and the header collapses.
- `PullexRefresh` removed shortly after `refreshCompleted()`, `refreshFailed()`, `loadComplete()`, `loadFailed()`, `requestRefresh()`, `requestLoading()` or `requestTwoLevel()` no longer leaves a timer running, which failed app widget tests with "A Timer is still pending even after the widget tree was disposed". When the refresher is removed during the wait, the futures of those requests, and `RefreshIndicatorState.endRefresh` and `LoadIndicatorState.endLoading` in custom headers and footers, now complete right away instead of after the delay; code after `await super.endRefresh()` should check `mounted`, as before.
- With VoiceOver, a list with a load footer (`enablePullUp`) that is longer than the screen is read row by row down to the footer. Before, VoiceOver went from the last row on screen to the footer and jumped to the end of the list, skipping the rows in between, because the footer below the screen was placed among those rows in the semantics tree. A focused footer button still keeps the focus while the next page loads.

### Maintenance
- Added a test suite: controller, header and footer state machines, scroll physics, localizations, golden images of every built-in header and footer, and a regression test for issue #10.
- Added continuous integration for formatting, analysis, tests with coverage, golden images and the example app.
- README: code samples use the current API (`PullexRefresh`, `MaterialHeader`, `PullexLocalizations.delegate`), a Requirements section lists the supported Dart and Flutter versions, and a table maps `flutter_pulltorefresh` names to pullex names. An Accessibility section covers the screen reader action, status announcements, tips and their effect on app widget tests. Demo GIFs load from GitHub and are no longer included in the published package, which shrinks the download.
- LICENSE: restored the standard MIT wording and added the original author's copyright line next to DriveCode's.
- The package imports `material.dart` and `cupertino.dart` in one internal file only, since newer Flutter releases deprecate these imports. Built-in headers and footers look and behave as before, apart from the new default look described under Changed.
- API documentation: the built-in headers and footers, `RefreshConfiguration`, `RefreshController`, the scroll-view parameters of `PullexRefresh` and `PullexLocalizations` now describe their behavior and defaults. Analyzer suppressions are per line, each with its reason.

## 1.0.4 – 2025-10-23

### Maintenance
- Applied `dart format` across the entire codebase for consistent styling.
- Ensured compliance with pub.dev **formatting and style guidelines**.
- Minor adjustments for cleaner code presentation.

## 1.0.3 – 2025-10-23

### Code Quality
- Fixed all static analysis warnings to achieve full `lints` compliance.
- Renamed enum constants to `lowerCamelCase` for Dart style consistency.
- Added missing type annotations and `@override` keywords.
- Minor cleanup and formatting improvements across the package.

## 1.0.2 – 2025-10-23

### Maintenance
- Addressed remaining static analysis score issues on pub.dev.
- Added missing type annotations and minor refactors in `BaseHeader` and `BaseFooter`.
- Improved internal code consistency.

## 1.0.1 – 2025-10-22

### Maintenance & Improvements
- Fixed localization strings and missing translations.
- Renamed **`PullexRefreshController` → `RefreshController`** for a cleaner API.
- Updated deprecated Dart syntax and removed redundant imports.
- Fixed example analysis configuration and improved documentation.

## 1.0.0 – 2025-06-08

### Initial Release
- Modern fork of `flutter_pulltorefresh`, reworked and published as **Pullex**.
- Compatible with Flutter 3.22–3.32 and Dart 3.x.
- Improved architecture, headers, and indicator behavior.
- Full localization support (12 languages).
- Clean API, better defaults, and example app included.
