/*
    Based on original work by Jpeng (peng8350@gmail.com)
    Original repository: https://github.com/xxzj990-game/flutter_pulltorefresh

    Modified and maintained by Drivecode Team
    Modifications include bug fixes, refactoring, enhancements
    This file is part of the pullex package.
 */

import 'package:flutter/widgets.dart';
import 'package:pullex/pullex.dart';
import 'package:pullex/src/internal/theme_bridge.dart';

/// How a [TwoLevelHeader] is placed relative to the scroll content.
enum TwoLevelDisplayAlignment {
  /// The header sits behind the content and grows with the pull, so its
  /// [TwoLevelHeader.decoration] is revealed from the top down.
  fromTop,

  /// Laid out the same way as [fromTop].
  fromCenter,

  /// The header is as tall as the viewport and moves down with the content,
  /// so its [TwoLevelHeader.decoration] is revealed from the bottom up.
  fromBottom,
}

// The text and icons sit on the decoration, not on the theme background, so
// their default is a fixed color that reads on the default red fill (5:1)
// and on lighter decorations.
const Color _foreground = Color(0xFF212121);

/// A header with a second floor, like the one in the Taobao and Ctrip apps.
///
/// A short pull refreshes like [BaseHeader]. With
/// [PullexRefresh.enableTwoLevel] set, a pull past
/// [RefreshConfiguration.twiceTriggerDistance] shows [canTwoLevelText], and
/// releasing it opens [twoLevelWidget] over the whole viewport. Call
/// [RefreshController.twoLevelComplete] to close the second floor again.
///
/// The second floor below is an image with a back button:
///
/// ```dart
/// TwoLevelHeader(
///   textStyle: const TextStyle(color: Colors.white),
///   displayAlignment: TwoLevelDisplayAlignment.fromTop,
///   decoration: const BoxDecoration(
///     image: DecorationImage(
///       image: AssetImage('images/secondfloor.jpg'),
///       fit: BoxFit.cover,
///       alignment: Alignment.topCenter,
///     ),
///   ),
///   twoLevelWidget: Container(
///     alignment: Alignment.bottomLeft,
///     decoration: const BoxDecoration(
///       image: DecorationImage(
///         image: AssetImage('images/secondfloor.jpg'),
///         fit: BoxFit.cover,
///         alignment: Alignment.topCenter,
///       ),
///     ),
///     child: Builder(
///       // A context below the header, so PullexRefresh.of finds it.
///       builder: (context) => IconButton(
///         icon: const Icon(Icons.arrow_back_ios, color: Colors.white),
///         onPressed: () =>
///             PullexRefresh.of(context)!.controller.twoLevelComplete(),
///       ),
///     ),
///   ),
/// )
/// ```
class TwoLevelHeader extends StatelessWidget {
  /// The background of the header outside the second floor, usually a color
  /// or an image.
  ///
  /// Defaults to a `Colors.redAccent` fill.
  final BoxDecoration? decoration;

  /// The second floor, shown instead of the header content while it opens,
  /// stays open and closes.
  ///
  /// That is the [RefreshStatus.twoLevelOpening], [RefreshStatus.twoLeveling]
  /// and [RefreshStatus.twoLevelClosing] statuses.
  final Widget? twoLevelWidget;

  /// How the header is placed relative to the scroll content.
  ///
  /// [TwoLevelDisplayAlignment.fromBottom] uses [RefreshStyle.follow]; the
  /// other values use [RefreshStyle.behind]. Defaults to
  /// [TwoLevelDisplayAlignment.fromBottom].
  final TwoLevelDisplayAlignment displayAlignment;

  /// The text shown while releasing would start a refresh
  /// ([RefreshStatus.canRefresh]).
  ///
  /// Defaults to the [PullexLocalizations] text for the current locale, or
  /// English without them.
  final String? releaseText;

  /// The text shown at rest and while pulling short of the trigger
  /// ([RefreshStatus.idle]).
  ///
  /// Defaults to the [PullexLocalizations] text for the current locale, or
  /// English without them.
  final String? idleText;

  /// The text shown while refreshing ([RefreshStatus.refreshing]).
  ///
  /// Defaults to the [PullexLocalizations] text for the current locale, or
  /// English without them.
  final String? refreshingText;

  /// The text shown after a successful refresh ([RefreshStatus.completed]).
  ///
  /// Defaults to the [PullexLocalizations] text for the current locale, or
  /// English without them.
  final String? completeText;

  /// The text shown after a failed refresh ([RefreshStatus.failed]).
  ///
  /// Defaults to the [PullexLocalizations] text for the current locale, or
  /// English without them.
  final String? failedText;

  /// The text shown while releasing would open the second floor
  /// ([RefreshStatus.canTwoLevel]).
  ///
  /// Defaults to the [PullexLocalizations] text for the current locale, or
  /// English without them.
  final String? canTwoLevelText;

