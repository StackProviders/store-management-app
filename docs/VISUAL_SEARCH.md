# On-device visual search (optional AI model)

Find a product by photographing it, with the model running **on the phone** so
the search works offline and costs nothing per image. The model is **not** part
of the app: nothing is downloaded at install, first launch, sign-in, dashboard
load, POS use or item creation. It arrives only when someone taps
**Download AI model** on the visual-search sheet.

This document is the assessment, the decisions behind the implementation and
the operator's runbook. Behaviour the user sees is in
`docs/FEATURES.md` §4 ("Camera search").

---

## 1. Assessment of the existing app

| What the feature needs | What the app already has | Consequence |
| --- | --- | --- |
| A photo-search entry point | `findItemByPhoto()` in `core/widgets/pickers.dart`, called from Items (`items_screen.dart`), POS (`pos_screen.dart`, both the search field and the big tile) and the price checker (`tools_screens.dart`) | One function to change. No screen is redesigned, and the three call sites keep their signature. |
| A product catalog on device | `core/catalog.dart`: the `/catalog/sync` delta kept in memory and persisted as `catalog_<storeId>.json` in the application support directory. **No SQLite anywhere** — ARCHITECTURE §0 records that Drift/FTS5 was dropped on purpose | Embeddings follow the same pattern: files in the application support directory, per store. No new database, no codegen. |
| Product images | `Item.image` (one URL per catalog row) and `Item.images` (detail only). Images are remote (ImageKit); `thumbnailUrl(url, w)` adds a `tr:w-<n>` transform; `flutter_cache_manager` already caches what was displayed | Indexing reads images through the existing cache manager at `tr:w-384`, so photos already seen cost no data and work offline. |
| State management / DI | Riverpod 3 (`NotifierProvider`, `AsyncNotifierProvider`) in `core/providers.dart` | Same. No second architecture. |
| A resumable verified download | `core/update/app_updater.dart` already does exactly this for APKs: `.part` file, `Range` resume, throttled progress, cancel token, backoff, SHA-256 check, atomic rename, `dioFactory` seam for tests | The model downloader follows that file's shape, so it reads like the rest of the app and tests the same way. |
| Store isolation | `activeStoreIdProvider`; switching stores bumps every change counter | The embedding index is one directory per store id and is only ever read for the active store. |
| Money / permissions / l10n | `int` BDT, `StoreContext.can()`, ARB files with an en↔bn parity test | Results show prices via `MoneyText`, the entry point is gated on `items:read`, every string is in `app_en.arb` + `app_bn.arb`. |

### The decisive find: the model is already chosen

The sibling backend (`../store-management`) has run visual search in production
since before this feature existed:

- `lib/embedding-model.ts` — `EMBEDDING_MODEL_ID = "Xenova/dinov2-small"`,
  `EMBEDDING_DIM = 384`, `MATCH_THRESHOLD = 0.5`.
