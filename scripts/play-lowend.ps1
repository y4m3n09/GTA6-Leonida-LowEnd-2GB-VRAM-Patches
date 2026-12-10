<#
.SYNOPSIS
    Lanzador fijo de Leonida para GTX 750 Ti (2 GB) + i7-6700K (4C/8T).
.PARAMETER Timing
    Activa LEONIDA_GPU_TIMING=1 y LEONIDA_GPU_TIMING_KINDS=60 para perfilar comandos GPU en el log.
.PARAMETER Skip
    Hashes de pipelines adicionales separados por comas a añadir a LEONIDA_SKIP_PIPELINES.
.PARAMETER Extra
    Hashtable con ajustes LEONIDA_* adicionales que sobrescriben la base.
.PARAMETER DryRun
    Imprime la configuración resultante sin arrancar el juego ni el vigilante de afinidad.
#>
param(
    [switch]$Timing,
    [string]$Skip,
    [string]$SkipNames,
    [hashtable]$Extra = @{},
    [switch]$DryRun,
    [switch]$Precompile
)

Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass -Force

if (-not $DryRun) {
    Get-Job | Stop-Job -PassThru -ErrorAction SilentlyContinue | Remove-Job -Force -ErrorAction SilentlyContinue
    Get-Process leonida, leonida_sm -ErrorAction SilentlyContinue | Stop-Process -Force
}

$env:LEONIDA_DATA_DIR = "$env:LOCALAPPDATA\Leonida\data"
$env:LEONIDA_CACHE_DIR = "$env:LOCALAPPDATA\Leonida\cache-nvidia-2"
Remove-Item Env:LEONIDA_SKIP_RT_RESOLVE, Env:LEONIDA_WATER_TRANSMISSION, Env:LEONIDA_HAIR_SHADOW_MASKS, Env:LEONIDA_PIPELINE_PANIC_CATCH -ErrorAction SilentlyContinue

# Inyectar ajustes Ultra-Potato en settings.xml antes de cada arranque (el juego lo resetea al cerrar)
$xmlPath = Join-Path $env:LEONIDA_DATA_DIR '7952987A\storage\settings\settings.xml'
if (-not $DryRun -and (Test-Path $xmlPath)) {
    if (-not (Test-Path "$xmlPath.original")) { Copy-Item $xmlPath "$xmlPath.original" -Force }
    $xmlText = [IO.File]::ReadAllText($xmlPath)
    $potato = [ordered]@{
        rtDynamicShadows                    = 'false'
        rtLODLightShadows                   = 'false'
        ssroSampleCount                     = '0'
        motionBlur                          = 'false'
        shadowParticleShadows               = 'false'
        sharpenEnabled                      = 'false'
        waterReflectionSSR                  = 'false'
        waterReflectionResX                 = '128'
        waterReflectionResY                 = '64'
        damageModelsEnabled                 = 'false'
        grassLod                            = '0.000000'
        lodScale                            = '0.150000'
        smallCullThreshold                  = '4.000000'
        texLodScale_Global                  = '1.500000'
        manualMipBias                       = '0.500000'
        decorationResolutionShift           = '3'
        anisotropicFiltering                = '4'
        directionalScreenSpaceShadowQuality = '0.000000'
        worldHeightShadowQuality            = '0.000000'
        gamma                               = '65'
        vSync                               = '0'
    }
    foreach ($k in $potato.Keys) {
        $xmlText = [regex]::Replace($xmlText, "(<$k value=`")[^`"]*(`" />)", "`${1}$($potato[$k])`${2}")
    }
    $xmlText = [regex]::Replace($xmlText, '(<uiResolution>\s*<width value=")[^"]*(" />\s*<height value=")[^"]*(" />)', '${1}1280${2}720${3}')
    [IO.File]::WriteAllText($xmlPath, $xmlText, (New-Object Text.UTF8Encoding $false))
    Write-Host "Ultra-Potato settings.xml aplicado (rtDynamicShadows=false, ssro=0, lodScale=0.15, AF=4x, mipBias=0.5, gamma=65)." -ForegroundColor Green
}

$skipList = @('68cf7088c42fc83f','cfd83392ec9ae408','34fb51b8a0312e82','cb90a66c7fe122aa','a64f464c720ebaed','4a1a6cda9de2974b','3592426e3e9142d8','14264103296aa43a','922e1d0ee1e19a85','8bbcbda6008eaa37')
if ($Skip) {
    foreach ($h in ($Skip -split ',')) {
        $t = $h.Trim()
        if ($t -and ($skipList -notcontains $t)) {
            $skipList += $t
        }
    }
}

