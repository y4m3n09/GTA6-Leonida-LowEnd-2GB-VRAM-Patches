# Leonida Low-VRAM & Maxwell 1 (GTX 750 Ti 2 GB) Patches

> **Cómo conseguimos arrancar, estabilizar y jugar a GTA VI (build Xbox Series S) en una NVIDIA GTX 750 Ti de 2 GB (2014, Maxwell 1) con `0` crashes, pasando de `1.5 FPS` con bloqueos de Windows a `4.0 FPS` de mediana y picos de `7.3 FPS` hasta el flashback y exteriores.**

⚠️ **Aviso legal / Disclaimer**: Este repositorio **NO** contiene ningún archivo del juego, ejecutables, assets ni material con derechos de autor. Solo incluye parches de código abierto (`.diff`) para la capa de traducción D3D12 **Project Leonida (`mandy`)** y scripts de lanzamiento/análisis en PowerShell.

---

## 🚀 ACTUALIZACIÓN #2 (11/12/2026) — 41 pruebas completadas: `-35.1 %` de tiempo GPU (`370.8 -> 240.5 ms`), nuevo récord de pico `8 FPS` (`127.3 ms`) y cierre del techo físico de la GTX 750 Ti (2 GB)

Tras alcanzar las **41 pruebas documentadas** y realizar un nuevo perfilado GPU completo (`LEONIDA_GPU_TIMING=1`) en la misión del barco a mar abierto, hemos incorporado **4 mejoras adicionales** a `lowvram-maxwell-patches.diff` y `scripts/play-lowend.ps1` y dado por cerrada la optimización de software sobre esta tarjeta:

1. **Descarte temprano (*early-cull*) de triángulos muertos en `mesh_vs.rs`**:
   - Carga los 3 índices de la primitiva en una sola lectura vectorial (`mask = 7`) y descarta al instante grupos fuera de rango o triángulos degenerados/descartados `(0, 0, 0)` emitiendo `(0, 0, 0, 0)` en `SV_Position` con **0 lecturas de atributos de vértice/primitiva en VRAM**.
2. **Shader de *clamp* sin atómicos ni `groupshared` (`LEONIDA_FAST_CLAMP=1` — `SOURCE_FAST` en `indirect/batch.rs` e `indirect.rs`)**:
   - Elimina `groupshared`, `GroupMemoryBarrierWithGroupSync()`, las operaciones atómicas (`InterlockedAdd` / `InterlockedMax` / `InterlockedCompareExchange`) y las lecturas del buffer `budget` en `batch_clamp()`, conservando intactos los topes ALU de seguridad y la corrección `Y=1, Z=1` para el terreno.
3. **Anillo round-robin `LEONIDA_BATCH_RING=4` (`host.rs`) y anillo de buffers de malla `LEONIDA_MESH_BUFFERS` (`draw.rs`)**:
   - Intercala los bloques de *scratch* de `64 KiB` en `batch_place()` para evitar vaciados repetidos del pipeline al transicionar recursos en `clamp batch`.
4. **Perfil final equilibrado en `scripts/play-lowend.ps1` (`0` crashes, nitidez + luz equilibrada)**:
   - Añade `LEONIDA_BARRIER_MERGE=1` (elimina ~50 % de barreras UAV globales redundantes), `LEONIDA_SHARPEN=0.85`, `AF=4x`, `manualMipBias=0.5`, `texLodScale_Global=1.5`, luz ambiental suave (`LEONIDA_AMBIENT=0.8`, `LEONIDA_AMBIENT_FLOOR=1.2` para evitar siluetas negras a contraluz sin desbordar los `1.6 GB` de VRAM) y `LEONIDA_LAND_THREADS=4` + `LEONIDA_LAND_SKIP=1` + `LEONIDA_WIDE_MERGE=1`.
   - **Impacto medido acumulado**: tiempo total de GPU recortado un **`-35.1 %`** (`370.8 ms -> 240.5 ms`, con `clamp batch` bajando `-44.8 %` de `169.89 ms` a `93.72 ms`), **nuevo récord de pico de `8 FPS` (`127.3 ms`)** en plano cercano, **`~3.4–4.4 FPS` estables** en mar abierto y **`0` crashes**.
   - **Conclusión de hardware**: confirmamos que la CPU (`i7-6700K`) espera `184–262 ms` ociosa a la **GTX 750 Ti (2 GB, Maxwell 1, 1.3 TFLOPS, sin Mesh Shaders)**, alcanzando su techo físico real sin degradar el juego; saltos mayores requieren una GPU con Mesh Shaders y más VRAM.

---
## 🚀 ACTUALIZACIÓN (10/12/2026) — Nuevo récord: `227.1 ms` (`4.40 FPS` de media) en mar abierto + 2 nuevas optimizaciones de Mesh Fallback

