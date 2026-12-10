# FAQ — pullex

---

## Frequently Asked Questions

### 1️⃣ How to monitor the ScrollView position? Should I use ScrollController.addListener?

→ Yes. Pass your own ScrollController to the child ScrollView → and add addListener. Inside a NestedScrollView, do not: see the [usage notes](NOTICE.md#nestedscrollview).

---

### 2️⃣ What is `RefreshController.position` for?

→ `position` is the ScrollPosition of the scroll view that holds the header and footer. Use it to control the scroll manually (for example, scroll to the bottom in a chat), without requiring your own ScrollController.  
→ It is null until the header or footer has been built. RefreshController has no `scrollController`; to use your own, pass it to the child ScrollView or to `PullexRefresh.scrollController`.

---

### 3️⃣ Error "Horizontal viewport was given unbounded height." How to solve?

→ Child (like PageView) must be wrapped in a container with constrained height.

---

### 4️⃣ I want to disable pull-up loading when the content does not fill the screen, but my item heights are dynamic. How to solve?

→ Use `hideFooterWhenNotFull` in RefreshConfiguration.

---

### 5️⃣ Can the indicator use custom frame animation (GIF)?

→ Yes. Build the indicator with `CustomHeader` or `CustomFooter` and play the frames yourself, for example with [flutter_gifimage](https://github.com/peng8350/flutter_gifimage). `example/lib/ui/custom_header/custom_header_example.dart` shows a `CustomHeader` that follows the pull offset (`onOffsetChange`) and the status.

---

### 6️⃣ How to configure Spring Description parameters? How to achieve desired rebound effect?

→ The spring-back after a pull, a refresh or a load follows the list's own ScrollPhysics, so change the rebound there (for example, `BouncingScrollPhysics` or your own subclass). You need to understand the Flutter physics API. It requires some basic physics/math knowledge.  
→ `springDescription` in RefreshConfiguration (default `SpringDescription(mass: 2.2, stiffness: 150, damping: 16)`) only settles an open second floor (`TwoLevelHeader` with `enableScrollWhenTwoLevel`).

---

### 7️⃣ On Android, when using the `LoadStyle.showAlways` footer style, how to disable bounce?

→ With the default Android (non-bouncing) physics, `maxUnderScrollExtent` is already `0.0`. With `BouncingScrollPhysics`, set `RefreshConfiguration(maxUnderScrollExtent: 0.0)`; the list then stops at the end of the footer.

---

### 8️⃣ I want to start loading when the user scrolls halfway, not at the bottom. How to configure?

→ Use `footerTriggerDistance` in RefreshConfiguration. You can calculate height via MediaQuery or LayoutBuilder.

---

### 9️⃣ Why does ListView not scroll to top on iOS status bar double-tap?

→ If you pass ScrollController to child, it is not PrimaryScrollController → auto scroll will not work. Also check Scaffold hierarchy.

---

### 10️⃣ Why is part of the list hidden when using CupertinoNavigationBar?

→ CustomScrollView does not inject padding (like BoxScrollView). You need to add padding or SafeArea manually.

---

### 11️⃣ Is the package compatible with other gesture libraries?

→ `pullex` follows the pull through the scroll position and its ScrollPhysics, not through GestureDetector or NotificationListener (the only GestureDetector is the footer's tap-to-load) → it should be compatible with most gesture libraries. Some edge cases may require custom ScrollPhysics.

---

### 12️⃣ I want footer to stick to content in "no more data" state, but stay at bottom otherwise. Is this possible?

→ Yes, this is the default: when `shouldFooterFollowWhenNotFull` in RefreshConfiguration is null, only a footer in `LoadStatus.noMore` follows the content. Set it to choose other statuses.

---

### 13️⃣ Why is SingleChildScrollView not supported?

→ SingleChildScrollView uses SingleChildViewport → cannot add header/footer. Use a ListView instead, or pass the content itself as PullexRefresh child. For a Column, set `mainAxisSize: MainAxisSize.min`, otherwise long content overflows.

---

### 14️⃣ Why doesn’t refresh or load more trigger when pulling to max distance?

→ On Android (non-bouncing physics) a pull stops at the header height plus `maxOverScrollExtent`. If you set `maxOverScrollExtent`, make sure that limit is larger than `headerTriggerDistance` (and `twiceTriggerDistance` for TwoLevelHeader). Load more starts when the scroll comes within `footerTriggerDistance` of the end.

---

### 15️⃣ Why does scrolling performance degrade with a large amount of data?

→ Often caused by using `shrinkWrap = true` and `NeverScrollableScrollPhysics`. The correct way is to use ScrollView directly as PullexRefresh child.

---

Crafted with ❤️ by [DriveCode](https://drivecode.ai)
