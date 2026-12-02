import 'dart:js_interop';

@JS('window.location')
external _BrowserLocation get _browserLocation;

extension type _BrowserLocation._(JSObject _) implements JSObject {
  external void assign(String url);
}

/// Redireciona a aba atual na Web preservando o contexto `this` de `window.location`.
void redirectWebWindow(String url) {
  _browserLocation.assign(url);
}
