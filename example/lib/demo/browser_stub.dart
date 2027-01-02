/// Opens [url] in a new browser tab and returns whether that is possible.
///
/// Only the web build opens links. Elsewhere this returns false, so that the
/// caller can offer the address instead.
bool openLink(Uri url) => false;

/// Goes back one entry in the history of the browser and returns whether that
/// is possible.
///
/// Only the web build has a history.
bool goBack() => false;
