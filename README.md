# PR assets

Before/after GIFs embedded in pull requests to [hardbeat920/monocode](https://github.com/hardbeat920/monocode). Every PR that changes something visible in the app gets one.

## Making one

```sh
swift make-gif.swift scenes/<name>.json <name>.gif
```

A scene is a list of frames. Each frame gives the text and caret of the `before` and `after` panes, how long it shows, and either a `key` (drawn as a keycap) or a `caption`. `scenes/caret.json` is a complete example. Set `textAreaFits` when the width of the text area matters to the bug. A pane's caret is either `caret: [row, column]` or `caretHeldAtEdgeOfRow`, for a caret the app holds at the right edge after spaces that hang past it. A pane can also carry `selected: [row, startColumn, endColumn]` and a `menu` (`at: [row, column]`, `items`), as in `scenes/selection-copy.json`. `monospace: [[row, column, length]]` marks text the app draws in its monospace font, and a pane with no caret is plain rendered text (`scenes/dollars.json`).

Timing used so far: 0.36s for the opening frame, 0.52s per step, 1.04s for the last frame.

The panes are drawn by the script, not captured from the app, so the scene has to state what the app actually does before and after. Check both against a test or the running build.

`glyph.gif`, `keys.gif`, `mouse.gif` and `undo.gif` predate the script and have no scene file.

## Embedding

Commit the GIF and its scene to this branch, push, then put this under the PR's paragraph:

```md
![before and after](https://raw.githubusercontent.com/xxandervargad/monocode/pr-assets/<name>.gif)
```

Append `?v=2` (then `?v=3`, ...) after replacing a GIF, or GitHub keeps serving the cached one.
