// Configure le dossier android/ créé par `flutter create` : nom de l'app et version minimale d'Android.
// Lancé automatiquement par le robot de construction. Peut être relancé sans risque.
import 'dart:io';

void main() {
  var ok = true;
  ok &= _manifest();
  ok &= _gradle();
  stdout.writeln(ok ? '\nTerminé.' : '\nCertains fichiers n\'ont pas pu être modifiés (voir ci-dessus).');
}

bool _manifest() {
  final f = File('android/app/src/main/AndroidManifest.xml');
  if (!f.existsSync()) return _missing(f.path);
  var s = f.readAsStringSync();
  if (s.contains('android:label="Footy Polytech"')) return _already(f.path);
  if (!s.contains('android.permission.INTERNET')) {
    final open = s.indexOf('<manifest');
    final end = open < 0 ? -1 : s.indexOf('>', open);
    if (end < 0) return _failed(f.path);
    s = '${s.substring(0, end + 1)}\n    <uses-permission android:name="android.permission.INTERNET"/>'
        '\n    <uses-permission android:name="android.permission.POST_NOTIFICATIONS"/>${s.substring(end + 1)}';
  }
  s = s.replaceFirst(RegExp(r'android:label="[^"]*"'), 'android:label="Footy Polytech"');
  f.writeAsStringSync(s);
  return _done(f.path);
}

bool _gradle() {
  final kts = File('android/app/build.gradle.kts');
  final groovy = File('android/app/build.gradle');
  if (kts.existsSync()) {
    var s = kts.readAsStringSync();
    if (s.contains('minSdk = 23')) return _already(kts.path);
    s = s.replaceFirst(RegExp(r'minSdk\s*=\s*flutter\.minSdkVersion'), 'minSdk = 23');
    if (!s.contains('minSdk = 23')) return _failed(kts.path);
    kts.writeAsStringSync(s);
    return _done(kts.path);
  }
  if (groovy.existsSync()) {
    var s = groovy.readAsStringSync();
    if (s.contains('minSdkVersion 23')) return _already(groovy.path);
    s = s.replaceFirst(RegExp(r'minSdk(Version)?\s+flutter\.minSdkVersion'), 'minSdkVersion 23');
    if (!s.contains('minSdkVersion 23')) return _failed(groovy.path);
    groovy.writeAsStringSync(s);
    return _done(groovy.path);
  }
  return _missing('android/app/build.gradle(.kts)');
}

bool _done(String p) {
  stdout.writeln('✓ $p modifié');
  return true;
}

bool _already(String p) {
  stdout.writeln('· $p déjà configuré');
  return true;
}

bool _missing(String p) {
  stdout.writeln('✗ $p introuvable.');
  return false;
}

bool _failed(String p) {
  stdout.writeln('✗ $p : format inattendu.');
  return false;
}
