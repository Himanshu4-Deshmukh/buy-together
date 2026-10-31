{{flutter_js}}
{{flutter_build_config}}

// Load the app without registering Flutter's deprecated service worker, so a
// stale cached build can never leave the page blank.
_flutter.loader.load();