$more = @{
    LEONIDA_PANEL              = '1'
    LEONIDA_PROMPTS            = 'pc'
    LEONIDA_MENU               = '1'
    LEONIDA_NO_BARYCENTRICS    = '1'
    LEONIDA_MAX_MESH_DRAWS     = '0'
    LEONIDA_OUTPUT_S           = '1280x720'
    LEONIDA_RENDER_SCALE       = '0.3333'
    LEONIDA_OWN_UPSCALER       = '1'
    LEONIDA_SIM_MAX_STEP_MS    = '250'
    LEONIDA_TEXTURE_BUDGET_MB  = '300'
    LEONIDA_CARD_BUFFERS_MB    = '0'
    LEONIDA_WINDOW_KB          = '256'
    LEONIDA_WINDOW_TAILS       = '1'
    LEONIDA_RT_RESOLVE         = '0'
    LEONIDA_ACTIVATE_RAYS      = '0'
    LEONIDA_SKIP_RT_SHADOW     = '1'
    LEONIDA_AMBIENT            = '0.8'
    LEONIDA_AMBIENT_FLOOR      = '1.2'
    LEONIDA_AMBIENT_SHADE      = '0.15,0.3'
    LEONIDA_AMBIENT_NEAR       = '1'
    LEONIDA_SKIP_PIPELINES     = ($skipList -join ',')
    LEONIDA_BATCH_WAIT_SOURCES = '1'
    LEONIDA_BARRIER_MERGE      = '1'
    LEONIDA_SHARPEN            = '0.85'
    LEONIDA_MESH_BUFFERS       = '1'
    LEONIDA_FAST_CLAMP         = '1'
    LEONIDA_BATCH_RING         = '4'
    LEONIDA_LAND_THREADS       = '4'
    LEONIDA_LAND_SKIP          = '1'
    LEONIDA_WIDE_MERGE         = '1'
    LEONIDA_SKIP_INDIRECT_CLAMP = '0'
    LEONIDA_BATCH_NO_WAIT      = '1'
    LEONIDA_WC_NO_BACK_ANY     = '1'
    LEONIDA_PIPELINE_WAIT_MS   = '0'
    LEONIDA_THIN_THREADS       = '4'
    LEONIDA_VIEW_THREADS       = '4'
    LEONIDA_MAP_THREADS        = '2'
    LEONIDA_REMAP_BOOST        = '0'
    LEONIDA_REMAP_SPANS        = '1'
    LEONIDA_UNGUARD_RUNS       = '1'
    LEONIDA_QUICK_FIND         = '1'
    LEONIDA_HEAP_RECHECK_EVERY = '8192'
    LEONIDA_PIPELINE_PANIC_CATCH = '1'
}

if ($Timing) {
    $more['LEONIDA_GPU_TIMING'] = '1'
    $more['LEONIDA_GPU_TIMING_KINDS'] = '60'
    $more['LEONIDA_D3D12_DRED'] = '1'
}

if ($SkipNames) {
    $more['LEONIDA_SKIP_SHADER_NAMES'] = $SkipNames
}

foreach ($k in $Extra.Keys) {
    $more[$k] = "$($Extra[$k])"
}

if (-not $DryRun) {
    # i7-6700K (8 hilos): 0x3F (6 hilos) para el juego + 2 hilos libres para Windows
    Start-Job -ScriptBlock {
        for ($i = 0; $i -lt 1800; $i++) {
            Start-Sleep -Seconds 2
            $procs = Get-Process leonida, leonida_sm -ErrorAction SilentlyContinue
            foreach ($p in $procs) {
                if ($p.WorkingSet64 -gt 500MB) {
                    try {
                        $p.PriorityClass = 'BelowNormal'
                        $p.ProcessorAffinity = [IntPtr]0x3F
                    } catch {}
                }
            }
        }
    } | Out-Null
}

$playScript = Join-Path $PSScriptRoot 'play-nvidia.ps1'
& $playScript `
    -Exe "D:\GTA6_CYBERLEEK\GTA6.Xbox.v1.0.2.1-CYBERLEEK\game_scarlett_master.exe" `
    -Build ($(if ($Timing) { 'release' } else { 'diag' })) `
    -NoDlss `
    -NoSmoothMotion `
    -NoFrameGen `
    -NoPrecompile:(-not $Precompile) `
    -WindowsBarMB 0 `
    -Log `
    -DryRun:$DryRun `
    -More $more