  /// The icon shown while releasing would start a refresh
  /// ([RefreshStatus.canRefresh]).
  ///
  /// Defaults to a near-black refresh icon, like [textStyle].
  final Widget? releaseIcon;

  /// The icon shown at rest and while pulling short of the trigger
  /// ([RefreshStatus.idle]).
  ///
  /// Defaults to a near-black downward arrow, like [textStyle].
  final Widget? idleIcon;

  /// The icon shown while refreshing ([RefreshStatus.refreshing]).
  ///
  /// Defaults to a Cupertino spinner on iOS and a Material one elsewhere.
  final Widget? refreshingIcon;

  /// The icon shown after a successful refresh ([RefreshStatus.completed]).
  ///
  /// Defaults to a near-black check mark, like [textStyle].
  final Widget? completeIcon;

  /// The icon shown after a failed refresh ([RefreshStatus.failed]).
  ///
  /// Defaults to a near-black error icon, like [textStyle].
  final Widget? failedIcon;

  /// The icon shown while releasing would open the second floor
  /// ([RefreshStatus.canTwoLevel]).
  ///
  /// Defaults to no icon.
  final Widget? canTwoLevelIcon;

  /// The gap between the icon and the text, in logical pixels.
  ///
  /// Defaults to 15.
  final double spacing;

  /// Where the icon sits relative to the text.
  ///
  /// Defaults to [IconPosition.left].
  final IconPosition iconPos;

  /// The style of the status text.
  ///
  /// Defaults to near-black (`Color(0xFF212121)`), which reads on the
  /// default red [decoration] whatever the theme.
  final TextStyle textStyle;

  /// The space the header takes above the content while refreshing, in
  /// logical pixels.
  ///
  /// Defaults to 80.
  final double height;

  /// How long the completed or failed status stays visible before the header
  /// springs back.
  ///
  /// Defaults to 600 milliseconds.
  final Duration completeDuration;

  /// Creates a header with a second floor.
  const TwoLevelHeader(
      {super.key,
      this.height = 80.0,
      this.decoration,
      this.displayAlignment = TwoLevelDisplayAlignment.fromBottom,
      this.completeDuration = const Duration(milliseconds: 600),
      this.textStyle = const TextStyle(color: _foreground),
      this.releaseText,
      this.refreshingText,
      this.canTwoLevelIcon,
      this.canTwoLevelText,
      this.completeText,
      this.failedText,
      this.idleText,
      this.iconPos = IconPosition.left,
      this.spacing = 15.0,
      this.refreshingIcon,
      this.failedIcon = const Icon(PullexIcons.error, color: _foreground),
      this.completeIcon = const Icon(PullexIcons.done, color: _foreground),
      this.idleIcon = const Icon(PullexIcons.arrowDownward, color: _foreground),
      this.releaseIcon = const Icon(PullexIcons.refresh, color: _foreground),
      this.twoLevelWidget});

  @override
  Widget build(BuildContext context) {
    return BaseHeader(
      refreshStyle: displayAlignment == TwoLevelDisplayAlignment.fromBottom
          ? RefreshStyle.follow
          : RefreshStyle.behind,
      height: height,
      refreshingIcon: refreshingIcon,
      refreshingText: refreshingText,
      releaseIcon: releaseIcon,
      releaseText: releaseText,
      completeDuration: completeDuration,
      canTwoLevelIcon: canTwoLevelIcon,
      canTwoLevelText: canTwoLevelText,
      failedIcon: failedIcon,
      failedText: failedText,
      idleIcon: idleIcon,
      idleText: idleText,
      completeIcon: completeIcon,
      completeText: completeText,
      spacing: spacing,
      textStyle: textStyle,
      iconPos: iconPos,
      outerBuilder: (child) {
        final RefreshStatus? mode =
            PullexRefresh.of(context)!.controller.headerStatus;
        final bool isTwoLevel = (mode == RefreshStatus.twoLevelClosing ||
            mode == RefreshStatus.twoLeveling ||
            mode == RefreshStatus.twoLevelOpening);
        if (displayAlignment == TwoLevelDisplayAlignment.fromBottom) {
          return Container(
            decoration: !isTwoLevel
                ? (decoration ?? BoxDecoration(color: PullexColors.redAccent))
                : null,
            height: PullexRefresh.ofState(context)!.viewportExtent,
            alignment: isTwoLevel ? null : Alignment.bottomCenter,
            child: isTwoLevel
                ? twoLevelWidget
                : Padding(
                    child: child,
                    padding: EdgeInsets.only(bottom: 15),
                  ),
          );
        } else {
          return Container(
            child: isTwoLevel
                ? twoLevelWidget
                : Container(
                    decoration: !isTwoLevel
                        ? (decoration ??
                            BoxDecoration(color: PullexColors.redAccent))
                        : null,
                    alignment: Alignment.bottomCenter,
                    child: child,
                    padding: EdgeInsets.only(bottom: 15),
                  ),
          );
        }
      },
    );
  }
}