Tras **34 pruebas documentadas** y un nuevo perfilado GPU (`LEONIDA_GPU_TIMING=1`) en la misión del barco a mar abierto con Jason y Cal, hemos añadido **3 mejoras clave** a `lowvram-maxwell-patches.diff` y `scripts/play-lowend.ps1`:

1. **Vectorización `vec4` y recorte de atributos en `mesh_vs.rs`**:
   - Reemplaza las cargas escalares (`mask = 1`) por cargas vectoriales `rawBufferLoad.f32` (`mask = (1 << cols) - 1`), reduciendo **4× las lecturas de VRAM por atributo `vec4`** y omitiendo salidas de vértice que el Pixel Shader no lee.
   - **Impacto medido**: `-47.3 ms/frame` (+19.2 %) en la misión del barco (`293.5 ms -> 246.2 ms`).
2. **Eliminación de reserva en heap en `mesh_fallback.rs`**:
   - Sustituido `Vec<D3D12_WRITEBUFFERIMMEDIATE_PARAMETER>` en `indirect()` por un array fijo en stack `[_; 4]` en cada draw indirecto de malla.
3. **Activación real de `LEONIDA_BATCH_NO_WAIT=1` en perfil `play` ThinLTO (`indirect.rs`)**:
   - Corregido el `#[cfg(feature = "diagnostics")]` que desactivaba `LEONIDA_BATCH_WAIT_SOURCES` / `LEONIDA_BATCH_NO_WAIT` en `play`.
   - **Impacto medido**: `-38.8 ms/frame` (+14.3 %, `310.9 ms -> 272.1 ms`) sobre los `169.89 ms` de `clamp batch`.
4. **Preset récord en `play-lowend.ps1`**:
   - Incluye por defecto los **9 compute shaders pesados seguros** saltados + `LEONIDA_BATCH_NO_WAIT=1` + `LEONIDA_AMBIENT=0` (exteriores a plena luz del día) + **controles de PC (`LEONIDA_PROMPTS=pc`)** + **mod menu `F4` (`LEONIDA_MENU=1`)**.
   - **Nuevo récord histórico de mediana global**: **`227.1 ms` (`~4.40 FPS`, picos de `5–7.3 FPS`, `0` crashes)** en mar abierto.
   - **Pull Requests oficiales enviados a `leonida/mandy`**: `#3662` y `#3663`.
---

## 🖥️ Hardware de pruebas

- **GPU**: NVIDIA GeForce **GTX 750 Ti 2 GB** (Maxwell 1 / GM107, 2014, `D3D_FEATURE_LEVEL_11_0`, sin Mesh Shaders por hardware, sin `SV_Barycentrics`, sin Ray Tracing, ~`1541 MB` de VRAM usable).
- **CPU**: Intel Core **i7-6700K @ 4.00 GHz** (4 núcleos / 8 hilos, usando afinidad `0x3F` = 6 hilos para el juego + 2 libres para Windows).
- **RAM**: 24 GB DDR4.
- **SO / Disco**: Windows 11 Pro + SSD SATA.

---

## 📊 Resultados medidos (antes vs. después)

| Métrica | Inicio (sin parches) | Con nuestros 6 parches + ThinLTO |
|---|---|---|
| **FPS en mundo 3D** | `1.5 FPS` (`666 ms/frame`) | **`4.02 FPS` mediana (`249 ms`) / `7.3 FPS` pico (`137 ms`)** |
| **Pipelines rechazados (Maxwell 1)** | `400` rechazados | **`17` rechazados (`99.2 %` compilados)** |
| **`SUBMIT BUSY` (CPU)** | `340.5 ms` | **`51–121 ms` (-6×)** |
| **`COPY BACK` (VRAM→RAM)** | `202–340 ms` (`27` copias) | **`7–47 ms` (`1` copia, -5×)** |
| **Draws en sala común** | `6.000–11.269 draws` | **`3.176 draws` (-50 % con `SKIP_SHADOW_PASSES=1`)** |
| **Estabilidad** | Congelaciones totales / `0x887A0005` | **`0` crashes** (celda, pasillo, sala común, despacho, flashback y exteriores) |

---

## 🛠️ Qué incluyen nuestros parches (`lowvram-maxwell-patches.diff`)

1. **`LEONIDA_NO_BARYCENTRICS=1`** (`crates/leonida-shader/src/emit/lower.rs`, `shader_cache.rs`):
   - Alternativa para GPUs Maxwell 1 / SM 5.x sin soporte de `SV_Barycentrics` (SM 6.1). Reduce los pipelines rechazados de `400` a `17` (`99.2 %` compilados).
