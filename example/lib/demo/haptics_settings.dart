/// Which events of the demo screen vibrate the device.
///
/// Not part of the address of the app, because a link should not make a phone
/// vibrate.
typedef HapticsSettings = ({bool refresh, bool loadMore});

/// The settings the app starts with: nothing vibrates.
const HapticsSettings defaultHaptics = (refresh: false, loadMore: false);
