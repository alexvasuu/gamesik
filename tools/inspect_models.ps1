param(
  [string[]]$ModelPaths = @("assets/man_base_rigged.glb", "assets/woman_base_rigged.glb"),
  [string]$OutputPath = "build/model-inspection.txt"
)
$ErrorActionPreference = "Stop"
New-Item -ItemType Directory -Force (Split-Path $OutputPath) | Out-Null
$report = New-Object System.Collections.Generic.List[string]
foreach ($path in $ModelPaths) {
  $report.Add("============================================================")
  $report.Add("MODEL: $path")
  if (-not (Test-Path $path)) { $report.Add("MISSING"); continue }
  $bytes = [System.IO.File]::ReadAllBytes((Resolve-Path $path))
  if ([System.Text.Encoding]::ASCII.GetString($bytes, 0, 4) -ne "glTF") { throw "Invalid GLB: $path" }
  $jsonLength = [BitConverter]::ToInt32($bytes, 12)
  $jsonText = [System.Text.Encoding]::UTF8.GetString($bytes, 20, $jsonLength).Trim([char]0, [char]32)
  $gltf = $jsonText | ConvertFrom-Json
  $report.Add(("File bytes: {0}" -f $bytes.Length))
  $report.Add(("Nodes: {0}; Meshes: {1}; Skins: {2}; Animations: {3}; Materials: {4}" -f @($gltf.nodes).Count, @($gltf.meshes).Count, @($gltf.skins).Count, @($gltf.animations).Count, @($gltf.materials).Count))
  $report.Add("-- SKIN / BONE NAMES --")
  foreach ($skin in $gltf.skins) {
    $report.Add(("Skin: {0}" -f $skin.name))
    foreach ($joint in $skin.joints) {
      $node = $gltf.nodes[[int]$joint]
      $report.Add(("  [{0}] {1}" -f $joint, $node.name))
    }
  }
  $report.Add("-- MESH NODES --")
  for ($i = 0; $i -lt @($gltf.nodes).Count; $i++) {
    $node = $gltf.nodes[$i]
    if ($null -ne $node.mesh) {
      $mesh = $gltf.meshes[[int]$node.mesh]
      $skinName = ""
      if ($null -ne $node.skin) { $skinName = " skin=$($gltf.skins[[int]$node.skin].name)" }
      $report.Add(("Node [{0}] {1} -> mesh={2} {3}{4}" -f $i, $node.name, $node.mesh, $mesh.name, $skinName))
    }
  }
  $report.Add("-- MORPH TARGETS --")
  for ($i = 0; $i -lt @($gltf.meshes).Count; $i++) {
    $mesh = $gltf.meshes[$i]
    foreach ($primitive in $mesh.primitives) {
      if ($primitive.targets) {
        $names = @()
        if ($mesh.extras -and $mesh.extras.targetNames) { $names = @($mesh.extras.targetNames) }
        $report.Add(("Mesh {0} {1}: {2} target(s): {3}" -f $i, $mesh.name, @($primitive.targets).Count, ($names -join ", ")))
      }
    }
  }
  $report.Add("-- ANIMATIONS --")
  foreach ($animation in $gltf.animations) {
    $report.Add(("Animation: {0}" -f $animation.name))
  }
  $report.Add("-- MATERIALS --")
  foreach ($material in $gltf.materials) {
    $report.Add(("Material: {0}" -f $material.name))
  }
  $report.Add("-- NODE NAMES --")
  foreach ($node in $gltf.nodes) { $report.Add(("  {0}" -f $node.name)) }

  # Extract embedded glTF images for visual inspection of UV texture regions.
  $binHeaderOffset = 20 + $jsonLength
  $binLength = [BitConverter]::ToInt32($bytes, $binHeaderOffset)
  $binStart = $binHeaderOffset + 8
  if ($gltf.images) {
    $imageIndex = 0
    foreach ($image in $gltf.images) {
      if ($null -ne $image.bufferView) {
        $view = $gltf.bufferViews[[int]$image.bufferView]
        $offset = $binStart + [int]$view.byteOffset
        $length = [int]$view.byteLength
        $mime = [string]$image.mimeType
        $extension = if ($mime -eq "image/png") { "png" } elseif ($mime -eq "image/jpeg") { "jpg" } else { "bin" }
        $imageDir = Join-Path (Split-Path $OutputPath) "model-images"
        New-Item -ItemType Directory -Force $imageDir | Out-Null
        $imagePath = Join-Path $imageDir ("{0}-texture-{1}.{2}" -f ([IO.Path]::GetFileNameWithoutExtension($path)), $imageIndex, $extension)
        $imageBytes = New-Object byte[] $length
        [Array]::Copy($bytes, $offset, $imageBytes, 0, $length)
        [System.IO.File]::WriteAllBytes($imagePath, $imageBytes)
        $report.Add(("Extracted embedded image: {0} ({1} bytes, {2})" -f $imagePath, $length, $mime))
        $imageIndex++
      }
    }
  }
}
$report | Set-Content -Path $OutputPath -Encoding utf8
Get-Content $OutputPath
