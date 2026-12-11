import 'dart:js_interop';

@JS('document')
external _Document get _document;

extension type _Document(JSObject _) implements JSObject {
  external _Element get documentElement;
  external _Element? get fullscreenElement;
  external bool? get fullscreenEnabled;
  external JSPromise<JSAny?> exitFullscreen();
  external void addEventListener(String type, JSFunction listener);
  external void removeEventListener(String type, JSFunction listener);
}

extension type _Element(JSObject _) implements JSObject {
  external JSPromise<JSAny?> requestFullscreen();
}

bool get _isFullscreen =>
    _document.fullscreenElement == _document.documentElement;

void Function() listenToBrowserFullscreen(void Function(bool) onChange) {
  final listener = (() => onChange(_isFullscreen)).toJS;
  _document.addEventListener('fullscreenchange', listener);
  return () => _document.removeEventListener('fullscreenchange', listener);
}

Future<void> setBrowserFullscreen(bool enabled) async {
  if (enabled == _isFullscreen) return;
  try {
    if (enabled) {
      if (_document.fullscreenEnabled != true) return;
      await _document.documentElement.requestFullscreen().toDart;
    } else {
      await _document.exitFullscreen().toDart;
    }
  } catch (_) {
    // Keep in-page fullscreen available when the browser denies the request.
  }
}
