<p align="center">
  <img src="Logo/128p.png" alt="Jotter icon" width="100" />
</p>

# Jotter

> [!NOTE]
> Jotter was an experiment that didn't bear fruit. The app works, but I'm not developing it further for now, so this
> repository is archived. You're welcome to fork it and take it somewhere.

Write a note without leaving what you are doing. Jotter lives in the macOS menu bar and opens a small floating window
with a keyboard shortcut.

![The note window](docs/images/note.png)

## What it does

- **Jot from anywhere.** Press the shortcut, type, and press ⌘↩ to save. Esc hides the window and keeps your draft.
- **Tag as you type.** Any `#word` in a note becomes a tag.
- **Find notes again.** The history window filters by date and searches tags, with suggestions as you type.
- **Glance at recent notes.** Quick Recall shows the last few and disappears when you click elsewhere.
- **Take your notes with you.** Export them as JSON or plain text, or save the whole SQLite database.

<p>
  <img src="docs/images/history.png" alt="The history window" width="400" />
  <img src="docs/images/quick-recall.png" alt="The Quick Recall window" width="400" />
</p>

## Shortcuts

| Action | Default |
| --- | --- |
| New note | ⇧⌘ and the key right of L: `;` on a US keyboard, `Ç` on a Portuguese one |
| Quick Recall | ⇧⌘R |
| History | ⇧⌘H |
| Save the note | ⌘↩ |
| Hide the window | Esc |

The first three work in every app, so they take over shortcuts such as ⇧⌘R in browsers. Change them in Settings.

## Install

Jotter needs macOS 15 or newer. There is no download, so build it from source with Xcode 16.2 or newer (tested with
Xcode 27.0):

```sh
./Scripts/build-release.sh CODE_SIGN_STYLE=Manual CODE_SIGN_IDENTITY=- DEVELOPMENT_TEAM=
cp -R build/Jotter.app /Applications/
```

The settings after the script name sign the app for your own Mac, without an Apple developer account.

## Privacy

Notes stay on your Mac, in
`~/Library/Containers/io.github.jmg-duarte.Jotter/Data/Library/Application Support/Jotter/notes.sqlite`. Jotter runs in
the macOS sandbox without network access.

## Development

Open `Jotter.xcodeproj` and run the **Jotter** scheme. To sign with your own account, change the team under Signing &
Capabilities. Debug builds keep their notes in a separate `notes_debug.sqlite`, and the **Jotter (Reset DB)** scheme
starts with an empty one.

Run the tests with ⌘U, or from a terminal:

```sh
xcodebuild test -project Jotter.xcodeproj -scheme Jotter -destination 'platform=macOS' \
  CODE_SIGN_STYLE=Manual CODE_SIGN_IDENTITY=- DEVELOPMENT_TEAM=
```

`./Scripts/bump-version.sh patch --build` raises the version and build number before a release.

Jotter is built with [GRDB](https://github.com/groue/GRDB.swift) and
[KeyboardShortcuts](https://github.com/sindresorhus/KeyboardShortcuts).

## License

Jotter is released under the [MIT License](LICENSE).
