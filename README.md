# qmc-extras

Optional parts for [qmc](https://github.com/qlyco/qmc). In qmc, `pkg list qlycoworks.com/qmc-extras` shows them and `pkg install qlycoworks.com/qmc-extras/shell` gets one.

| Package | |
|---|---|
| `shell` | Replaces the command line with a gui shell after a `reboot`. `pkg remove shell` brings the command line back |

`shell` also installs the programs from [qmc-tools](https://github.com/qlyco/qmc-tools) that it opens files with. Its icons are from [1-bit Pixel Icons](https://nikoichu.itch.io/pixel-icons) by Nikoichu (CC0).

After a change, run `pkg pack` on the package and then on this folder. qmc downloads the files from GitHub Pages.
