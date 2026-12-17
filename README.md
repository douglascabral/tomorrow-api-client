# Tomorrow API Client

Tomorrow is an offline-first HTTP API client. Workspace data stays on this device and is encrypted with a password you choose.

## Development

Requirements: Go 1.27, Node.js with npm, and the native WebView/build dependencies required by Wails for your operating system.

Run `make` or `make help` to list all available commands. The main workflow is:

```sh
make install
make dev
make storybook
make build
make run
```

`make storybook` starts the component documentation at `http://localhost:6006`; `make build-storybook` creates the static documentation site under `src/frontend/storybook-static`. Storybook telemetry is disabled in both commands.

`make build` builds the frontend and compiles the desktop app to `build/tomorrow` using Go; the Wails CLI is not required. Set `GO`, `NPM`, `LIZARD`, `GITLEAKS`, or `TRIVY` when a tool is not available under its default command name.

Run `make release` on Linux x86-64 to build the Windows and Linux packages, or on macOS to build the disk images with `hdiutil`. Install frontend dependencies with `make install` first. Release packaging requires the Wails v3 CLI (`wails3`) and uses `dpkg-deb` on Linux. Override the release version with `make release PACKAGE_VERSION=1.1.0`.

| Target | Artifact |
| --- | --- |
| `make build-windows` | `build/windows/Tomorrow API Client.exe` for Windows x64, with the icon embedded |
| `make package-macos` | `build/macos/Tomorrow-<version>-amd64.dmg` for Intel and `build/macos/Tomorrow-<version>-arm64.dmg` for Apple Silicon, each containing `Tomorrow API Client.app` with its Finder icon and an Applications shortcut |
| `make package-linux-deb` | `build/tomorrow_<version>_amd64.deb` with the desktop entry and icon theme assets |

The macOS packaging step applies and verifies an ad hoc signature on each app bundle, then verifies each disk image and checks the signature again on the mounted app. Public downloads still require Developer ID signing and Apple notarization to pass Gatekeeper.

### iPad

Requirements: macOS with Xcode and an iPadOS Simulator runtime, Go 1.27, and Node.js 24. Run `make install`, then either:

- **Simulator:** run `make build-ipados`. The app is written to `build/ios/Build/Products/Release-iphonesimulator/Tomorrow.app`. Install it on a booted simulator with `xcrun simctl install booted <path>`.
- **iPad:** run `make install-ios` to build, sign, and install the app on your iPad over Wi-Fi or USB. First add your Apple account in Xcode, pair the iPad with this Mac, enable **Developer Mode** on the iPad, and keep both on the same network. Automatic signing may register the app and the device in your developer account. The team comes from your Apple Development certificate; set `IOS_TEAM` to use another one, `IOS_DEVICE` when more than one iPad is paired, and `IOS_BUNDLE_ID` if `org.tomorrow.Tomorrow` is not available to your team.
- **Xcode:** you can also open `src/ios/Tomorrow.xcodeproj`, choose your team under **Signing & Capabilities**, and run. Do not commit the team identifier that Xcode adds to the project.

The project builds the frontend and the Go code itself. It targets iPadOS 16.4 or later on arm64. There is no packaged download, and it is not part of CI or `make release`.

Differences from the desktop app:

- Workspaces can live in the Tomorrow API Client folder under **On My iPad** in the Files app, or in another folder chosen with the folder picker. Deleting the app also deletes the workspaces in its own folder.
- Postman exports open the share sheet. The exported file is not encrypted.
- Files attached to a request body are temporary copies. Select them again if iPadOS has removed them.
- iPadOS can suspend the app in the background, which may interrupt a running request. The workspace stays unlocked until the app is closed from the app switcher.

### Versioning and releases

The current version is **1.1.0**. The iPad project keeps its own copy in `MARKETING_VERSION` and `CURRENT_PROJECT_VERSION`; update both with the other version fields. Tomorrow follows Semantic Versioning (`MAJOR.MINOR.PATCH`). Increment MAJOR for incompatible changes, MINOR for backward compatible features, and PATCH for backward compatible fixes.

Commit the release notes at `docs/releases/<tag>.md` before creating the tag. Push a version tag such as `v1.1.0` to run the release workflow. After all four packages build, GitHub Actions publishes a release using that Markdown file as its description. Tags such as `v1.1.0-rc.1` are published as prereleases. GitHub release downloads use `Tomorrow-<version>-<os>-<arch>.<extension>`.

`make security` stages only non-ignored source files for Gitleaks and Trivy. It excludes `.env` files, generated build output, and test artifacts from scans.

### Continuous integration

GitHub Actions runs `make check`, `make lint`, `make security`, and `make e2e` on pushes to any branch and on pull requests. To require them before merging, add **Build and unit checks**, **Lint and security**, and **Playwright** as required status checks in the GitHub ruleset for the branches you want to protect.

