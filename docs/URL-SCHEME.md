# URL scheme

NeoPaste registers the `neopaste://` URL scheme so that scripts and automation tools can drive it. Opening one of these URLs does the same thing as the matching action in the menu bar. NeoPaste needs to be installed; opening a URL launches it if it is not already running.

## Actions

| URL | What it does |
| --- | --- |
| `neopaste://save` | Saves the current clipboard content now, in the default format |
| `neopaste://save?format=png` | Saves the current clipboard content in the given format |
| `neopaste://batch?on=1` | Turns Batch Mode on |
| `neopaste://batch?on=0` | Turns Batch Mode off |
| `neopaste://batch` | Toggles Batch Mode |
| `neopaste://settings` | Opens Settings |

## Formats

`format` accepts any format that is valid for what is currently on the clipboard:

`png`, `jpg`, `heic`, `tiff`, `gif`, `bmp`, `pdf`, `txt`, `md`, `rtf`, `html`, `csv`, `json`, `svg`, `webloc`, `zip`, `ocr`

`ocr` saves the text found in a copied image as a `.txt` file.

For example, `format=png` works when the clipboard holds an image and `format=md` when it holds text. A format that does not fit the content cannot be used for that save.

Files are saved to the same place, and with the same naming rules, as a save from the menu bar.

## Examples

From Terminal:

```bash
open "neopaste://save?format=md"
```

```bash
# Collect everything you copy for a while, then stop
open "neopaste://batch?on=1"
# ... copy things ...
open "neopaste://batch?on=0"
```

## Where it works

- **Terminal and shell scripts**: `open "neopaste://..."`. Keep the quotes, since `?` and `&` mean something to the shell.
- **Shortcuts**: add the "Open URLs" action with a `neopaste://` URL.
- **Raycast and Alfred**: create a quicklink or a workflow that opens the URL.
