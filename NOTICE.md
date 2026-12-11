# Usage notes

[English](#english) · [Українська](#українська)

## English

### RefreshController

- Create the controller once, in a `State` field, not in `build()`. Call `dispose()` on it when the `State` is disposed.
- Give every `PullexRefresh` its own controller, also on each page of a `TabBarView` or `PageView`.

### The list

- Pass the list itself as `child`: `ListView`, `GridView` or `CustomScrollView`. If you wrap it in another widget, such as `Container` or `Scrollbar`, the pull does not refresh.
- Put a background or a `Scrollbar` around `PullexRefresh`, not around the list inside it.
- Use a `ListView` instead of a `SingleChildScrollView`. If you pass a `Column`, set `mainAxisSize: MainAxisSize.min`, otherwise long content overflows.
- Inside a `Column`, wrap `PullexRefresh` in `Expanded`, because it needs a limited height.

### Refresh and load more

- Pull-down is on by default. Load more is off; turn it on with `enablePullUp: true`.
- To hide the footer while the content is shorter than the screen, set `RefreshConfiguration(hideFooterWhenNotFull: true)`. A hidden footer does not load on scroll, so make the first page long enough to fill the screen.

### PullexRefresh.builder

- Pass the `physics` from the builder to your scroll view. Without it the pull does not work on Android.
- Add the header and the footer to the slivers yourself: the header first or right after a pinned app bar, the footer last.
- With a pinned app bar, see [which headers suit it](README.md#header-under-a-pinned-app-bar).

### NestedScrollView

- Put `PullexRefresh` inside the `body`, around the list. With tabs, put one in each tab, not around the `TabBarView`. Around the `TabBarView` or the whole `NestedScrollView`, the pull does not refresh.
- Do not give that list a `ScrollController` of your own, otherwise the app bar stops collapsing when the list scrolls.

## Українська

### RefreshController

- Створюйте контролер один раз, у полі `State`, а не в `build()`. Викликайте його `dispose()`, коли `State` знищується.
- Кожному `PullexRefresh` потрібен власний контролер, зокрема на кожній сторінці `TabBarView` чи `PageView`.

### Список

- Передавайте в `child` сам список: `ListView`, `GridView` або `CustomScrollView`. Якщо загорнути його в інший віджет, наприклад `Container` чи `Scrollbar`, потягування не оновлюватиме дані.
- Фон або `Scrollbar` додавайте навколо самого `PullexRefresh`, а не навколо списку в ньому.
- Замість `SingleChildScrollView` використовуйте `ListView`. Якщо передаєте `Column`, задайте `mainAxisSize: MainAxisSize.min`, інакше довгий вміст не поміститься й Flutter покаже помилку overflow.
- Усередині `Column` загорніть `PullexRefresh` в `Expanded`, бо йому потрібна обмежена висота.

### Оновлення й довантаження

- Оновлення потягуванням увімкнено за замовчуванням. Довантаження вимкнено; увімкніть його через `enablePullUp: true`.
- Щоб сховати футер, коли вміст коротший за екран, задайте `RefreshConfiguration(hideFooterWhenNotFull: true)`. Прихований футер не довантажує дані під час прокручування, тому перша сторінка має заповнювати екран.

### PullexRefresh.builder

- Передайте `physics` із builder у свій `CustomScrollView`. Без цього потягування не працює на Android.
- Додайте хедер і футер до slivers самостійно: хедер першим або одразу після закріпленого app bar, футер останнім.
- Якщо app bar закріплений (`pinned: true`), дивіться, [які хедери для нього підходять](README.md#header-under-a-pinned-app-bar).

### NestedScrollView

- Розмістіть `PullexRefresh` усередині `body`, навколо списку. Якщо є вкладки, додайте окремий `PullexRefresh` у кожну, а не навколо `TabBarView`. Навколо `TabBarView` чи всього `NestedScrollView` потягування не оновлюватиме дані.
- Не передавайте цьому списку власний `ScrollController`, інакше app bar перестане згортатися під час прокручування.

---

Crafted with ❤️ by [DriveCode](https://drivecode.ai)
