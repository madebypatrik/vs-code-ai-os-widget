#!/bin/bash
# Bygger AgentPill, installerar i /Applications, slår på "starta vid inloggning" och startar appen.
set -euo pipefail
cd "$(dirname "$0")/.."

./scripts/build-app.sh
pkill -x AgentPill 2>/dev/null || true
sleep 0.5
rm -rf /Applications/AgentPill.app
cp -R build/AgentPill.app /Applications/AgentPill.app
/Applications/AgentPill.app/Contents/MacOS/AgentPill --register-login-item
/Applications/AgentPill.app/Contents/MacOS/AgentPill --install-hooks
open /Applications/AgentPill.app

# AgentPill Opener: lets a click open the exact chat in VS Code.
CODE_CLI="/Applications/Visual Studio Code.app/Contents/Resources/app/bin/code"
if [ -x "$CODE_CLI" ]; then
  ./scripts/build-vscode-extension.sh
  "$CODE_CLI" --install-extension build/agentpill-opener.vsix --force >/dev/null 2>&1 \
    && echo "VS Code-extension installerad (starta om extensions i VS Code för att ladda den)" \
    || echo "Kunde inte installera VS Code-extensionen"
fi
echo "Installerad: /Applications/AgentPill.app"
