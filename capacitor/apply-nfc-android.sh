#!/usr/bin/env bash
# Автоматическая установка CashmaxNfc (нативный NFC) в android/ проекта Capacitor.
# Запускать ПОСЛЕ `npx cap add android`: bash capacitor/apply-nfc-android.sh
set -euo pipefail
cd "$(dirname "$0")/.."

MANIFEST="android/app/src/main/AndroidManifest.xml"
PLUGIN_DIR="android/app/src/main/java/ru/cashmax/app"

if [ ! -f "$MANIFEST" ]; then
  echo "ОШИБКА: $MANIFEST не найден — сначала выполните: npx cap add android" >&2
  exit 1
fi

# 1. Копируем плагин (пакет ru.cashmax.app совпадает с appId из capacitor.config.json)
mkdir -p "$PLUGIN_DIR"
rm -f "$PLUGIN_DIR/CashmaxNfcPlugin.java"
cat capacitor/CashmaxNfcPlugin.java > "$PLUGIN_DIR/CashmaxNfcPlugin.java"
echo "OK: CashmaxNfcPlugin.java → $PLUGIN_DIR"

# 2. Разрешение NFC в манифесте (идемпотентно)
if ! grep -q 'android.permission.NFC' "$MANIFEST"; then
  sed -i 's|<application|<uses-permission android:name="android.permission.NFC" />\n    <application|' "$MANIFEST"
fi
grep -q 'android.permission.NFC' "$MANIFEST" \
  && echo "OK: разрешение NFC в AndroidManifest.xml" \
  || { echo "ВНИМАНИЕ: вставьте вручную <uses-permission android:name=\"android.permission.NFC\" /> в $MANIFEST" >&2; exit 1; }

# 3. Регистрация плагина в MainActivity (Kotlin или Java; шаблоны Capacitor 6 бывают однострочными,
#    без super.onCreate — поэтому MainActivity переписывается целиком на канонический вариант)
MAIN=$(find android/app/src/main/java -maxdepth 6 -name 'MainActivity.kt' -o -name 'MainActivity.java' | head -n1)
if [ -z "$MAIN" ]; then
  echo "ВНИМАНИЕ: MainActivity не найден — зарегистрируйте плагин вручную: registerPlugin(CashmaxNfcPlugin) после super.onCreate" >&2
  exit 1
fi
if grep -q 'registerPlugin(CashmaxNfcPlugin' "$MAIN"; then
  echo "OK: плагин уже зарегистрирован в $(basename "$MAIN")"
else
  case "$MAIN" in
    *.kt)
      cat > "$MAIN" <<'KOT'
package ru.cashmax.app

import android.os.Bundle
import com.getcapacitor.BridgeActivity

class MainActivity : BridgeActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        registerPlugin(CashmaxNfcPlugin::class.java)
    }
}
KOT
      ;;
    *)
      cat > "$MAIN" <<'JAV'
package ru.cashmax.app;

import android.os.Bundle;
import com.getcapacitor.BridgeActivity;

public class MainActivity extends BridgeActivity {
    @Override
    public void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        registerPlugin(CashmaxNfcPlugin.class);
    }
}
JAV
      ;;
  esac
fi
grep -q 'registerPlugin(CashmaxNfcPlugin' "$MAIN" \
  && echo "OK: плагин зарегистрирован в $(basename "$MAIN")" \
  || { echo "ВНИМАНИЕ: не удалось зарегистрировать плагин — сделайте вручную" >&2; exit 1; }

echo "Готово: NFC-плагин установлен. Далее: npx cap sync android && сборка APK."
