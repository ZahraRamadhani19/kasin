import 'package:web/web.dart' as web;

/// Menghapus layar loading HTML (dari web/index.html) setelah Flutter tampil.
void removeWebSplash() {
  web.document.getElementById('kasin-splash')?.remove();
}
