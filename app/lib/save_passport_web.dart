import 'dart:js_interop';

@JS('savePassport')
external void _download(JSString pdf);
Future<bool> savePassport(String pdf) async {
  _download(pdf.toJS);
  return true;
}

@JS('window.open')
external void _open(JSString address, JSString target, JSString features);
Future<bool> openLink(String address) async {
  _open(address.toJS, '_blank'.toJS, 'noopener'.toJS);
  return true;
}
