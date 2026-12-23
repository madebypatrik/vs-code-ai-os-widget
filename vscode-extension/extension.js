// AgentPill Opener: handles vscode://madebypatrik.agentpill-opener/open?kind=<local|cli>&session=<id>
// and opens that Copilot chat. AgentPill (the menu bar app) sends this link when a session is clicked.
const vscode = require('vscode');

const SESSION_ID = /^[A-Za-z0-9-]{1,64}$/;
const CHAT_EDITOR = 'workbench.editor.chatSession';

/**
 * Opens the chat. Copilot CLI chats run in VS Code's agent host and open through their session
 * link (agent-host-session://agent-host-copilotcli/<id>, the same link "Copy Link" gives).
 * Local chats open in the chat session editor (vscode-chat-session://local/<base64url(id)>).
 */
async function openChat(kind, id) {
  if (kind === 'cli') {
    const link = vscode.Uri.from({ scheme: 'agent-host-session', authority: 'agent-host-copilotcli', path: `/${id}` });
    if (await vscode.env.openExternal(link)) return;
    throw new Error('The session link was not handled');
  }
  const encoded = Buffer.from(id, 'utf8').toString('base64url');
  const resource = vscode.Uri.from({ scheme: 'vscode-chat-session', authority: 'local', path: `/${encoded}` });
  await vscode.commands.executeCommand('vscode.openWith', resource, CHAT_EDITOR);
}

function activate(context) {
  context.subscriptions.push(
    vscode.window.registerUriHandler({
      async handleUri(uri) {
        if (uri.path !== '/open') return;
        const query = new URLSearchParams(uri.query);
        const kind = query.get('kind');
        const id = query.get('session');
        if ((kind !== 'local' && kind !== 'cli') || !id || !SESSION_ID.test(id)) return;
        try {
          await openChat(kind, id);
        } catch (error) {
          console.warn('AgentPill Opener: could not open the chat', error);
          await vscode.commands.executeCommand('workbench.action.chat.open');
        }
      },
    }),
  );
}

function deactivate() {}

module.exports = { activate, deactivate };