2. **`LEONIDA_WC_NO_BACK_ANY=1`** (`crates/leonida-gpu/src/shadow.rs`):
   - Permite activar el descarte *write-combined* incluso con `LEONIDA_CARD_BUFFERS_MB=0` (GPUs de 2–4 GB sin margen de VRAM). Recorta `SUBMIT BUSY` en **6×** y `COPY BACK` en **5×** con **0 MB extra de VRAM**.
3. **`LEONIDA_BATCH_WAIT_SOURCES=1` y `LEONIDA_BATCH_NO_WAIT=1`** (`crates/leonida-gpu/src/indirect.rs`):
   - Sustituye las barreras globales `Wait::All` en los 118 lotes `clamp batch` por barreras selectivas (`Wait::For(&read)`).
4. **`LEONIDA_OUTPUT_S=WIDTHxHEIGHT`** (`crates/leonida-loader/src/hooks.rs`):
   - Parchea la fila de modo de salida de Xbox Series S (`1920x1080` → `1280x720`, **-56 % píxeles** en todo el post-proceso y render targets) y desactiva la comprobación `int3` de sobrante del pool de scanout.
5. **`LEONIDA_SKIP_SHADER_NAMES` + arreglo de `note_drop()`** (`crates/leonida-gpu/src/pipeline.rs`):
   - Permite saltar shaders por nombre y corrige el reescaneo en `note_drop()` cuando `p.skip` está activo (eliminando picos de `1811 ms` en `RECORDING`).
6. **`LEONIDA_SKIP_SHADOW_PASSES=1`** (`crates/leonida-gpu/src/draw.rs`):
   - Detecta pases de mapas de sombras (`0` RTVs + DSV cuadrado `width == height >= 256`, respetando el pre-pass 16:9 y el G-Buffer) y salta sus draws en CPU y GPU.
7. **Arreglo de *panic* upstream con `LEONIDA_GPU_TIMING=1`** (`crates/leonida-gpu/src/shadow.rs`):
   - Evita el *out-of-bounds panic* en `&was[..n]` durante `copy_back` síncrono al perfilar la GPU.

### Scripts incluidos (`scripts/`)
- **`scripts/play-lowend.ps1`**: Lanzador optimizado para GPUs de 2 GB con inyector automático de `settings.xml` **Ultra-Potato** (`rtDynamicShadows=false`, `ssroSampleCount=0`, `lodScale=0.15`, `smallCullThreshold=4.0`, `manualMipBias=1.0`, `gamma=65`, `vSync=0`) y vigilante de afinidad de CPU (`0x3F` + `BelowNormal`).
- **`scripts/lowend-analyze.ps1`**: Analizador de logs que extrae mediana de `ms/frame`, `draws/frame`, `LEONIDA_GPU_TIMING`, pipelines rechazados y errores `0x887A`.

---

## 📋 Guía paso a paso (instalación y compilación)

1. **Clona el código fuente de Project Leonida (`mandy`)**:
   ```powershell
   git clone https://clearfieldswimming.com/leonida/mandy.git D:\mandy-mesh-src
   cd D:\mandy-mesh-src\d3d12
   ```
2. **Aplica nuestros parches**:
   ```powershell
   git apply D:\leonida-lowvram-contrib\lowvram-maxwell-patches.diff
   Copy-Item D:\leonida-lowvram-contrib\scripts\*.ps1 D:\mandy-mesh-src\d3d12\scripts\ -Force
   ```
3. **Compila en perfil `play` (ThinLTO, sin DLSS para GPUs GTX)**:
   ```powershell
   cargo build --profile play --bin leonida
   Copy-Item -Force .\target\play\leonida.exe .\target\diag\leonida.exe
   ```
4. **Edita la ruta de tu ejecutable en `scripts/play-lowend.ps1`** (línea `-Exe`) y lanza:
   ```powershell
   Set-Location D:\mandy-mesh-src\d3d12
   Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass -Force
   & .\scripts\play-lowend.ps1 -Skip "cfd83392ec9ae408"
   ```

---

## 🙏 Créditos y agradecimientos

- **Creadores y equipo de Project Leonida / `mandy`**: por crear y desarrollar la capa de traducción D3D12 original que hace posible todo esto.
- **Yamen (`y4m3n09`) & Antigravity (Google DeepMind)**: por el trabajo conjunto en las pruebas de rendimiento en la **GTX 750 Ti 2 GB**, el análisis de logs, la ingeniería inversa y el desarrollo de los 6 parches Low-VRAM / Maxwell 1 y scripts incluidos en este repositorio.

Gracias a toda la comunidad open-source por mantener viva la ingeniería inversa y permitir que incluso PCs humildes puedan aportar y mejorar el proyecto.