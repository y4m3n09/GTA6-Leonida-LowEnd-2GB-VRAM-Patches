# Leonida Low-VRAM & Maxwell 1 (GTX 750 Ti 2 GB) Patches

> **Cómo conseguimos arrancar, estabilizar y jugar a GTA VI (build Xbox Series S) en una NVIDIA GTX 750 Ti de 2 GB (2014, Maxwell 1) con `0` crashes, pasando de `1.5 FPS` con bloqueos de Windows a `4.0 FPS` de mediana y picos de `7.3 FPS` hasta el flashback y exteriores.**

⚠️ **Aviso legal / Disclaimer**: Este repositorio **NO** contiene ningún archivo del juego, ejecutables, assets ni material con derechos de autor. Solo incluye parches de código abierto (`.diff`) para la capa de traducción D3D12 **Project Leonida (`mandy`)** y scripts de lanzamiento/análisis en PowerShell.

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
   git clone https://github.com/ProjectLeonida/mandy.git D:\mandy-mesh-src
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

Todo el mérito de hacer posible esta capa de traducción D3D12 es de los **creadores y colaboradores de Project Leonida (`mandy`)** y de toda la comunidad open-source detrás del proyecto, incluyendo a:
- **Equipo y creadores de Project Leonida / `mandy`**.
- Colaboradores citados en el código base y documentación técnica: **beloooo (`VIctory-Belobug-AMD`)**, **trustno1**, **DoubleGhosty / NoLogicAlan (`cool_fox`)**, **KyleS98 (`VIctory-Neo`)**, **lobomfz (`VIctory-xmem`)**, **fxceless**, **101Leafy**, **fuzeofficial** y **Bebrik229**.

Gracias por mantener viva la ingeniería inversa abierta y permitir que incluso hardware humilde de 2014 pueda ayudar a depurar y mejorar el proyecto.