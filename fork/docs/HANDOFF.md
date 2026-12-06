# Übergabe: PocketPal Vulkan-Fork

Stand 2026-12-06. Für einen neuen Chat: zuerst diese Datei lesen, dann `DECISIONS.md` (Begründungen, Log) und `ABNAHME.md` (Prüfpunkte).

## Ziel

PocketPal (React Native, llama.rn) nutzt auf dem Pixel 9 Pro XL (Tensor G4, Mali-G715, GrapheneOS) die GPU über Vulkan. Privater Fork, gebaut über GitHub Actions, installiert neben dem Original.

## Stand

| Punkt | Stand |
|---|---|
| Basis | PocketPal 1.25.1 (`upstream/main` `f83a909`), llama.rn `0.13.0-rc.11` |
| Aktiver Branch | `vulkan-mali-v1.25.1`; Lauf 5 auf `claude/pocketpal-vulkan-lauf-5-ibq2ts` (Draft-PR dorthin) |
| Rollback | Branch `vulkan-mali` (PocketPal 1.22.1, llama.rn rc.9, Lauf #3 grün) |
| Upstream-Branch Deutsch | `i18n-de` (nur Übersetzung, auf altem `main`, noch nicht als PR eingereicht) |
| Letzter Build | Lauf `47095742833` (#4) auf 1.25.1: grün, APK `pocketpal-vulkan-true-f16off-true-4` |
| Build-Weg | ab 2026-12-03 nur noch lokal: `./fork/build-local.sh` (beide F16-Varianten); Actions-Workflow im Fork deaktiviert |
| Gerätetest | Lauf #4: GPU erkannt (`Vulkan/igpu/Vulkan0`), TG 2,5× CPU, PP halb so schnell wie CPU. Lauf 5: Build und Messung offen (`ABNAHME.md`) |

## Was der Fork ändert

1. **Vulkan-Variante** `rnllama_v8_2_dotprod_i8mm_vulkan` in llama.rn, geladen nur auf Nicht-Adreno-Geräten mit dotprod und i8mm. Fallback: CPU-Varianten.
   - `fork/setup-vulkan.sh` holt die Vulkan-Quellen aus dem llama.rn-Git-Tag (das npm-Paket lässt sie weg), Vulkan- und SPIRV-Header, kompiliert die Shader mit NDK-`glslc` vor dem Gradle-Build.
   - `fork/patches/llama-rn-vulkan.patch` erweitert CMake und den Java-Loader.
   - Shader-Feature-Tests laufen mit `-O`; jeder Fehler schaltet das Feature ab. Ergebnis bisher: alle optionalen Features aus.
   - Link gegen den `libvulkan.so`-Stub von API 29 (`vkGetPhysicalDeviceFeatures2` fehlt im API-24-Stub).
2. **App-Seite**: Mali meldet sich als `igpu`; `gpu` und `igpu` zählen beide als GPU. Adreno-Sperre gelockert. Label „GPU (Vulkan)“, Flash Attention für Vulkan erlaubt.
3. **Diagnose** in Einstellungen unter der Geräteauswahl: `Backends: …` (alle gemeldeten Geräte), `Lib: …` (geladene Native-Bibliothek), `Active: GPU/CPU (…)`.
4. **F16**: `GGML_VK_DISABLE_F16=1` beim App-Start, per Workflow-Eingabe abschaltbar (aus sd.cpp übernommen, für Textmodelle unbelegt).
5. **Deutsch** freigeschaltet und vervollständigt, Anrede „Sie“.
6. **Plus-Funktionen** (Sprachmodus, lokaler API-Server) frei über `PLUS_STORE_GATE=false`, wie in Upstreams eigener GitHub-APK. San plant eine Spende an Weihnachten.
7. **Paket** `com.pocketpalai.vulkan`, Name „PocketPal Vulkan“, nur `arm64-v8a`, Debug-Keystore.

## Build

Workflow `.github/workflows/build-vulkan-apk.yml`, startet bei Push auf `vulkan-mali` und `vulkan-mali-*` oder per Run workflow. Dauer etwa 45–50 min. APK unter Artifacts des Laufs (nur im Browser mit Login ladbar, nicht in der GitHub-App).

Fallstricke:
- `.gitignore` von PocketPal schließt `workflows/` aus. Workflow-Dateien nur mit `git add -f` committen.
- Upstream-Workflows (`ci.yml`, `e2e-tests.yml`, `release.yml`) sind im Fork-Branch entfernt.

## Update auf eine neue Upstream-Version

1. Neuen Branch `vulkan-mali-vX.Y.Z` auf `upstream/main` anlegen, Fork-Commits per Cherry-pick übernehmen.
2. Typische Konflikte: `versionCode`/`versionName`, `MainApplication.kt` (Umgebungsvariablen), gelöschte Workflows.
3. llama.rn-Version aus `package.json` lesen, `LLAMA_RN_TAG` in `fork/setup-vulkan.sh` anpassen.
4. Patch prüfen: npm-Paket entpacken, PocketPals `patches/llama.rn+…patch` mit `-p3` anwenden, danach `fork/patches/llama-rn-vulkan.patch` mit `-p1`.
5. Neue deutsche Texte: `de.json` gegen `en.json` abgleichen.
6. Lokal: `tsc`, `jest src/locales`, `node scripts/verify-fonts.js`, ESLint.

## Offene Punkte (priorisiert)

1. **Lauf 5 messen**: beide APKs aus `build-local.sh`, Protokoll in `ABNAHME.md`. Erst danach Optimierung.
2. Prompt-Verarbeitung auf der GPU langsamer als CPU: nach dem F16-Vergleich optionale Shader-Features (`integer_dot`, `coopmat`) mit neuerem `glslc` (NDK oder Vulkan SDK) testen, als eigener Lauf.
3. Eigener Keystore als Actions-Secret statt Debug-Keystore.
4. Upstream-PR `i18n-de`: vorher klären, ob das Projekt Übersetzungen per PR oder Übersetzungsportal annimmt. Branch dafür auf aktuellen `main` neu aufsetzen (60 neue Texte aus 1.25.1 fehlen dort noch).
5. Älterer Sprachmodus-Block im Deutschen duzt noch.

## Umzug auf den Account `j5tud`

San zieht Repo und Fork auf `j5tud` um. Danach in einem neuen Chat:
- Dem Chat Zugriff auf `j5tud/pocketpal-ai` geben (GitHub-Freigabe für Claude).
- Remote umstellen: `git remote set-url origin https://github.com/j5tud/pocketpal-ai`
- Actions im neuen Repo prüfen. Nach einer Übertragung bleiben Branches erhalten; ob alte Laufhistorie und Artifacts mitkommen, ist nicht geprüft. Eine frisch geforkte Kopie startet mit deaktivierten Workflows.
- Commit-Autor künftig an `j5tud` anpassen (bisher `FenrisSulfr`). Erledigt 2026-12-06: Remote zeigt auf `j5tud/pocketpal-ai`, Autor `j5tud`.
