/*
    Based on original work by Jpeng (peng8350@gmail.com)
    Original repository: https://github.com/xxzj990-game/flutter_pulltorefresh

    Modified and maintained by Drivecode Team
    Modifications include bug fixes, refactoring, enhancements
    This file is part of the pullex package.
 */

/// Pull-to-refresh and load-more for Flutter scroll views.
///
/// Wrap a scroll view in [PullexRefresh] to add a header that refreshes when
/// the user pulls down and, with `enablePullUp`, a footer that loads more
/// when the user scrolls to the end. The app reports the outcome of
/// [PullexRefresh.onRefresh] and [PullexRefresh.onLoading] through a
/// [RefreshController], which can also start a refresh or a load from code.
/// With [PullexRefresh.onRefreshAsync] and [PullexRefresh.onLoadingAsync]
/// instead, the returned `Future` completes or fails the header and footer.
/// A [RefreshConfiguration] above one or more refreshers sets their shared
/// defaults.
///
/// Built-in headers: [BaseHeader], [MaterialHeader], [WaterDropHeader],
/// [WaterDropMaterialHeader], [StretchCircleHeader] and [TwoLevelHeader].
/// The built-in footer is [BaseFooter]. [CustomHeader] and [CustomFooter]
/// build an indicator from the current status, and [HeaderLinkProxy] and
/// [FooterLinkProxy] drive a header or footer placed outside the scroll view,
/// for example in an app bar. [PullexLocalizations] translates the indicator
/// texts into 12 languages.
///
/// ```dart
/// final RefreshController controller = RefreshController();
///
/// PullexRefresh(
///   controller: controller,
///   onRefresh: () async {
///     await reload();
///     controller.refreshCompleted();
///   },
///   child: ListView(children: items),
/// )
/// ```
library;

export 'src/refresh/pullex_refresh.dart';
export 'src/refresh/refresh_notifier.dart';
export 'src/refresh/refresh_controller.dart';
export 'src/refresh/refresh_configuration.dart';

export 'src/link_proxy/header_link_proxy.dart';
export 'src/link_proxy/footer_link_proxy.dart';

export 'src/header/base_header.dart';
export 'src/header/water_drop_header.dart';
export 'src/header/custom_header.dart';
export 'src/header/material_header.dart';
export 'src/header/stretch_header.dart';
export 'src/header/two_level_header.dart';

export 'src/internal/pullex_localizations.dart';
