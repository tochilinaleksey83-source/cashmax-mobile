package ru.cashmax.app;

import android.app.Activity;
import android.nfc.NfcAdapter;
import android.nfc.NdefMessage;
import android.nfc.NdefRecord;
import android.nfc.tech.Ndef;
import android.nfc.Tag;
import androidx.annotation.NonNull;
import com.getcapacitor.JSObject;
import com.getcapacitor.Plugin;
import com.getcapacitor.PluginCall;
import com.getcapacitor.PluginMethod;
import com.getcapacitor.annotation.CapacitorPlugin;
import java.util.Arrays;

/**
 * CashmaxNfc — нативное чтение NFC-меток для обёртки Capacitor.
 * Приложение CashMax вызывает его первым (до Web NFC): window.Capacitor.Plugins.CashmaxNfc.read()
 * Ожидает метку NDEF с текстовой записью формата «Магазин Сумма».
 */
@CapacitorPlugin(name = "CashmaxNfc")
public class CashmaxNfcPlugin extends Plugin {
    private PluginCall pending;
    private final NfcAdapter.ReaderCallback reader = this::handle;

    @PluginMethod
    public void read(PluginCall call) {
        Activity a = getActivity();
        NfcAdapter ad = a == null ? null : NfcAdapter.getDefaultAdapter(a);
        if (ad == null) { call.reject("NFC недоступен на этом устройстве"); return; }
        if (!ad.isEnabled()) { call.reject("NFC выключен — включите его в настройках Android"); return; }
        pending = call;
        a.runOnUiThread(() -> ad.enableReaderMode(a, reader,
                NfcAdapter.FLAG_READER_NFC_A | NfcAdapter.FLAG_READER_NFC_B
                        | NfcAdapter.FLAG_READER_SKIP_NDEF_CHECK, null));
    }

    private void handle(@NonNull Tag tag) {
        final Activity a = getActivity();
        String text = "";
        try (Ndef ndef = Ndef.get(tag)) {
            if (ndef != null) {
                ndef.connect();
                NdefMessage m = ndef.getNdefMessage();
                ndef.close();
                if (m != null) {
                    for (NdefRecord r : m.getRecords()) {
                        if (r.getTnf() == NdefRecord.TNF_WELL_KNOWN
                                && Arrays.equals(r.getType(), NdefRecord.RTD_TEXT)) {
                            byte[] p = r.getPayload();
                            text = new String(p, 1, p.length - 1, java.nio.charset.StandardCharsets.UTF_8);
                            break;
                        }
                    }
                }
            }
        } catch (Exception e) {
            final String msg = e.getMessage();
            if (a != null) a.runOnUiThread(() -> {
                NfcAdapter ad = NfcAdapter.getDefaultAdapter(a);
                if (ad != null) ad.disableReaderMode(a);
                if (pending != null) { pending.reject("Ошибка чтения метки: " + msg); pending = null; }
            });
            return;
        }
        final String t = text;
        if (a != null) a.runOnUiThread(() -> {
            NfcAdapter ad = NfcAdapter.getDefaultAdapter(a);
            if (ad != null) ad.disableReaderMode(a);
            if (pending != null) {
                JSObject o = new JSObject();
                o.put("text", t);
                pending.resolve(o);
                pending = null;
            }
        });
    }
}
