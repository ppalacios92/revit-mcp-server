# Team Setup: Revit MCP with Claude (Windows, Revit 2025)

This guide installs the Revit MCP server from this repository
(https://github.com/ppalacios92/revit-mcp-server) and connects it to Claude
Desktop and, optionally, Claude Code. These are the steps that were tested on
the office machines with Revit 2025 (Spanish interface), version `v2.2.1`
(138 tools).

| Item | Value |
| --- | --- |
| Repository | https://github.com/ppalacios92/revit-mcp-server |
| Team release | https://github.com/ppalacios92/revit-mcp-server/releases/tag/tf-2.2.1 |
| Revit add-in | `mcp-servers-for-revit-v2.2.1-Revit2025.zip` (about 66 MB) from the team release |
| Server | built from this repository, tag `tf-2.2.1` |
| Clone folder used below | `%USERPROFILE%\revit-mcp-server` |
| Shell | PowerShell, normal user (not administrator) |

## How it works

```
Claude ──stdio──> MCP server (Node, server\build\index.js) ──TCP localhost:8080──> Revit add-in ──> Revit API
```

The server tells Claude which tools exist and forwards each call. The add-in
runs the call inside Revit. Server and add-in must be the same version.

---

## 1. Prerequisites

```powershell
node --version   # v18 or later
git --version
```

If either is missing:

```powershell
winget install OpenJS.NodeJS.LTS --accept-source-agreements --accept-package-agreements
winget install Git.Git
```

Then close every PowerShell window and open a new one.

Claude Desktop: https://claude.ai/download

## 2. Remove any old MCP add-in (Revit closed)

```powershell
explorer "$env:APPDATA\Autodesk\Revit\Addins\2025"
```

Delete `mcp-servers-for-revit.addin` and `revit_mcp_plugin\` if they exist.
Two MCP add-ins cannot run at the same time (both use port 8080).

## 3. Clone the repository and build the server

```powershell
cd $env:USERPROFILE
git clone https://github.com/ppalacios92/revit-mcp-server.git
cd revit-mcp-server
git checkout tf-2.2.1
cd server
npm install
npm run build
Test-Path ".\build\index.js"
```

Expected at the end:

```
Build complete: build/index.js + build/sql-wasm.wasm
Generated ...tool-schemas.txt with 138 tools
No Revit addins folders found — skipping deploy
True
```

`npm warn` and `vulnerabilities` messages are harmless; only `ERR!` matters.
Do not run `npm audit fix`. "skipping deploy" is expected: the add-in comes
from the release ZIP.

If the clone is inside Dropbox or OneDrive, stop the sync of `node_modules`
before `npm install`:

```powershell
New-Item -ItemType Directory -Force node_modules | Out-Null
Set-Content -Path node_modules -Stream com.dropbox.ignored -Value 1
```

## 4. Install the Revit add-in

Download `mcp-servers-for-revit-v2.2.1-Revit2025.zip` from the team release:
https://github.com/ppalacios92/revit-mcp-server/releases/tag/tf-2.2.1

With Revit closed:

```powershell
$zip = "$env:USERPROFILE\Downloads\mcp-servers-for-revit-v2.2.1-Revit2025.zip"
Expand-Archive $zip -DestinationPath "$env:APPDATA\Autodesk\Revit\Addins\2025" -Force
Get-ChildItem "$env:APPDATA\Autodesk\Revit\Addins\2025" -Recurse | Unblock-File
Test-Path "$env:APPDATA\Autodesk\Revit\Addins\2025\mcp-servers-for-revit.addin"
Test-Path "$env:APPDATA\Autodesk\Revit\Addins\2025\revit_mcp_plugin\RevitMCPPlugin.dll"
```

Both lines must print `True`.

## 5. Connect Claude Desktop

1. Quit Claude Desktop completely: tray icon next to the clock, right click,
   **Quit**. If it stays open it can overwrite the file.
2. Run the configuration script from the repository:

   ```powershell
   cd "$env:USERPROFILE\revit-mcp-server"
   powershell -ExecutionPolicy Bypass -File .\scripts\configure-claude-desktop.ps1
   ```

   It adds a `revit` entry to every Claude Desktop configuration folder
   (Microsoft Store and regular installs use different folders, and newer
   versions use `%LOCALAPPDATA%\Claude-Data\claude_<id>\`), keeps the existing
   settings and leaves a `.bak` copy.

   Manual alternative: Claude Desktop → **Settings → Developer → Edit Config**
   opens the file the app really uses. Add this block (with your user name) and
   save:

   ```json
   {
     "mcpServers": {
       "revit": {
         "command": "C:\\Program Files\\nodejs\\node.exe",
         "args": ["C:\\Users\\<user>\\revit-mcp-server\\server\\build\\index.js"]
       }
     }
   }
   ```

3. Open Claude Desktop, use the **Chat** tab (not the Code tab), new chat →
   **+ → Connectors**. **revit** must be listed with its switch on.

Keep the server active: the `revit` connector stays configured and starts
every time Claude Desktop opens. If it is switched off in a chat, switch it on
again in **+ → Connectors**. Under **Tool access**, keep confirmation on for
write tools (`create_*`, `delete_*`, `set_element_parameters`,
`send_code_to_revit`) and allow read tools (`get_*`).

## 6. Connect Claude Code (optional)

To use the same server from Claude Code in any folder:

```powershell
claude mcp add revit --scope user -- "C:\Program Files\nodejs\node.exe" "$env:USERPROFILE\revit-mcp-server\server\build\index.js"
claude mcp list
```

`revit` must appear as connected. Inside Claude Code, `/mcp` shows its state.

## 7. Connect Revit

1. Open Revit 2025 with a **copy** of a project.
2. Unknown add-in prompt → **Always Load**.
3. Tab **Complementos** (Add-Ins) → panel **Revit MCP Plugin** →
   **Revit MCP Switch** → wait for green.

The switch has to be green in every Revit session in which Claude should work.

## 8. Test

In a Claude Desktop chat:

| Message | Expected |
| --- | --- |
| `Usa say_hello en Revit` | "Hello MCP!" dialog in Revit and confirmation in Claude |
| `Dame la info del proyecto: niveles, fases y vínculos` | levels, phases and links (read only) |
| `Lista los cajetines y las plantillas de vista disponibles` | title blocks and view templates (read only) |
| `Muéstrame los parámetros del elemento seleccionado` | instance and type parameters of the selected element |

## Update to a new team release

```powershell
cd "$env:USERPROFILE\revit-mcp-server"
git fetch --tags
git checkout <new tag>
cd server
npm install
npm run build
```

Then repeat step 4 with the matching ZIP (Revit closed) and restart Claude
Desktop. Server and add-in must keep the same version.

## Troubleshooting

| Symptom | Fix |
| --- | --- |
| `node` not recognized | Step 1, then open a new PowerShell |
| `revit` not in Connectors | Claude Desktop was open while configuring (`Stop-Process -Name Claude -Force`, run step 5 again); or the Code tab is in use instead of Chat. **Settings → Connectors** lists only web connectors; local servers appear under **+ → Connectors** in a chat |
| Server log | `Get-Content "$env:LOCALAPPDATA\Claude\logs\mcp-server-revit.log" -Tail 20` |
| Does the server start? | `& "C:\Program Files\nodejs\node.exe" "$env:USERPROFILE\revit-mcp-server\server\build\index.js"` waits silently = OK (Ctrl+C to exit) |
| No panel in Revit | the `.addin` must be directly in `Addins\2025\`, not in a subfolder; run `Unblock-File` again |
| "Connection refused" | switch not green, or port busy: `netstat -ano \| findstr :8080` |
| "Parameter not found" | Revit in Spanish uses Spanish parameter names (`Comentarios`, `Marca`); ask for `get_element_parameters` first |

## Rules

- Work on a **copy** of the model: the actions of one conversation are not
  grouped into a single undo.
- Use Claude Desktop or Claude Code, not the in-Revit **MCP Panel**: the panel
  needs its own billed API key and runs tools without confirmation.
- Uninstall: delete `mcp-servers-for-revit.addin` and `revit_mcp_plugin\` from
  `%APPDATA%\Autodesk\Revit\Addins\2025`, and remove the `revit` entry from
  Claude (`claude mcp remove revit --scope user` for Claude Code).
