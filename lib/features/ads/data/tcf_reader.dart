/// Reads the two TCF keys the consent platform stores (FEAT-025 FR-4, CR-1; T01 V4: UMP writes
/// them to the app's default SharedPreferences). Reads nothing else.
library;

import 'package:jni/jni.dart';
import 'package:jni_flutter/jni_flutter.dart';

/// `gdprApplies`: 1 when GDPR applies. `purposeConsents`: one character per TCF purpose,
/// purpose 1 first; null when the key is absent.
typedef TcfSignal = ({int gdprApplies, String? purposeConsents});

abstract interface class TcfReader {
  /// Null when the signal cannot be read; callers treat that as refused (fail closed).
  TcfSignal? read();
}

/// [TcfReader] on Android `SharedPreferences` through `jni`.
class AndroidTcfReader implements TcfReader {
  const AndroidTcfReader();

  @override
  TcfSignal? read() {
    final held = <JObject>[];
    T keep<T extends JObject?>(T o) {
      if (o != null) held.add(o);
      return o;
    }

    try {
      final context = androidApplicationContext;
      final contextClass = keep(JClass.forName('android/content/Context'));
      final prefsClass = keep(JClass.forName('android/content/SharedPreferences'));
      final package = keep(contextClass.instanceMethodId('getPackageName', '()Ljava/lang/String;').call(context, JString.type, []));
      final name = keep('${package.toDartString()}_preferences'.toJString());
      final prefs = keep(contextClass
          .instanceMethodId('getSharedPreferences', '(Ljava/lang/String;I)Landroid/content/SharedPreferences;')
          .call(context, JObject.type, [name, 0]));
      final appliesKey = keep('IABTCF_gdprApplies'.toJString());
      final purposeKey = keep('IABTCF_PurposeConsents'.toJString());
      final applies = prefsClass.instanceMethodId('getInt', '(Ljava/lang/String;I)I').call(prefs, jint.type, [appliesKey, 0]);
      final purposes = prefsClass
          .instanceMethodId('getString', '(Ljava/lang/String;Ljava/lang/String;)Ljava/lang/String;')
          .callNullable(prefs, JString.type, [purposeKey, null]);
      final text = purposes?.toDartString(releaseOriginal: true);
      return (gdprApplies: applies, purposeConsents: text);
    } on Object {
      return null;
    } finally {
      for (final o in held) {
        o.release();
      }
    }
  }
}
