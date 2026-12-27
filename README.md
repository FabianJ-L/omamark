# Omamark

[![Build](https://github.com/FabianJ-L/omamark/actions/workflows/build.yml/badge.svg)](https://github.com/FabianJ-L/omamark/actions/workflows/build.yml)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue)](LICENSE)

A small benchmark app for [Omarchy](https://omarchy.org) that shows what a PC
is good at: everyday speed, compiling, graphics, training AI, and running a
language model locally. Every PC gets the same fixed workloads, so you can put
the results of several PCs side by side. Nothing is uploaded.

![Omamark comparing two results, with a card for each profile](docs/screenshot.png)

| Profile | What is measured | With |
| --- | --- | --- |
| `basics` | CPU with one and all threads, memory, SSD | 7-Zip, fio, a memory copy |
| `coding` | Compiling made-up C code on all threads | gcc |
| `graphics` | Rendering at 1920×1080, on every GPU | glmark2 (OpenGL ES) |
| `training` | Training a small image network and a small Transformer | PyTorch (NVIDIA, AMD, or CPU) |
| `inference` | Reading a prompt and writing an answer, on every GPU and the CPU | llama.cpp (Vulkan), Qwen2.5 1.5B |
| `endurance` | How much speed is left after 10 minutes of full load | 7-Zip |
| `battery` | Hours it would last idle, and CPU speed without the charger | the battery's own sensor, 7-Zip |

`endurance` and `battery` only run when you pick them. 100 points in a profile
is as fast as the [reference PC](#fair-numbers), 200 is twice as fast.

## Install

```sh
curl -fsSL https://raw.githubusercontent.com/FabianJ-L/omamark/main/install.sh | bash
```

It installs Qt 6, the benchmark tools and the build tools with pacman, builds
Omamark, and installs it as a package. Then open **Omamark** from the app
launcher (`Super` + `Space`) or run `omamark`.

The two AI profiles need more: PyTorch (about 6 GB with NVIDIA, more with AMD)
and a language model (1.3 GB). Omamark downloads them only when you press the
button for it, into `~/.local/share/omamark`. To keep them on another drive, run
`omamark home /path/to/folder` first.

**Prebuilt package (x86_64):** download `omamark-*.pkg.tar.zst` from the
[latest release](https://github.com/FabianJ-L/omamark/releases/latest), then

```sh
sudo pacman -U omamark-*.pkg.tar.zst
```

**By hand:**

```sh
git clone https://github.com/FabianJ-L/omamark
cd omamark
bin/install
```

**Uninstall:** `sudo pacman -R omamark`, and delete the folder that
`omamark home` prints.

**Update:** run `oma-update`. Every [Oma app](https://github.com/FabianJ-L/oma)
installs it; it updates all of them at once, from GitHub.

## Compare PCs

Results are files in the folder that `O` opens. Copy one to another PC and drop
it on the window there, or run `omamark import FILE`. A file holds the PC model,
CPU, GPUs, memory, OS and kernel, but no user name, host name or serial number.

## Shortcuts

| Key | Action |
| --- | --- |
| `Space` | Measure the selected profiles |
| `1`–`7` | Select or leave out a profile |
| `Esc` | Stop the measurement |
| `←` `→` | Older or newer result |
| `C` | Compare with the next result |
| `O` | Open the folder with the results |
| `?` | Show or hide help |
| `Q` | Quit |

## Command line

```sh
omamark run                       # everything except endurance and battery
omamark run coding inference      # only these
omamark setup                     # get what is missing, asks before each download
omamark list
omamark compare A B               # names from the list, or files
omamark --help
```

### Other Linux systems

The commands work without the window, with Python 3.12 or newer and nothing to
build: clone the repository and use `./omamark` instead of `omamark`.
`./omamark setup` says which tools to install.

## Fair numbers

- Omamark warns if the PC runs on battery, in a power saving profile, or if
  other programs keep the CPU or a GPU busy. Results measured anyway are marked with `!`.
- Every test runs three times and the median counts. Values that vary by more
  than 10 % are marked, and a difference smaller than the noise shows as `≈`.
- PyTorch, llama.cpp and the model are pinned. 7-Zip, fio, gcc and glmark2 come
  from the distribution, so on PCs that aren't equally up to date a small
  difference can come from the tools. A newer gcc in particular may be slower.
- The points are relative to one laptop: Ryzen 9 8945HS, GeForce RTX 4060
  Laptop, 16 GB RAM. `battery` has no reference yet and shows no points. They are no match for the scores of other benchmarks.

**Not tested yet:** AMD GPUs with ROCm, Intel GPUs, and ARM.

## Build

```sh
bin/build      # build/omamark
bin/test       # tests, offscreen
bin/install    # package and install, so it shows up in the launcher
```

`omamark` is the Python script that measures. The window in `src/` starts it and
shows what it reports. If a workload changes, raise `SUITE` in the script, and
measure `reference.json` again.

## License

MIT
