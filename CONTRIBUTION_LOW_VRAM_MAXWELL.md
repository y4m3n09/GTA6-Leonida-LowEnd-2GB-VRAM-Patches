# Low-VRAM (2–4 GB) & Maxwell 1 (FL 11_0) Compatibility & Performance Patches

This contribution package contains 4 verified, measured patches and 2 diagnostic/launch scripts developed and tested on a **2 GB NVIDIA GTX 750 Ti (Maxwell 1 GM107, D3D_FEATURE_LEVEL_11_0, no hardware Mesh Shaders, no SM 6.1 `SV_Barycentrics`)** paired with **Intel Core i7-6700K (4C/8T) / 24 GB DDR4 / Windows 11 Pro 26200**.

> **Zero game assets are included.** Only clean Rust source patches (`lowvram-maxwell-patches.diff`) and PowerShell tooling (`scripts/play-lowend.ps1`, `scripts/lowend-analyze.ps1`).

---

## Summary of Patches (`lowvram-maxwell-patches.diff`)

### 1. `LEONIDA_NO_BARYCENTRICS=1` — Maxwell 1 / No-`SV_Barycentrics` Fallback
- **Files**: `crates/leonida-shader/src/emit/lower.rs`, `crates/leonida-gpu/src/shader_cache.rs`
- **Problem**: GPUs without SM 6.1 `BarycentricsSupported` (such as Maxwell 1 GTX 750 Ti) reject every pixel shader carrying `SFI0` flag `0x20000` (`flags::BARYCENTRICS`: `SV_Barycentrics` / `attributeAtVertex`) with `E_INVALIDARG (0x80070057)`. In the prison scene this dropped `~580` draws/frame (`PS_DeferredTextured*`, `PS_PedAlphaPrepass*`, etc.), hiding walls, floors, beds, clothes, and Lucia's hair.
- **Fix**: Behind `LEONIDA_NO_BARYCENTRICS=1` (included in `shader_cache.rs` cache key), lowers `Interp::Weighted` and `per_vertex` to standard hardware perspective interpolation (`Eval::Mode(2)`) + zero delta on `P10`/`P20` and constant `1/3` for raw `SV_Barycentrics`, omitting `flags::BARYCENTRICS`.
- **Measured Result**: Refused pipelines dropped from **`400` -> `17`** (`2,224 / 2,241` = **99.2%** compiled). `DROPPED` fell from `580` -> `7–36`. All characters, hair, walls, and props render stably.

### 2. `LEONIDA_WC_NO_BACK_ANY=1` — Enable Write-Combined Copy-Back Skip on 2–4 GB Cards (`CARD_BUFFERS_MB=0`)
- **Files**: `crates/leonida-gpu/src/shadow.rs`
- **Problem**: On 2 GB cards, `LEONIDA_CARD_BUFFERS_MB=0` is required to avoid `DXGI_ERROR_DEVICE_REMOVED (0x887A0005)`. However, `Shadow::gpu_writes` gated `LEONIDA_WC_NO_BACK` and `LEONIDA_WC_SUBRANGE_NO_BACK` on `has_card = self.card.is_some()`. With `CARD_BUFFERS_MB=0`, `has_card` was always `false`, silently disabling write-combined elision and forcing **`190 ms/frame` of CPU snapshots + `190–340 ms/frame` of CPU copy-back**.
- **Fix**: Added `LEONIDA_WC_NO_BACK_ANY=1` so write-combined elision applies to shared-memory copies (`has_card == false`) as well, with **0 MB extra VRAM**.
- **Measured Result** (`play-1207-111233.log` vs `play-1207-152236.log`, identical scene, `play` ThinLTO profile):
  - `SUBMIT BUSY`: **`340.5 ms` -> `56.2–121.0 ms`** (**~6x faster**)
  - `COPY BACK`: **`202.7–339.9 ms` -> `38.2–52.1 ms`** (**~5x faster**, `BACK` count `27 -> 1`)
  - Window view (`4,244 draws`): **`2.0 FPS (498.4 ms)` -> `3.8 FPS (260.2 ms)`**
  - Interior peak (`3,305 draws`): **`5.1 FPS (197.7 ms, GPU BUSY 182.4 ms)`**

### 3. `LEONIDA_BATCH_WAIT_SOURCES=1` / `LEONIDA_BATCH_NO_WAIT=1` — Replace Global `Wait::All` Barriers in `clamp batch`
- **Files**: `crates/leonida-gpu/src/indirect.rs`
- **Problem**: GPU timing (`LEONIDA_GPU_TIMING=1` + `LEONIDA_D3D12_DRED=1`) showed `clamp batch` was the **#1 GPU cost at `88.64 ms/frame` (28% of total GPU time across 118 commands/frame)** because `batch::Wait::All` flushed the entire GPU pipeline 118 times/frame, while `batch::Wait::For(&read)` was only reachable via `LEONIDA_AB`.
- **Fix**: Exposed `LEONIDA_BATCH_WAIT_SOURCES=1` (`batch::Wait::For(&read)`) and `LEONIDA_BATCH_NO_WAIT=1` (`batch::Wait::None`) cached in a `OnceLock<u8>`.

### 4. Upstream Panic Fix in Synchronous `Shadow::copy_back` (`shadow.rs:5262`)
- **Files**: `crates/leonida-gpu/src/shadow.rs`
- **Problem**: Enabling `LEONIDA_GPU_TIMING=1` disables `late_stage()` (`host.rs:3945`) and runs synchronous `copy_back`. Because `back_piece()` leaves `_mask` empty (`len == 0`), `title.iter().zip(&mask)` produced `was.len() == 0`, causing an immediate out-of-bounds panic at `&was[..n]` (`shadow.rs:5262:68`).
- **Fix**: Read current `n` title bytes into `was` via `crate::host::read_into` before `put_changed`, eliminating the panic during GPU timing runs.

### 5. Mesh Output Buffer Size (`MESH_OUT_BYTES`)
- **Files**: `crates/leonida-shader/src/emit/shader.rs`
- **Change**: Reduced `MESH_OUT_BYTES` from `64 << 20` (64 MB) to `32 << 20` (32 MB) to save 32 MB of dedicated VRAM on 2 GB cards without geometry loss in tested scenes.

---

## Tooling Included
- `scripts/play-lowend.ps1`: Reproducible low-VRAM launcher with `-Timing`, `-Skip`, `-Extra`, and `-DryRun`.
- `scripts/lowend-analyze.ps1`: Extracts 3D world median ms/frame & draws/frame, latest `LEONIDA_GPU_TIMING` breakdown, refused pipeline count, and `0x887A` errors from `play-*.log`.