The Linux build and Linux/Windows release jobs register their checkout as a Git safe directory so Go can record revision metadata from inside the Debian container.

Enable the optional local pre-commit hook with `git config core.hooksPath .githooks`. It checks staged changes for whitespace errors.

### Tool paths and writable Go cache

If Go or npm is not found, initialize the version managers in the current shell before running Make:

```sh
export PATH="$(go env GOROOT)/bin:$PATH"
source "$HOME/.nvm/nvm.sh"
nvm use
```

If Go reports that its cache is read-only, point it at a writable directory for that command or shell:

```sh
mkdir -p /tmp/tomorrow-go-cache
GOCACHE=/tmp/tomorrow-go-cache make build
```

The application build itself also needs the native WebView libraries required by Wails on the host operating system.

The interface follows the system language when it is Portuguese and uses Brazilian Portuguese; other system languages use English. To add a language, add its message catalog under `src/frontend/src/locales` and register its locale in `src/frontend/src/i18n.ts`. Keep message keys in English so missing translations continue to use the English source text.

Create a workspace by choosing a parent folder and a workspace name. The encrypted `workspace.enc` file is created in a new folder below that parent. To reopen a workspace, choose its root folder and enter the same password. Losing the password makes the workspace unrecoverable.

After unlocking, create collections, folders, and requests in the sidebar. Adding a request expands its collection and focuses the new request. Use an item's **⋯** menu to rename, add, duplicate, move, reorder, run, or delete it. Each top-level collection has its own environments and variables, stored with the encrypted workspace. Select the active environment of the open collection in the request toolbar, or choose a collection under **Environments** to manage its variables. Duplicating a collection copies its environments and deleting it removes them; a collection moved into another takes its environments along. Workspaces from earlier versions keep their variables: the environments that were shared by the whole workspace are copied into every collection the first time you unlock it. Importing a Postman collection creates one collection, and an imported Postman environment is added to the collection you choose. Params and Headers use editable key-value tables, while Auth supports Bearer and Basic credentials. Environment variables are suggested in request URLs, parameter/header values, and the JSON body. Multipart text fields accept JSON in the body editor; named file fields use the table below, with multiple removable files per field. Request edits stay as drafts until **Save**; moving away opens an in-app choice to save, discard, or stay. **Send** saves the current request and sends it only after the button is pressed, with progress feedback while saving or sending. **Cancel request** stops a request or a collection run in progress; a canceled request stays in History because the server may already have received it. Generated cURL, PHP, Node.js, Python, Go, and Java snippets open in a modal and include configured parameters, headers, authentication, body data, and attached files. GNU Wget cannot send multipart requests, so its snippet explains the limitation and provides the equivalent cURL command. The response body and request body can be formatted as JSON; sent headers include the HTTP request line, and the Timeline shows URL, method, status, and duration. Responses stay in memory; request history is encrypted with workspace data. HTML preview uses the response URL as its base and runs scripts in a sandboxed frame so relative assets can load without exposing the app origin.

Request scripts use `request`, `response`, and `environment` objects. Pre-request scripts can update the outgoing request. Post-response scripts can save string values such as tokens with `environment.accessToken = String(data.access_token)`; Tomorrow saves those values in the active encrypted environment for later requests. Test scripts run after post-response scripts and report failures when an assertion throws an error.

On Linux, `make build` creates the application desktop entry and hicolor icon assets under `build/share`. `make run` exposes that directory to GTK so the title bar can resolve the Tomorrow icon when using the GTK4 backend.

Environment variables can be marked exportable. Unchecked values are omitted from Postman exports. The app asks for confirmation before deleting environments and removing editor rows.

New and clicked collections are selected in the sidebar without closing the open request. Collections and folders can be expanded or collapsed. Drag a request or folder by its handle onto a collection or folder to move it, or to the top or bottom edge of an item to reorder it.

Drag the response divider or use the keyboard on the resize control to change the response panel height; use its toggle to minimize or restore it.

Open **Settings** from the sidebar to choose English or Brazilian Portuguese, select the System, Light, Dark, or High contrast appearance, and set request timeouts from 10 to 120 seconds. Preferences are stored on this device. System appearance follows the operating system's light or dark setting and updates while the app is open. Requests use the system proxy settings. Workspaces are locked when the app closes. On macOS, closing the window only hides it: click the Dock icon to show it again with the workspace still unlocked, or quit the app (Cmd+Q) to lock it. Change the workspace password in Settings to re-encrypt its data.

HTTP requests identify the client with `User-Agent: Tomorrow/1.1.0`. A request-level `User-Agent` header can override the default.

In **History**, confirm before removing a single request or clearing every entry. History changes are saved in the encrypted workspace.
