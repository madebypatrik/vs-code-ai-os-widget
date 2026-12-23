#!/bin/bash
# Packs vscode-extension/ into build/agentpill-opener.vsix (a VSIX is a zip; no npm needed).
set -euo pipefail
cd "$(dirname "$0")/.."

VERSION=$(/usr/bin/python3 -c 'import json; print(json.load(open("vscode-extension/package.json"))["version"])')
OUT="build/agentpill-opener.vsix"
STAGE=$(mktemp -d)
trap 'rm -rf "$STAGE"' EXIT

mkdir -p "$STAGE/extension" build
cp vscode-extension/package.json vscode-extension/extension.js LICENSE "$STAGE/extension/"

cat > "$STAGE/[Content_Types].xml" <<'XML'
<?xml version="1.0" encoding="utf-8"?>
<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">
  <Default Extension=".json" ContentType="application/json"/>
  <Default Extension=".js" ContentType="application/javascript"/>
  <Default Extension=".vsixmanifest" ContentType="text/xml"/>
  <Default Extension="" ContentType="text/plain"/>
</Types>
XML

cat > "$STAGE/extension.vsixmanifest" <<XML
<?xml version="1.0" encoding="utf-8"?>
<PackageManifest Version="2.0.0" xmlns="http://schemas.microsoft.com/developer/vsx-schema/2011">
  <Metadata>
    <Identity Language="en-US" Id="agentpill-opener" Version="$VERSION" Publisher="madebypatrik"/>
    <DisplayName>AgentPill Opener</DisplayName>
    <Description xml:space="preserve">Lets AgentPill open a specific Copilot chat in VS Code.</Description>
    <Categories>Other</Categories>
    <Properties>
      <Property Id="Microsoft.VisualStudio.Code.Engine" Value="^1.100.0"/>
      <Property Id="Microsoft.VisualStudio.Code.ExtensionKind" Value="ui"/>
    </Properties>
  </Metadata>
  <Installation>
    <InstallationTarget Id="Microsoft.VisualStudio.Code"/>
  </Installation>
  <Dependencies/>
  <Assets>
    <Asset Type="Microsoft.VisualStudio.Code.Manifest" Path="extension/package.json" Addressable="true"/>
  </Assets>
</PackageManifest>
XML

rm -f "$OUT"
(cd "$STAGE" && zip -qrX "$OLDPWD/$OUT" "[Content_Types].xml" extension.vsixmanifest extension)
echo "Byggd: $OUT"
