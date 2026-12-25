import 'package:web/web.dart' as web;

/// Opens [url] in a new browser tab and returns true.
///
/// Call it directly from a tap or key handler: browsers block new tabs that
/// the user did not ask for.
bool openLink(Uri url) {
  web.window.open(url.toString(), '_blank', 'noopener');
  return true;
}