- `lib/services/clip.ts` — the server embedder. Its comment records the
  measurement that chose it: on this catalog **DINOv2 separated different
  products ~7× better than CLIP** (cross-product similarity ~0.03–0.12 against
  CLIP's ~0.41–0.48).
- `lib/client/image-embedding.ts` — the same model in the browser through
  transformers.js, i.e. **through onnxruntime-web**.
- `queries/item-visual-search.ts` — the descriptor is the **CLS token (index 0)
  of `last_hidden_state`, L2-normalised**; an item scores by the **best** of its
  images; vectors from another model are ignored outright.

So the app does not get to pick a model freely: a different model would produce
vectors in a different space with a threshold nobody has calibrated.

---

## 2. Model verification (phase 2, done — not assumed)

Everything below was measured locally with ONNX Runtime 1.31.1 on this machine,
against the real artifacts downloaded from the model repo.

### 2.1 Why not MobileCLIP2-S0

| | MobileCLIP2-S0 | DINOv2-small (`Xenova/dinov2-small`) |
| --- | --- | --- |
| Weights licence | `apple-amlr`, granted for **"Research Purposes"**, which the text excludes commercial product use from | **Apache-2.0** (`facebook/dinov2-small`) |
| Verified ONNX export | would have to be produced and validated from scratch | ships as ONNX, already driven by ONNX Runtime in this project's browser client |
| Calibrated threshold on *this* catalog | none | 0.5, in production on the web |
| Vector space | incompatible with every vector the server holds | identical |

The licence is the blocker: this is a commercial POS app, so research-only
weights cannot ship in it. (Apple's authoritative text is
`LICENSE_weights_data` in `apple/ml-mobileclip` — read it there before
revisiting.) DINOv2-small is therefore the primary, and it is the better
candidate on every other axis too. The manifest carries `embeddingDimension`,
`inputWidth/Height` and `preprocessingVersion`, so swapping models later is a
manifest change plus a re-index, not a rewrite.

### 2.2 Graph contract (read off the real files)

```
input   pixel_values       float32  [batch, num_channels, height, width]  → [1,3,224,224]
output  last_hidden_state  float32  [batch, 257, 384]
```

257 = 1 CLS + 256 patches (224 / 14 = 16, 16² = 256). The CLS token is the
**first** 384 floats of the flattened output, which is why the app simply reads
`embeddingDimension` floats off the front — the same code works against a
slimmed export whose output is `[1, 384]`.

### 2.3 Preprocessing (authoritative, from the model repo)

`preprocessor_config.json` (`BitImageProcessor`):

| Step | Value |
| --- | --- |
| Colour | convert to RGB |
| Resize | shortest edge → **256**, bicubic (`resample: 3`) |
| Crop | centre **224 × 224** |
| Rescale | × 1/255 |
| Normalise | mean `[0.485, 0.456, 0.406]`, std `[0.229, 0.224, 0.225]` |
| Layout | NCHW float32 |

### 2.4 Artifact fidelity — this is what picked the download

Cosine similarity of each artifact's embedding against the fp32 reference, over
five synthetic product images:

| Artifact | Bytes | Cosine vs fp32 (mean / min) | Verdict |
| --- | --- | --- | --- |
| `onnx/model.onnx` (fp32) | 88,459,888 | reference | **shipped**: needs no fp16 kernels, so it runs everywhere the others were tried. 84 MiB over a metered connection is the price |
| `onnx/model_fp16.onnx` | 44,427,534 | **0.999902 / 0.999846** | ~~recommended~~ **do not ship**: numerically excellent, but it crashes the process on arm64 phones (§10.3). Fine on Windows x64 and Android x86_64 |
| `onnx/model_quantized.onnx` (int8) | 24,451,943 | 0.940234 / 0.907671 | rejected by default: a ~6% shift invalidates the calibrated threshold |

SHA-256 of those exact files, computed here after download:

```
83141175ec78b4ff9a2bb58a4c7c264ba0054d1c2e122e5a8114b79a8d4179ea  model.onnx
4e9ea6fe106e2225e28ee3c1c3d53b5b92aa4af62142f6ed6b66b6a92213cf04  model_fp16.onnx
3afdc8bc63b50558d6e5770f5b799bb82455c2311183a2de43803f343a29d917  model_quantized.onnx
```

Re-verify them yourself with `tool/make_visual_model_manifest.py`, which hashes
whatever file you are actually going to host and prints the manifest.

### 2.5 Resampling sensitivity — why the Dart resizer is allowed to be simple

Embedding cosine against the reference bicubic pipeline, fp32 model:

| Resampler | mean | min |
| --- | --- | --- |
| bilinear | 0.998400 | 0.997931 |
| box / area average | 0.996986 | 0.994950 |
| lanczos | 0.998705 | 0.998337 |
| nearest | 0.976751 | 0.958666 |

An area-average downscale is within 0.997 of bicubic, so `ImagePreprocessor`
uses area-average (plus bilinear when upscaling) — pure Dart, deterministic,
unit-testable, no image package. **Nearest is measurably worse and is not used.**

### 2.6 Latency and determinism

Desktop x64 CPU, 4 threads, median of 7 runs, single image: fp32 30.9 ms,
int8 27.0 ms, fp16 35.9 ms. Repeating an input gives a bit-identical vector
(max abs diff 0.0). **These are desktop numbers and say nothing about a
mid-range Android phone** — see §9.

### 2.7 Runtime

`flutter_onnxruntime` 1.9.0 (MIT, verified publisher `masic.ai`), wrapping
`com.microsoft.onnxruntime:onnxruntime-android:1.28.0`, `minSdk 21`, with
Android, iOS, Linux, macOS, Windows and Web implementations. The API the app
uses:

- `OnnxRuntime().createSession(path)` — loads a **downloaded file**, which is
  what makes an optional model possible at all (`createSessionFromAsset` would
  mean bundling it).
- `OrtValue.fromList(Float32List, [1,3,224,224])` → `session.run({...})` →
  `asFlattenedList()`; `OrtValue.dispose()`, `OrtSession.close()`.
- `OnnxRuntime().getAvailableProviders()` → `NNAPI` / `XNNPACK` / `CORE_ML`
  where present, `CPU` as the fallback that is always used if a provider
  session fails to create.

---

## 3. Architecture

Engine in `core/`, UI in `features/` — the same split the app already uses for
in-app updates (`core/update/app_updater.dart` + `features/update/update_sheet.dart`).
The brief's `data/domain/presentation` tree is deliberately **not** used: this
app has no such layering anywhere (ARCHITECTURE §0 and §15), and rule "follow
existing project conventions" wins over the suggested skeleton.

```
lib/core/visual_search/
  model_manifest.dart       ModelManifest, ModelInstallation, VisualModelConfig,
                            the host allow-list and every rejection reason
  model_integrity.dart      ModelStorage (paths, staging, pruning) and ModelIntegrity
                            (chunked SHA-256, atomic install)
  model_manager.dart        VisualModelController: check → download → verify → install
                            → update / rollback / remove. Its phases drive the UI.
  onnx_embedder.dart        OnnxEmbedder: lazy session, probe, serialised run, idle
                            release; EmbedderRuntime is the only ONNX-specific seam
  image_preprocessor.dart   decode → shortest edge 256 → centre crop 224 → NCHW float32
  embedding_store.dart      EmbeddingStore: per-store packed float32 index + JSON rows
  embedding_index.dart      VisualIndexController: batched indexing, resume, progress
  visual_search.dart        VisualSearchService: query embedding → cosine → group → top N
lib/features/visual_search/
  visual_search_sheet.dart  the sheet: setup, progress, capture, results, management
  server_visual_search.dart the existing `/items/visual-search` path, moved here
```

`core/widgets/pickers.dart` keeps `findItemByPhoto()`, now a four-line dispatcher:
the on-device sheet where a model is configured, the server search otherwise. The
three call sites (Items, POS, price checker) are untouched.

### 3.1 Why a packed binary index and not a SQLite table

The brief allows "a dedicated SQLite table **or** integrate into the existing
local database". The existing local database is a JSON file per store, and:

1. **The app ships a Windows build.** `sqflite` has no Windows implementation;
   it would need `sqflite_common_ffi` and conditional initialisation. The file
   store behaves identically on every platform with no plugin at all.
2. **Brute-force cosine reads every vector anyway.** A query compares against
   all of them, so rows would be loaded out of SQLite and cached in memory on
   every search — the database buys nothing for the read path.
3. **ARCHITECTURE §0 already made this call** for the catalog, for the same
   reason, and rejected the SQLite option on purpose.

`index.bin` holds vectors as little-endian float32 back to back; `index.json`
holds the header and one small row per vector. Both are written atomically
(`.tmp` → rename). This is the "binary Float32 storage" the brief asks for
rather than "large vectors as ordinary JSON".

### 3.2 Index layout

`<appSupport>/visual_search/<storeId>/index.bin` + `index.json`

Header: `storeId`, `modelId`, `modelVersion`, `embeddingDimension`,
`preprocessingVersion`, `updatedAt`, `cursor` (resume point), `garbageSlots`.

Row: `itemId`, `imageUrl`, `imageKey` (sha-256 of the URL, 16 hex chars — the
`image_id` of the brief's schema, and what detects a changed image),
`itemUpdatedAt`, `slot` (byte offset / dim), `createdAt`.

- **Multiple images per product, multiple angles:** rows are keyed by
  `(itemId, imageKey)`, N per item; an item scores by the **max** over its rows,
  exactly as the server does.
- **Org/shop isolation:** the directory *is* the partition. A search never opens
  another store's directory, and the header's `storeId` is re-checked on load.
- **Product deletion:** rows whose `itemId` left the catalog are dropped.
- **Image change:** a new `imageKey` for the same item replaces the old row.
- **Model / preprocessing change:** a header mismatch discards the index and
  re-indexes from scratch.
- **Duplicates:** `(itemId, imageKey)` is unique by construction.
- **Compaction:** deleted slots become garbage; over 30% the files are rewritten.

### 3.3 Model installation layout

```
<appSupport>/ai_models/<modelId>/
  <version>/model.onnx        installed, verified, immutable
  .staging/<version>.part     resumable download; never the cache directory
```

`installed.json` beside the version directories is written **last** and is the
commit marker: a crash before it leaves the old version in charge. An update
installs into a new version directory and only then flips the pointer, so a
failed or unverifiable update never deletes a working model (rollback is doing
nothing). `removeModel()` is the only path that deletes a good model, and only
the user can trigger it.

### 3.4 Lifecycle and resources

- Nothing in `main.dart` touches any of this. The first time anything is read
  from disk is when the sheet opens.
- `OnnxEmbedder` creates the session on first use, runs a **probe inference**
  that must return `embeddingDimension` floats (a model that lies about its
  dimension fails loudly here instead of poisoning the index), serialises every
  `run()` behind one future chain, and disposes on `didHaveMemoryPressure`, on
  leaving visual search, and on provider dispose.
- Indexing yields between items and pauses between batches, so POS stays
  responsive; pixel maths runs in an isolate via `compute`, image decoding
  happens on the engine's worker threads, and inference happens in native code.

### 3.5 Security

- HTTPS only, and the host must be in the configured allow-list — a manifest
  that points anywhere else is rejected, so a compromised manifest cannot
  redirect the download.
- `sha256` and `sizeBytes` are both checked before anything is installed; the
  staged file is deleted on any mismatch.
- `modelId` and `version` are matched against `^[A-Za-z0-9._-]+$` before they
  become path segments, so no `../` traversal.
- `minimumAppVersion` is compared with the existing `compareVersions()`.
- Nothing logs a token, a request body, an image or a URL. No `print`.

---

## 4. Configuration

Build-time, through the existing `--dart-define-from-file=env/<env>.json`:

| Key | Meaning |
| --- | --- |
| `VISUAL_MODEL_MANIFEST_URL` | HTTPS URL of a manifest JSON. **Empty (the default) derives it** from the API host — `<web origin>/visual-model/manifest.json` — so which model is used is a file on your own server, changeable without a release. Whenever that cannot be fetched, the manifest compiled into the build (`builtInVisualModelManifest`) answers instead, so nothing has to be deployed for photo search to work. A manifest that *is* fetched but refused (wrong host, bad checksum) is reported rather than silently replaced. |
| `VISUAL_MODEL_HOSTS` | Comma-separated extra hosts the download may come from. The manifest host is always allowed. |

The manifest (schema, not real values — generate yours with the tool):

```json
{
  "modelId": "dinov2-small",
  "version": "1.0.0",
  "platform": "any",
  "format": "onnx",
  "downloadUrl": "https://<your-host>/models/dinov2-small-fp16.onnx",
  "sha256": "<64 hex>",
  "sizeBytes": 44427534,
  "embeddingDimension": 384,
  "inputWidth": 224,
  "inputHeight": 224,
  "inputName": "pixel_values",
  "outputName": "last_hidden_state",
  "minimumAppVersion": "2.5.0",
  "preprocessingVersion": "1",
  "minScore": 0.5
}
```

Produce it with:

```bash
python tool/make_visual_model_manifest.py --file model_fp16.onnx --url https://<your-host>/models/dinov2-small-fp16.onnx
```

The tool hashes the file you are hosting, reads its real byte size, and (when
`onnxruntime` is installed) reads `embeddingDimension` and the tensor names off
the graph instead of trusting anything typed by hand.

---

## 5. Indexing

Indexing starts only once a model is installed; installing it *is* the opt-in.
Creating a product or changing its photo adds to the work list, and never pulls
a model down.

- The work list is **"catalog images this index does not hold"**, so an
  interrupted run resumes exactly where it stopped. There is no cursor to get
  out of step with the data.
- Photos come through `flutter_cache_manager` at `tr:w-384` — enough for the
  256 → 224 pipeline, a few tens of KB each. A photo the device has already
  shown costs no data; the rest are downloaded once, which the sheet says in so
  many words.
- Batches of 6, yielding between images and pausing between batches, so POS,
  inventory and sales keep their frames.
- An unreadable photo is counted and retried on the next run. Five failures in
  a row (out of memory, the network gone) pause the run instead of grinding.
- A broken *model* — a session that will not load, an output that does not match
  the manifest — stops the run, says so, and asks the model manager to
  re-verify the file. It never fails once per product in silence.
- Services and products without a photo are skipped.

## 6. Searching

1. The photo comes from the camera or the gallery (`image_picker`, capped at
   1024 px, the same as everywhere else in the app).
2. Decode → the §2.3 pipeline → inference → L2-normalise.
3. The vector is scored **two ways at once**, and the better score for a
   product wins:
   - **The server** (`POST /items/visual-search` with `{ embedding }`) ranks it
     against every item the catalog has indexed, including products this phone
     has never displayed. It needs no model on the server — only the dot
     product — so it is ready the moment the model finishes installing, with
     no local indexing to wait for.
   - **The local index** scores it against whatever was indexed here, which
     costs no network at all.

   Either side may come back empty (offline, or nothing indexed here yet) and
   the other still answers. Both score vectors from the same model, so the two
   numbers are comparable and taking the max is meaningful. Within each side,
   scoring is grouped by product, **max over that product's images** — so any
   angle of a product finds it.
4. Scores below the model's threshold are dropped: a photo of something the shop
   does not stock comes back empty rather than with the least bad row in the
   catalog.
5. Products that have left the catalog since they were indexed are skipped, so a
   deleted item can never be offered.
6. Top 10, strongest first, each row showing the photo, name, SKU/barcode
   (`itemCode`), sale price, stock and the match percentage.

Tapping a row picks the product, exactly as the text and barcode paths do.
One exception, added on request: when the best match is at or above
`certainMatchScore` (0.95) **and** at least `certainMatchLead` (0.05) ahead of
the runner-up, it is picked without showing the list — the photo is then
effectively the product's own picture. Both conditions matter: on a real
catalog a shelf of similar handsets scores 0.70–0.87 against each other, so
without the required lead two near-identical products would be decided by a
coin toss nobody sees. Below that bar nothing is chosen for anyone, and
**nothing is added to a cart on a similarity score.** Photo search sits beside
the existing search field and the barcode scanner in the same picker, and the
server search stays one tap away.

## 7. UI states

| State | What the sheet shows |
| --- | --- |
| Not installed | "AI visual search", what it does, the download size, that it needs internet once · **Download AI model** · Search on the server instead |
| Checking | a spinner and "Checking…" |
| Downloading | progress bar, percentage, "4.9 MB of 42.4 MB", **Cancel** (resumes on the next tap) |
| Verifying / Installing | an indeterminate bar; no cancel, because there is nothing left to stop |
| Indexing products | progress, photos done / total, how many are left, how many could not be read, and "You can keep using the app while this runs" — searching already works against what is indexed |
| Ready | Take a photo · Choose from gallery → results, or "No matching product" |
| Update available | the installed version, and **Update AI model** — never taken on its own |
| Failed | one sentence per cause (network, server, manifest, storage, corrupted, this device cannot run it) · Try again · Search on the server instead |

App settings → Data → **AI visual search** opens the same panel with
**Rebuild index** and **Remove AI model**, and its row says where things stand.
Every string is in `app_en.arb` and `app_bn.arb`; the panel is checked in both
languages and at 2× text size.

## 8. Android build

Nothing to configure: `flutter_onnxruntime` pulls
`com.microsoft.onnxruntime:onnxruntime-android` in through Gradle, and the model
is downloaded at runtime rather than bundled, so the APK/AAB does not grow.

```bash
flutter pub get
flutter build apk --dart-define-from-file=env/prod.json
```

With the on-device path switched on for the build:

```bash
flutter build appbundle --dart-define-from-file=env/prod.json --dart-define=VISUAL_MODEL_MANIFEST_URL=https://your-host/models/visual/manifest.json --obfuscate --split-debug-info=build/symbols
```

- `minSdk`: the plugin needs 21; the app already requires more.
- The ONNX Runtime AAR ships `arm64-v8a`, `armeabi-v7a` and `x86_64`, so split
  APKs are unaffected.
- R8: **`android/app/proguard-rules.pro` must keep `ai.onnxruntime.**`.** ONNX
  Runtime's native code finds its Java classes by name, and neither the
  library nor the plugin brings a rule for that. This page said the plugin did,
  and no release up to 3.5.1 had one: see §10.3. A debug build is not shrunk and
  works without it, so only a release build tells.
- The Windows desktop build works too: the plugin has a Windows
  implementation, so `flutter build windows` picks it up and the registrant
  lists `flutter_onnxruntime_plugin.h` beside the four Windows plugins the app
  already had.
- The feature is off in any build without `VISUAL_MODEL_MANIFEST_URL`, so
  shipping it dark is the default.

## 9. Tests and measurements

`flutter analyze` is clean and `flutter test` passes: **416 tests**, 95 of them
new here.

| File | Covers |
| --- | --- |
| `test/visual_search_test.dart` (78) | manifest validation and every rejection; no download at startup; explicit download; cancel and resume; an interrupted connection resuming by `Range`; a wrong checksum; an over-long download; a manifest that cannot be read or is rejected; a model deleted or corrupted behind the app; update, prune and rollback; removal; the daily check throttle; chunked hashing and atomic install; the pixel pipeline against an independent Python reference, plus alpha, crop, upscale and empty input; store round-trips, per-store isolation, a refused store id, header changes, duplicates, deletions, compaction, truncation, a corrupt index and wrong-sized vectors; lazy loading, a lying model, the CPU fallback, serialised concurrent inference, a failing inference, session release and re-open; first-time indexing, resume, a changed photo, a deleted product, an unreadable photo, rebuild, a broken model, and no model at all; ranking, the threshold, deleted products, concurrent searches and the top-10 limit |
| `test/visual_search_ui_test.dart` (17) | every state in §7, each failure sentence, Bangla, 2× text, the match row (score, SKU, stock, price, out of stock), and that a match is offered rather than chosen |
| `test/visual_search_bench_test.dart` | the numbers below (`--tags benchmarks --run-skipped`) |

What was measured, and where:

| Measurement | Value | Where |
| --- | --- | --- |
| Download size | 44,427,534 B (fp16) · 88,459,888 B (fp32) · 24,451,943 B (int8) | the real artifacts |
| Installed storage | the same, plus ~1.5 KB per product photo indexed | files on disk |
| Index size | 0.73 MB / 500 photos · 2.93 MB / 2,000 · 14.65 MB / 10,000 | benchmark |
| Model inference, one image | fp32 30.9 ms · int8 27.0 ms · fp16 35.9 ms | ONNX Runtime 1.31.1, **desktop x64 CPU, 4 threads** |
| Pixel pipeline, one photo | 3.95 ms at 384×384 (indexing) · 16.1 ms at 1024×1024 (a camera photo) | benchmark, **host** |
| Vector search | 0.29 ms / 500 vectors · 0.66 ms / 2,000 · 4.49 ms / 10,000 | benchmark, **host** |
| Artifact fidelity | fp16 0.9999 cosine vs fp32; int8 0.940 | §2.4 |
| Resampling fidelity | area-average 0.997 cosine vs bicubic | §2.5 |

## 10. Remaining production blockers

None of these can be done from this repository, and the feature should not be
called production-ready until they are.

1. ~~**Host the artifact and the manifest.**~~ **Done — nothing to host.**
   The app carries the manifest (`builtInVisualModelManifest` in
   `model_manifest.dart`) and the weights come straight from the model repo:
   `https://huggingface.co/Xenova/dinov2-small/resolve/main/onnx/model_fp16.onnx`,
   Apache-2.0. Its size and checksum are the ones measured in §2.4,
   re-confirmed against the host, which reports `X-Linked-Size: 44427534` and
   an `X-Linked-ETag` of `4e9ea6fe…213cf04` — for an LFS object that header
   *is* the SHA-256, and it is the one recorded there.

   Shipping the manifest turns the **offer** on, not a download: nothing is
   fetched until someone taps **Download AI model**, exactly as §1 requires.

   To move to a different model later without an app release, host a manifest
   and set `VISUAL_MODEL_MANIFEST_URL` — it overrides the built-in one. A
   ready copy of this one sits in the web app at
   `store-management/public/visual-model/manifest.json` (served before sign-in:
   `proxy.ts` excludes that path), so switching is a one-line env change.

2. **Benchmark on real Android phones, mid-range included.** Every inference
   number above is from a desktop x64 CPU and will not hold on a phone. Measure
   model initialisation, single-image latency, indexing throughput, RAM while
   indexing, and the effect on POS responsiveness.
3. ~~**Verify the fp16 graph on the target ABIs.**~~ **The crash was R8, not
   fp16 (found 2026-12-16).** A release build on an x86_64 emulator died on its
   first inference with `java_class == null … convertToTensorInfo`: R8 had
   renamed `ai.onnxruntime.TensorInfo`, which the native side looks up by name.
   With the keep rule of §8 the same build, the same fp16 file and the same
   emulator run. Every Android release has been built with these settings, so
   on-device search will have closed the app once on each phone that tried it,
   and been refused there by `native_health.dart` ever after, leaving the
   server's search. `native_health.dart` forgets the deaths recorded before the rule.

   What follows is what was believed until then, kept because the choice of
   fp32 still rests on it. The "works" in its emulator row was a debug build,
   which R8 does not touch. fp16 on arm64 with the rule in place is untried; if
   it runs, the download halves.

   This was listed here as untried on `arm64-v8a`, and 2.7.0 shipped fp16
   anyway — verified only on an x86_64 emulator, the one ABI already known to
   work. Three results settle it:

   | Where | ONNX Runtime | fp16 |
   | --- | --- | --- |
   | Windows x64 | desktop build | works |
   | Android x86_64 (emulator) | `onnxruntime-android` 1.28 | works |
   | Android arm64 phone | `onnxruntime-android` 1.28 | **kills the process** |

   Same file, same runtime version, same Dart. Only the architecture differs,
   which points at the fp16 kernels the arm64 build reaches for and nothing
   else. It is a native crash, so no exception reaches Dart: the app simply
   disappears, and before 2.7.1 it did so again on every reopen.

   **The default is now fp32** (`builtInVisualModelManifest`, and the hosted
   manifest, both at version 1.1.0). It needs no fp16 kernels at all, and it
   is the reference every other variant in §2.4 was scored against. The cost
   is 88 MB instead of 44 MB; a model that closes the app is not cheaper.

   Two things make this recoverable rather than terminal, and both are worth
   keeping: `native_health.dart` refuses a model that has killed the process,
   so a crash cannot become a loop; and the artifact is chosen by a manifest
   on the server, so the next time an artifact turns out to be wrong it is a
   file edit rather than a release. Whether fp32 actually runs on arm64 is
   still unconfirmed by measurement — it is reasoned from the table above.

4. **Validate match quality on real store photos** and confirm the threshold.
   0.5 is the server's calibrated value, for this catalog and this model, so it
   is the right starting point rather than a guess — but it was calibrated
   against server-side preprocessing, and §2.5 measures this pipeline as
   0.997-faithful, not identical. Take counter photos of 20–30 real products and
   check precision at 0.5 before trusting it.

   **First real numbers (2026-12-16),** from the vectors already stored for the
   live catalog (read from a local backup; no photo was fetched): 45 of 923
   products have a photo at all, 70 photos. Leaving one photo out of the 17
   products that have several and searching with it (42 searches): its own
   product came first 48% of the time and in the first three 76%; 11 scored
   under 0.5 and would have shown nothing. The nearest *other* product scores
   0.67 at the median and 0.87 at the 90th percentile, and the lead over the
   runner-up is 0.04 at the median. It is a hard test, since two photos of one
   product may show different sides, but it says where the misses come from:
   products with no photo, then products with one angle.
5. **Decide the indexing data budget against a real catalog.** Photos are
   fetched once at `tr:w-384`; a 1,000-product shop is a few tens of MB the
   first time. If that is too much on mobile data, gate indexing on Wi-Fi
   (`connectivity_plus` is already a dependency).
6. **Hardware acceleration is untested.** NNAPI, XNNPACK and Core ML can be
   asked for through the manifest, but CPU is the default on purpose: a provider
   that changes between runs changes the vectors. The index header records the
   provider and forces a re-index when it changes, so trying one is safe — it
   has simply not been measured.

Two smaller things, deliberate and worth knowing:

- **Free disk space is not checked up front.** There is no cross-platform API
  for it without another plugin, so — exactly as the APK updater does — a full
  disk is detected by the write that fails and reported as a storage failure.
- **The index holds the catalog's primary photo per product.** `Item.images` is
  only loaded on the detail screen, so extra angles are indexed when the app has
  seen them. The store, the scoring and the UI already handle many photos per
  product; indexing the rest up front would mean carrying `images` in
  `/catalog/sync`, which is a server change.

## 11. Live camera (NEXT_TASKS ২২)

On a phone with the model installed, "Find by photo" opens the camera and
keeps it open (`features/visual_search/live_search_screen.dart`). Point it at a
product and its name, price and stock come up. Nothing is picked without a tap,
however sure it is. Everywhere else (no model, Windows, the browser) it is the
sheet of §7, and that sheet offers the live camera once the model is in.

### 11.1 From frame to answer

1. `live_camera.dart` opens the back camera at 1280 × 720 (`camera` package)
   and hands over its frames: YUV as the sensor lies on Android, BGRA and
   already upright on an iPhone. One frame is worked on at a time; those that
   come meanwhile are dropped, so a slow phone falls behind in rate, never in
   time.
2. `camera_frame.dart`, in an isolate, cuts out the square under the guide and
   stands it upright in one pass. It takes a seventh more than the guide,
   because the model's pipeline cuts that edge off again (256 → 224). The same
   pipeline as a photo follows, plus three figures: how sharp, how bright, and
   a 16 × 16 thumbnail to tell whether anything moved.
3. `live_recognizer.dart` decides. Dark or shaken frames are not shown to the
   model, and after three it says so on screen. A frame like the last one is
   skipped, which is what spares the battery while the phone lies still. The
   rest are embedded and averaged with those before, and the average is ranked
   on the phone (`VisualSearchService.rankOnDevice`). A frame unlike the last
   (under 0.80) is another thing, and starts it over.

| It says | When |
| --- | --- |
| one product | score ≥ 0.70 and ≥ 0.05 ahead of the next, in two frames running; one frame will do at 0.85 and 0.10. Under 0.85 it reads "it looks like this one" |
| "Which one is it?", two or three | three frames in, the best is ≥ 0.60, and none is clear of the rest; or the second is ≥ 0.85 too, a twin in another size, and less than 0.10 behind |
| "Can't tell which product this is" | three frames in, and the best is under 0.60 |

The thresholds come from the live catalog's own vectors (§10.4): with 0.70 and
0.05 together no known product was taken for another, and 17% of products taken
out of the index were still taken for something else. That second figure is why
a tap is always needed, why a barcode is better where there is one, and why the
camera can be corrected ("Not this").

0.60 for a list was set the same way: from 0.50 up to there no helpful list is
lost (55% of the known photos get one with the product in it) while the useless
ones halve (19% → 10%).

A bare counter is as smooth as a blur. Poor frames that differ from what was
last seen clear the answer, and when they do not move either, the screen asks
for a product instead of a steady hand.

`LiveHold` keeps an answer on screen for 2.5 s after the camera moves off it,
and ignores a tap in the first 0.35 s of a new one: the phone moves with the
hand that reaches for the button.

**Barcodes.** Every 0.7 s the same square goes to a small grey BMP in the cache
(one file, written over), and mobile_scanner reads that. A code of the shop's is
taken at once, as the scanner takes it, and while it stays in view it is what
the panel shows, whatever the packet looks like. Any other is remembered as
foreign and left alone: the maker's own code is on every packet.

### 11.2 The shop's looks

`look_index.dart` keeps a second index beside the one of §3.2
(`<store>.looks`), filled by `GET /items/looks`: every product's vectors as the
server has them, once, then only what changed. About 2 KB a vector. So a phone
does not read photos another device has read already, and the matching goes on
without a connection. Photos the server has no vectors for are read here as in
§5 (`complete: false`), and so are all of them against a server from before
this.

### 11.3 Teaching

A product it does not know is picked by name, once. Whoever may change products
(`items:update`) is then shown what the camera saw and asked whether to
remember it. "Remember it" sends up to four distinct views, as vectors, to
`POST /items/:id/looks`; they count on every phone of the shop from the next
fetch. The picture itself never leaves the phone and is not kept, so changing
the model (§4) means teaching again. A product's page says how many views it
was taught and can forget them. Sellers pick, and are not asked.

This is what makes the feature useful to a shop with no product photos: the
counter teaches it as it sells.

### 11.4 Not done

- **Windows.** `camera_windows` takes photos but gives no frames. Taking one a
  second is possible and is a separate step.
- **A real phone.** Tried on an x86_64 emulator with a release build, the
  real model and a film of made-up packets for a camera (2026-12-16): the model
  answered first after 1 to 2 s, then a frame took 0.2 to 0.4 s in all; a packet
  taught from the camera was known on its next showing (0.92 to 0.98), offline
  too; the same soap in two sizes came up as a choice; an EAN-13 was read within
  a second. Those are drawings on one counter, on a computer's processor: they
  show that it works, not how fast or how right it is in a shop. That needs a
  phone and real products. The iPhone path is untried altogether.
- **Product photos in one standard shape.** Taking them through the same square
  guide is a part of NEXT_TASKS ২২ that has not been started.
