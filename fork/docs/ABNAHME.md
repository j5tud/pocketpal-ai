# Abnahme Lauf 5 (2026-12-06): Geräteauswahl-Fix und F16-Vergleich

## Build (lokal)

`./fork/build-local.sh` baut aus demselben Commit `fork/out/pocketpal-vulkan-<sha>-f16off-true.apk` und `…-f16off-false.apk`. Aufs Handy: `./fork/publish-apks.sh` lädt beide als Pre-Release ins private Repo (einmalig `gh auth login`); am Handy im Browser unter Releases herunterladen. Beide haben dieselbe Paket-ID und Version: nacheinander **drüber installieren**, nicht deinstallieren, sonst sind die Modelle weg. Welche Variante gerade installiert ist, zeigt die App nicht an: Dateinamen notieren. Eine Kontrolle per logcat ist unsicher: ggml-vulkan gibt die Zeile `fp16: …` nur auf Debug-Level aus (`GGML_LOG_DEBUG`). Dass der Schalter wirkt, ist im Quellcode belegt (rc.11 `ggml-vulkan.cpp:4354–4356`: `device->fp16 = !force_disable_f16 && fp16_storage && fp16_compute`).

## Fehler 1–3

| Prüfpunkt | Erwartet | Ergebnis |
|---|---|---|
| CPU wählen | Slider gesperrt auf 0, „Ebenen auf GPU: 0“ | |
| GPU wählen | vorheriger Schichtwert (z. B. 99) zurück | |
| Auswahl weicht vom geladenen Modell ab | Hinweis „Modell muss neu geladen werden …“ unter dem Slider | |
| GPU (Vulkan) gewählt | kein „Pure Q4_0 … OpenCL“-Hinweis | |
| Benchmark-Karte | neue Zeile `Active: GPU (Vulkan0)` bzw. `Active: CPU (…)` | |

## Messprotokoll

Gleich für alle Läufe: PP 128, TG 32, PL 1, 3 Wdh., Kontext 8092, Batch/UBatch 512, 4 Threads, FA aus, KV f16/f16. **Keine Downloads im Hintergrund**, Ladezustand notieren. Nach Gerätewechsel Modell neu laden; je Zelle zwei Durchläufe, der **zweite zählt**. Die Zeile `Active:` der Karte mit eintragen.

| APK | Modell | Gerät | PP t/s | TG t/s | Speicher | Active |
|---|---|---|---|---|---|---|
| f16off-true | Qwen2.5-Coder-7B Q4_K_M | CPU | | | | |
| f16off-true | Qwen2.5-Coder-7B Q4_K_M | GPU 99 | | | | |
| f16off-false | Qwen2.5-Coder-7B Q4_K_M | CPU | | | | |
| f16off-false | Qwen2.5-Coder-7B Q4_K_M | GPU 99 | | | | |
| besseres APK | Dolphin3.0-Llama3.1-8B Q6_K | CPU | | | | |
| besseres APK | Dolphin3.0-Llama3.1-8B Q6_K | GPU 99 | | | | |
| besseres APK | Dark-Oddity-12B-v2.1 Q4_K_M (7,28 GB) | CPU | | | | |
| besseres APK | Dark-Oddity-12B-v2.1 Q4_K_M (7,28 GB) | GPU 99 | | | | |

Antwortgleichheit (Grün-Kriterium): gleicher Prompt, Temperatur 0, CPU und GPU, beide Antworten sichern.

---

# Abnahme: Build mit GPU-Fix und Deutsch

## 1. GPU (Kernproblem)

Befund aus Lauf #2: Die Einstellungen zeigten „CPU only – No hardware accelerators detected“.

Vermutete Ursache: ggml meldet die Mali über Vulkan als integrierte GPU (`igpu`, gemeinsamer Speicher). PocketPal suchte nur nach `type === 'gpu'` und fand deshalb nichts. Nicht ausgeschlossen ist, dass die Vulkan-Bibliothek gar nicht geladen wurde. Die neue Diagnosezeile trennt beide Fälle.

Änderung: `gpu` und `igpu` zählen jetzt beide als GPU. In den Einstellungen unter der Geräteauswahl steht neu:

- `Backends: …` mit allen Geräten, die llama.rn meldet, als `Backend/Typ/Name`
- nach dem Laden eines Modells `Lib: …`, die tatsächlich geladene Native-Bibliothek

| Prüfpunkt | Erwartet | Ergebnis |
|---|---|---|
| Zeile `Backends` | enthält `Vulkan/igpu/Vulkan0` | |
| Geräteauswahl | Buttons `CPU` und `GPU (Vulkan)` | |
| Nach Modell-Laden mit GPU | `Lib: rnllama_jni_v8_2_dotprod_i8mm_vulkan` und `Active: GPU (…)` | |
| Gleiche Frage GPU und CPU | inhaltlich gleiche Antwort | |
| Geschwindigkeit (2. Lauf zählt) | GPU schneller als CPU | |

Wenn `Backends` nur `CPU/cpu/CPU` zeigt, wurde die Vulkan-Variante nicht geladen. Dann bitte Screenshot der Zeile schicken.

## 2. Deutsch

Deutsch war im Projekt als Datei vorhanden, aber nicht freigeschaltet. Einstellungen → Sprache → `Deutsch (DE)`.

- 89 fehlende Texte übersetzt (Spracheingabe, Sprachmodus, Plus, Projektionsmodell)
- 19 englisch gebliebene Texte übersetzt (Exportieren, Herunterladen, Systemprompt, …)
- 2 kaputte Platzhalter repariert (`{{messing}}`, `{{count}`), die in der App als Rohtext erschienen wären
- „Speculative Decoding“ war als „spekulative Entschlüsselung“ übersetzt, jetzt „Spekulatives Dekodieren“
- Anrede: „Sie“, wie im überwiegenden Teil der Datei (229 zu 5)

| Prüfpunkt | Ergebnis |
|---|---|
| Sprache umschaltbar, App vollständig deutsch | |
| Datumsangaben deutsch (z. B. im Chatverlauf) | |
| Keine abgeschnittenen Texte in Buttons | |
| Sprachmodus-/Plus-Texte lesen sich natürlich | |

Bekannt und offen: Der ältere Sprachmodus-Block duzt („Spreche“, „Versuche es“). Bestehende Texte wurden nicht vollständig gegengelesen, nur die geänderten.

## 3. Übersetzung für das Hauptprojekt

Branch `i18n-de` auf Basis des aktuellen `main`, unabhängig vom Vulkan-Umbau. Geprüft: Locale-Tests (115/115), TypeScript, Font-Check (`verify:fonts`).

Nach der Abnahme hier: Pull Request von `FenrisSulfr:i18n-de` nach `a-ghorbani:main` öffnen. Wichtig: Upstream übersetzt möglicherweise über ein Übersetzungsportal; vorher im Projekt prüfen, ob Übersetzungs-PRs direkt angenommen werden.
