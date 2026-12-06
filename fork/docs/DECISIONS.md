# PocketPal Vulkan-Fork: Entscheidungen und Log

Ziel: PocketPal nutzt auf dem Pixel 9 Pro XL (Mali-G715, GrapheneOS) die GPU über Vulkan.
Maschinenlesbare Fassung: `decisions.json`.

## Befund

- llama.rn baut für Android nur OpenCL und Hexagon. OpenCL läuft nur über eine Variante, die `hasAdreno` und Hexagon voraussetzt (`RNLlama.java`).
- Das npm-Paket von llama.rn schließt `ggml-vulkan` aus. Die Quellen kommen deshalb aus dem Git-Tag `v0.13.0-rc.9`.
- PocketPal sperrt zusätzlich in `deviceCapabilities.ts` (`no_adreno`) und setzt ohne Freigabe `no_gpu_devices: true`.

## Entscheidungen

| Datum | Entscheidung | Grund | Verworfen |
|---|---|---|---|
| 2026-11-06 | Fork statt Vorabmessung | Vulkan-Nutzen und Termux-Setup sind aus der Praxis bekannt | Erneute Messung in Termux |
| 2026-11-06 | Build über GitHub Actions | Vorgabe von San | Eigener PC, Frankfurt-Host, Cloud-Umgebung |
| 2026-11-06 | Eigene Variante `rnllama_v8_2_dotprod_i8mm_vulkan`, nur auf Nicht-Adreno geladen | Passt zum Variantenmodell, CPU-Fallback bleibt | Vulkan in vorhandene Varianten mischen |
| 2026-11-06 | Shader vor Gradle erzeugen | Kein Host-Tool im Android-Cross-Build | `ExternalProject` aus Upstream-CMake |
| 2026-11-06 | Feature-Tests mit `-O`, jeder Fehler heißt OFF | Behebt die Ursache des `shaderc`-Fehlers | Tests fest entfernen wie im Termux-Patch |
| 2026-11-06 | F16 als Build-Schalter, Standard an | Geringster Aufwand, Vergleich über zwei APKs | Schalter in der App (später möglich) |
| 2026-11-06 | Eigene Paket-ID `com.pocketpalai.vulkan`, Debug-Keystore | Parallelinstallation, stabile Signatur ohne Secret | Keystore pro Lauf (bricht Updates) |
| 2026-11-06 | Gegen `libvulkan.so`-Stub von API 29 linken | Lauf #1 scheiterte am Link: `vkGetPhysicalDeviceFeatures2` fehlt im API-24-Stub (minSdk 24) | minSdk der App auf 29 heben |
| 2026-12-03 | Neuer Branch `vulkan-mali-v1.25.1` statt Umbau von `vulkan-mali` | Rollback-Anker bleibt unverändert | Force-Push auf `vulkan-mali` |
| 2026-12-03 | Vulkan-Quellen per Glob `ggml-vulkan*.cpp` | Neue Upstream-Dateien brechen den Link nicht mehr | Feste Dateiliste |
| 2026-12-03 | Builds nur noch lokal, Actions-Workflow deaktiviert | Vorgabe von San | GitHub Actions |
| 2026-12-06 | CPU-Auswahl sperrt den Schicht-Slider auf 0, verwirft späte Slider-Schreibzugriffe; GPU stellt den letzten Schichtwert der Sitzung wieder her | Fehler 1 aus Gerätetest Lauf #4; im Test nachgestellt (Slider-Debounce schrieb 99 nach CPU-Auswahl zurück) | Nur `n_gpu_layers` im Store nullen (behebt den Rückschreib-Fall nicht); Hinweis ohne Sperre |
| 2026-12-06 | Hinweis „Neuladen nötig“ bei Abweichung zwischen Auswahl und geladenem Kontext, vorhandener Text `modelReloadNotice` | Benchmark lief nach CPU-Auswahl unbemerkt weiter auf dem alten Vulkan-Kontext; kein neuer Übersetzungstext | Automatisches Neuladen (invasiv, lädt 5–7 GB ungefragt) |
| 2026-12-06 | OpenCL-Hinweis nur bei OpenCL-GPU | Fehler 2: Hinweis erschien bei Vulkan und bei CPU | Hinweis für Vulkan umformulieren (keine belegte Vulkan-Quantisierungsempfehlung) |
| 2026-12-06 | Benchmark speichert das tatsächlich genutzte Backend (`context.gpu`, `devices`, `reasonNoGPU`, `androidLib`) | Fehler 3: Karte zeigte angeforderte Einstellungen; bei Vulkan0 mit 0 Schichten kann llama.cpp Prompt-Verarbeitung trotzdem auf die GPU auslagern | Bei 0 Schichten nur „CPU“ anzeigen (ggf. falsch bei Op-Offload) |
| 2026-12-06 | F16-Vergleich über zwei APKs aus demselben Commit, nur `-PvkDisableF16` unterscheidet sich; Skript `fork/build-local.sh` | Isoliert den F16-Effekt, kein Code nötig; zweiter Build inkrementell | Laufzeit-Schalter in der App (Native-Modul nötig, mehr Code); Shader-Features im selben Lauf (vermischt Effekte) |
| 2026-12-06 | Privates Repo `FenrisSulfr/pocketpal-vulkan` (nur Fork-Branches plus `main`), Actions dort aus | Öffentliches Repo legt Keystore und Fork-Stand offen; ein GitHub-Fork kann nicht privat werden. Konto `FenrisSulfr`, weil die Cloud-Sitzung so verbunden ist; unter `j5tud` darf sie keine Repos anlegen | Alles 1:1 spiegeln; leeres Repo |
| 2026-12-06 | Nach Lauf 5 Arbeit in einer lokalen Claude-Code-Sitzung auf dem Laptop (Linux) | Remote Control bietet die Laptop-Ordner Cloud-Sitzungen nicht an (Ursache offen); Builds sind ohnehin lokal | Weiter in der Cloud; nur Builds lokal |
| 2026-12-06 | `fork/setup-build-env.sh`: JDK 17, Node 22, SDK, NDK 27.3, CMake ohne sudo nach `~/.local/pocketpal-build` | Laptop hatte keine Build-Umgebung | Android Studio (schwerer, GUI); Distributionspakete (sudo, Versionen uneinheitlich) |
| 2026-12-06 | **Keine GitHub Actions, in keinem Repo, auf keinen Fall.** Gebaut wird nie über GitHub; Bauen ohne PC über eine eigene Umgebung | Vorgabe von San (absolut) | Actions im privaten Repo mit manuellem Start (vorgeschlagen, abgelehnt) |
| 2026-12-06 | Lokaler Release-Build: Node-Heap 4096 MB (`PP_NODE_HEAP_MB`), Metro 2 Worker (`PP_METRO_WORKERS` → `-PmetroMaxWorkers`) | Erster Laptop-Build (11 GiB RAM, 8 Kerne) brach nach 1 h 13 min im JS-Bundle ab: Babel/Metro-Durchläufe über `phonemize/dist/en-g2p.cjs` (4,3 MB, eine Zeile, TTS-Wörterbuch) sprengen den Standard-Heap von ~2 GB. In der Cloud nachgestellt (2 GB Heap → V8-OOM); mit 4 GB / 2 Workern 88 s, Spitze 3,1 GB je Worker, 4,5 GB alle Node-Prozesse. Gradle übergibt bei Hermes `--minify false` (Terser-Test mit 14 min war nicht repräsentativ) | Wörterbuch als JSON patchen (greift in Abhängigkeit ein, erst falls Heap nicht reicht); mehr Heap ohne Worker-Grenze (8 Kerne → 7 Worker, RAM-Druck) |
| 2026-12-06 | Bauen unterwegs auf dem Handy (Termux), bis der eigene Server steht; eigener Branch, nicht Teil der Messungen von Lauf 5. **Geparkt**, bis es gebraucht wird; Plan steht (Setup-Skript, Host-Erkennung in `build-local.sh`, APK-Suffix `-termux`) | Build muss gehen, wenn Laptop und PC nicht erreichbar sind; der Server ist in einem separaten Chat geplant und entschieden | Server stundenweise mieten; Laptop als SSH-Build-Host (beide brauchen Erreichbarkeit bzw. passen nicht zum Serverplan) |
| 2026-12-06 | APKs als Pre-Release im privaten Repo (`fork/publish-apks.sh`), verweigert öffentliche Repos | Handy ohne Umweg über den Laptop, auch ohne WLAN; jedes gemessene APK mit Commit und SHA-256 archiviert | APKs in Git committen (100-MB-Limit, bläht History); `adb` über WLAN (Handy nicht im WLAN, kein Archiv) |
| 2026-12-06 | Fork-Tests grün (PR #2, Branch `chore/fork-tests-green`): Upstream-`ci.yml`/`release.yml` unverändert zurück, Tests kennen Deutsch und `GGML_VK_DISABLE_F16` | 5 Tests in 6 Suites waren schon auf `dc6df80` rot; Workflows bleiben im Fork wirkungslos (nur `main` bzw. manuell, Actions aus) | Tests abschalten oder löschen; Workflows mit geänderten Triggern (Tests prüfen den Inhalt) |

## Log

- 2026-11-06 Lauf #1 (`fe1929f`): Shader ok (155, alle optionalen Features OFF), Link-Fehler `vkGetPhysicalDeviceFeatures2`, 35 min.
- 2026-11-06 Lauf #2 (`1e4a476`): Build erfolgreich in 47 min, APK enthält `librnllama_v8_2_dotprod_i8mm_vulkan.so` (39 MB). Gerätetest offen.
- 2026-11-06 Gerätetest Lauf #2: „CPU only – No hardware accelerators detected“. Vermutete Ursache: Mali meldet sich als `igpu`, App prüfte nur `gpu`. Fix plus Diagnosezeile, Deutsch zugeschaltet (Branch `i18n-de`, für Upstream getrennt).

## Update auf PocketPal 1.25.1 (2026-12-03)

- Neuer Branch `vulkan-mali-v1.25.1` auf `upstream/main` (`f83a909`, llama.rn `0.13.0-rc.11`); alter Branch `vulkan-mali` bleibt als Rollback-Anker.
- Konflikte: `versionCode`/`versionName` (Upstream übernommen), `GGML_HEXAGON_HOSTBUF` neben `GGML_VK_DISABLE_F16` behalten, Upstream-Workflows erneut entfernt.
- Vulkan-Patch neu erzeugt: rc.11 bringt `ggml-vulkan-comm.cpp` mit. Quellen kommen jetzt per Glob `ggml-vulkan*.cpp`, damit neue Dateien künftig nicht den Link brechen.
- Deutsch: 60 neue Texte (lokaler API-Server, Markdown-Menü, Systemstimmen) übersetzt, ein von Upstream entfernter Schlüssel gelöscht.
- Lokal geprüft: beide Patches auf rc.11 anwendbar, Shader-Generator baut (156 Shader-Quellen), TypeScript, Locale-/Geräteauswahl-Tests (133/133), Font-Check, ESLint.
- Offen aus Lauf #3: Gerätetest mit Diagnosezeile `Backends` steht noch aus.

## Lokaler API-Server (2026-12-03)

- Ab 1.25 im Code enthalten (`src/services/localApiServer/`, Doku `docs/local-api-server.md`), als Plus-Funktion markiert.
- Die Sperre greift nur bei `PLUS_STORE_GATE=true` (Babel-Flag). Upstream baut seine GitHub-APK selbst mit `PLUS_STORE_GATE=false`, die Store-Builds mit `true`. Unser Build setzt das Flag nicht, ist also schon freigeschaltet; der Workflow setzt es jetzt ausdrücklich auf `false`.
- Kein Code-Eingriff nötig, keine Umgehung einer Kaufprüfung.

## Lauf #4 und Gerätetest (2026-12-03 / 2026-12-06)

- 2026-12-03 Lauf `47095742833` (#4) auf 1.25.1 grün, APK `pocketpal-vulkan-true-f16off-true-4`. Danach Umstellung auf lokale Builds.
- 2026-12-06 Gerätetest Pixel 9 Pro XL: `Backends: Vulkan/igpu/Vulkan0 · CPU/cpu/CPU`. GPU erkannt, als „GPU (Vulkan)“ wählbar, Antworten sinnvoll, Deutsch aktiv.
- Messung `Qwen2.5-Coder-7B-Instruct-abliterated-Q4_K_M` (4,68 GB), PP 128 / TG 32 / PL 1 / 3 Wdh., Kontext 8092, Batch/UBatch 512, 4 Threads, FA aus, KV f16/f16. Störfaktoren: zwei Downloads im Hintergrund, Ladegerät angeschlossen.

| Gerät | Schichten | PP t/s | TG t/s | Speicher |
|---|---|---|---|---|
| CPU | 0 | 13,49 | 1,82 | 6 GB |
| GPU Vulkan0 | 99 | 6,76 | 4,50 | 7 GB |
| GPU Vulkan0 (Wdh.) | 99 | 6,79 | 4,52 | 7 GB |

- Befund: TG auf der GPU etwa 2,5× schneller (reproduzierbar), PP etwa halb so schnell wie CPU.
- Hypothese, unbelegt: `GGML_VK_DISABLE_F16=1` und fehlende Shader-Features (`integer_dot`, `coopmat`) bremsen die rechenintensive Prompt-Verarbeitung.
- Gefundene Fehler: (1) CPU-Auswahl zeigte weiter 99 Schichten, Benchmark lief weiter auf Vulkan0; (2) OpenCL-Hinweis bei Vulkan; (3) Benchmark-Karte zeigt angeforderte statt genutzte Geräte.

## Lauf 5 (2026-12-06)

- Fehler 1 Ursachensuche: Die Settings-Logik setzte bei CPU bereits `n_gpu_layers=0`, und das Laden erzwingt für CPU ohnehin 0 (`resolveDeviceSelection`). Hypothese „Android-Slider meldet programmatische Wertänderungen“ **widerlegt**: `@react-native-community/slider` 5.0.1 sendet nur `fromUser`-Ereignisse. Nachgestellt im Test: Ein Slider-Wert, der innerhalb von 300 ms (Debounce) vor dem CPU-Tipp gesetzt wurde, schrieb danach 99 zurück. Ob das auf dem Gerät der Auslöser war, ist nicht belegt; der Fix deckt diesen Fall und die Anzeige ab. Dass der Benchmark auf Vulkan0 lief, lag am nicht neu geladenen Kontext.
- Commits: `fix(settings)` (Fehler 1+2), `fix(benchmark)` (Fehler 3). Geprüft: ESLint, `tsc`, Jest Settings (77/77) und Benchmark (52/52). Die neuen Tests schlagen ohne Fix fehl (gegengeprüft).
- Build: `fork/build-local.sh` baut `f16off-true` und `f16off-false` aus demselben Commit. Gerätetest und Messung stehen aus.
- F16-Schalter belegt: llama.rn `v0.13.0-rc.11` liest `GGML_VK_DISABLE_F16` in `ggml-vulkan.cpp:4354` und setzt damit `device->fp16 = false`. Der A/B-Vergleich misst also tatsächlich F16. Die `fp16:`-Zeile im Log ist nur Debug-Level, für logcat ungeeignet.
- Skript-Prüfung im Cloud-Container: `setup-build-env.sh` komplett grün. `build-local.sh` bis einschließlich Vulkan-Setup (156 Shader-Quellen) und Gradle-Start geprüft; der Gradle-Build scheiterte zweimal an Maven Central `429 Too Many Requests` über den Container-Proxy (umgebungsbedingt, nach einer Wiederholung abgebrochen). Kompilieren und APK-Prüfung sind damit auf dem Laptop erstmals belegt.
- Befund für Aufgabe 3: NDK 27.3 liefert `glslc` aus `shaderc v2022.3 ndk-r26c`. Plausible Ursache für alle Shader-Features OFF; neueres `glslc` (Vulkan SDK) testen.
- Prozessfehler (zweimal): Ein abgelehnter Commit (commitlint bzw. `.gitignore` für `workflows/`) ließ Dateien im Index, die im nächsten Commit landeten. Force-Push ist per Repo-Regel gesperrt, die Commits bleiben gemischt; Begründung steht in den PRs #1 und #2. Gegenmaßnahme: nach jedem Commit prüfen, ob er zustande kam.

## Offene Risiken

- Der Keystore ist öffentlich im Repo. Für ein Dauer-Setup braucht es einen eigenen Keystore als Actions-Secret.
- Alle optionalen Shader-Features sind OFF (auch integer_dot). Möglicher Leistungsverlust gegenüber Termux, ungeprüft.
- F16-Vorteil stammt aus sd.cpp, für Textmodelle unbelegt.
- `isGpuAvailable` lädt in `checkGpuSupport` die Backend-Liste, Auswirkung auf die Startzeit ungeprüft.

## Grün

- [x] App zeigt nach dem Laden `Active: GPU (Vulkan0)` (Lauf #4)
- [x] GGUF-Modell antwortet korrekt (Lauf #4, kurzer Funktionstest)
- [ ] Antwort stimmt bei gleicher Eingabe inhaltlich mit dem CPU-Lauf überein (formell vergleichen)
- [ ] Geschwindigkeit nahe am Termux-Wert (Termux-Vergleichswert fehlt)
- [ ] Prompt-Verarbeitung auf der GPU nicht langsamer als auf der CPU (neu 2026-12-06)
