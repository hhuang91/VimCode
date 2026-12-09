# 👨🏻‍💻 VimCode

A NeoVim setup intended to replace VS Code.

__Warning:__ After replacing VS Code with VimCode, you may experience lightning fast IDE performance and a lot of less RAM usage. Please enjoy responsibly.

___credit___: Modified from starter template of [LazyVim](https://github.com/LazyVim/LazyVim).

## Quick start

The scripts in `scripts/` do the whole setup: install every dependency, install
the Nerd Font, point the terminal at it, and pre-install the plugins. They are
safe to re-run -- every step checks before it acts.

### Windows (winget)

```powershell
git clone https://github.com/hhuang91/VimCode.git $env:LOCALAPPDATA\nvim
powershell -ExecutionPolicy Bypass -File $env:LOCALAPPDATA\nvim\scripts\install-windows.ps1
```

### Linux (apt / dnf / pacman)

```bash
git clone https://github.com/hhuang91/VimCode.git ~/.config/nvim
bash ~/.config/nvim/scripts/install-linux.sh
```

### MacOS (Homebrew)

```bash
git clone https://github.com/hhuang91/VimCode.git ~/.config/nvim
bash ~/.config/nvim/scripts/install-macos.sh
```

Then open a new terminal and run `nvim`.

### What the scripts do

1. Install the packages listed under [Additional Package](#additional-package)
   (winget on Windows, apt/dnf/pacman/zypper on Linux, Homebrew on MacOS)
2. Install `ty` and `ruff` with `uv`
3. Download the [ComicShannsMono](https://github.com/ryanoasis/nerd-fonts) Nerd
   Font and install it for the current user (no admin needed)
4. Set the terminal font face -- Windows Terminal on Windows, GNOME Terminal on
   Linux, Terminal.app on MacOS. Any other terminal prints instructions instead.
5. Run a headless `Lazy! install` + `Lazy! restore`, install `debugpy` through
   Mason, and check the `markdown-preview` binary -- the two items under
   [Troubleshoot](#troubleshoot)

Plugins are pinned to `lazy-lock.json` rather than updated, so a fresh machine
gets exactly the versions in this repo.

Every headless Neovim step runs under a wall-clock limit (20 minutes by
default). Without one a plugin build that waits on something interactive hangs
the whole setup with nothing on screen to explain why -- which is exactly what
`markdown-preview` does: its build opens a terminal buffer to run `install.cmd`,
and under `--headless` there is no UI to drive it. The scripts therefore check
for its prebuilt binary rather than trying to build it, and tell you the one
command to run if it is missing.

### Useful flags

Run with `--dry-run` (`-DryRun` on Windows) first to see what would happen
without changing anything.

| Windows | Linux / MacOS | Effect |
| --- | --- | --- |
| `-DryRun` | `--dry-run` | print the plan, change nothing |
| `-SkipPackages` | `--skip-packages` | leave package installs alone |
| `-SkipFont` | `--skip-font` | do not install the font |
| `-SkipTerminalFont` | `--skip-terminal-font` | install the font but do not touch the terminal config |
| `-SkipPluginSync` | `--skip-plugin-sync` | do not pre-install plugins |
| `-NerdFont JetBrainsMono` | `--font JetBrainsMono` | use a different Nerd Font release |
| `-FontFace '<family>'` | `--font-face '<family>'` | family name written into the terminal config |
| `-StepTimeoutMinutes 20` | `--step-timeout 20` | wall-clock limit per headless Neovim step |
| `-VerifyLock` | `--verify-lock` | only check plugin commits against `lazy-lock.json` |

Three notes on what the scripts touch:

- On Windows, the Windows Terminal `settings.json` is rewritten by
  `ConvertTo-Json`, which drops comments and reformatting. A timestamped
  `.vimcode-backup-*` copy is written next to it first.
- On Linux, `~/.local/bin` is appended to `~/.bashrc` / `~/.zshrc` if it is not
  already on `PATH`. Pass `--no-path-edit` to skip that.
- `lazy-lock.json` is tracked, and every lazy.nvim manage command rewrites it
  through `Lock.update()` -- even a run that matched no plugins. The bootstrap
  takes a byte copy first and puts it back, reporting `restored` in the summary
  when lazy tried to change it. `:LazyLockVerify` names the plugins that
  disagree.

Fonts already installed are left alone. Windows loads registered per-user fonts
at logon and keeps the files open, so an installed `.otf` cannot be overwritten
-- and does not need to be. The script compares hashes and skips what already
matches, which is why re-running it is safe. (Logging out does not release
those handles; the fonts are simply loaded again at the next logon.)

### Plugin versions

Every plugin is pinned to the commit in `lazy-lock.json`, including lazy.nvim
itself -- `lua/config/lazy.lua` reads its sha out of the lockfile and checks the
bootstrap clone out to it instead of tracking the `stable` branch.

A plain first `nvim` on a fresh clone already installs at the pinned commits:
lazy.nvim's startup installer passes `lockfile = true`, so there is no need to
wipe `nvim-data` and run `:Lazy restore` by hand. The bootstrap adds two things
on top -- a `restore` pass in its own process, which repairs a machine whose
plugins drifted earlier, and the snapshot guard described above.

The two passes run as separate `nvim` invocations on purpose. `Lock.update()`
mutates lazy.nvim's cached in-memory lockfile as well as the file on disk, so an
`install` and a `restore` in the same process make `restore` restore to whatever
`install` just recorded -- it can never pull a drifted plugin back to its pin.

To audit a machine without installing anything:

```powershell
.\scripts\install-windows.ps1 -VerifyLock     # Windows
./scripts/install-linux.sh --verify-lock      # Linux / MacOS
```

or `:LazyLockVerify` inside nvim. Both report four states: `drifted` (installed
at another commit), `missing` (in the spec, not installed), `unlocked`
(installed with no lockfile entry) and `orphaned` (lockfile entry for a plugin
the config no longer references). The script form exits non-zero when anything
differs.

To move the pins deliberately: `:Lazy update`, then commit `lazy-lock.json`.
The update checker is off, so nothing bumps a version behind your back.

To bring another machine up to date with this repo, use `:ConfigPull` rather
than anything in `:Lazy` -- lazy.nvim manages the plugins, not this config, and
its Sync/Update move plugins past their pins. `:ConfigPull` runs
`git pull --ff-only` in the config directory and lists the new commits; then
restart Neovim and run `:Lazy restore`. If an earlier Sync or Update left
`lazy-lock.json` modified, the pull is refused or the restore would use those
versions; `:ConfigPull!` discards local changes to that one file first.

### Local AI completion

Inline suggestions come from
[llama.vim](https://github.com/ggml-org/llama.vim) talking to a
[llama.cpp](https://github.com/ggml-org/llama.cpp) server: a model you run
yourself, with no subscription and no quota.

Neovim is only the client. When it starts, it asks the server at
`NVIM_LLAMA_URL` (default `http://127.0.0.1:8012`) whether it is up and turns
suggestions on if it answers. If nothing answers, suggestions stay off and that
is all: Neovim does not start a server, download a model or use any memory
unless you ask it to. The install scripts do not set any of this up.

Where the server comes from is up to you:

- __Start it yourself__, with whatever model and flags you like. Neovim picks
  it up at its next start, or right away with `:LlamaConnect`.

  ```sh
  llama-server --fim-qwen-7b-default     # serves on 127.0.0.1:8012
  ```

- __`:LlamaServerStart`__ launches a local server in the background and
  connects to it, for when you want suggestions now and none is running. If
  the model has not been downloaded yet, it asks first: type `yes` to download.
- __`NVIM_LLAMA_AUTOSTART=1`__ does the same at every start, on machines where
  you want it to just be there. It never downloads: until the model is on
  disk, it says so and leaves the download to `:LlamaServerStart`.
- __Another machine__: point `NVIM_LLAMA_URL` at it, e.g.
  `http://gpu-box:8012`. The server has to listen on an address this machine
  can reach (`--host`), and the code around your cursor is sent to it, so keep
  it on a network you trust. `--api-key` on the server plus
  `NVIM_LLAMA_API_KEY` here adds a token.
- __Switching mid-session__: `:LlamaConnect http://gpu-box:8012` moves to
  another server without restarting Neovim. Suggestions stay off until it
  answers, the old server is left alone, and `:LlamaServerStart`/`Stop` act on
  the new address for the rest of the session. Both commands also re-read the
  `NVIM_LLAMA_*` variables, so `:let $NVIM_LLAMA_API_KEY = '…'` followed by
  `:LlamaConnect` works too.

llama.cpp is only needed on the machine that runs the server:

```powershell
winget install llama.cpp      # Windows
brew install llama.cpp        # MacOS / Linux
```

A server launched by Neovim runs Qwen2.5-Coder 7B: an ~8 GB download the first
time, which happens only after you say yes, then about 9 GB of GPU memory while
the model is loaded. A launch starts llama-server with `--offline`, so it only
uses model files already on disk; the download question appears when that
fails, and typing `yes` launches it again without `--offline`. A llama-server
too old for `--offline` gets the question before every launch, since there is
no telling whether it would download. It keeps running
after Neovim exits, so every Neovim on the machine shares one copy and
reopening the editor costs nothing. It unloads the model after 30 idle minutes
(the next suggestion then takes about 15 seconds while it reloads), and
`:LlamaServerStop` stops it outright.

| Key | Action |
| --- | --- |
| `<Tab>` | accept the whole suggestion (the completion menu wins if it is open) |
| `<M-l>` | accept the current line |
| `<M-w>` | accept the next word |
| `<M-\>` | ask for a suggestion now |

| Command | Action |
| --- | --- |
| `:LlamaConnect [url]` | turn suggestions on if the server answers; never starts one. A URL switches to that server for this session |
| `:LlamaServerStart [url]` | launch a local server unless one answers already, then connect; asks before downloading a model |
| `:LlamaServerStop` | turn suggestions off and stop the llama-server on the configured port |
| `:LlamaToggle` | suggestions off and on for this session, without checking the server |

Everything is set through environment variables, because all of it is per
machine and this repo is shared between machines
(`setx NVIM_LLAMA_AUTOSTART 1` on Windows, an `export` in your shell profile
elsewhere):

| Variable | Default | Meaning |
| --- | --- | --- |
| `NVIM_LLAMA_URL` | `http://127.0.0.1:8012` | where the server is |
| `NVIM_LLAMA_API_KEY` | unset | token for a server started with `--api-key` |
| `NVIM_LLAMA_AUTOSTART` | off | `1` launches a local server at startup when none answers |
| `NVIM_LLAMA_SERVER_ARGS` | `--fim-qwen-7b-default` | model arguments for a server Neovim launches |

For a launched server, pick the model to fit the GPU: `--fim-qwen-3b-default`
below 16 GB of VRAM, `--fim-qwen-1.5b-default` below 8 GB. With more than one
GPU (e.g. an eGPU next to an integrated one), llama.cpp's own
`LLAMA_ARG_DEVICE` selects which; `llama-server --list-devices` lists them. The
server logs to `llama-server-<port>.log` in `:echo stdpath('state')`.

----

The rest of this README is the manual version of the same steps, for reference
or when a script step fails.

## Nerdfont

Download load [Nerdfont](https://www.nerdfonts.com/) and install

Recommended: [ComicShannsMono](https://github.com/ryanoasis/nerd-fonts/releases/download/v3.5.1/ComicShannsMono.zip) (_Who doesn't like comic sans?_)

Then make sure to enable the font in terminals

**for windows** right click title bar on powershell --> settings --> on sidebar, scroll down to `Profiles` section and click `Windows Powershell` --> on the right, scroll down to `additional settings` section and click appearance --> in `Text` section, select Nerdfont in `Font face`

**for MacOS** Enter settings for terminal --> Profile --> Font

**for Linux** there is no installer to double-click. Unzip the font files into
your user font folder and rebuild the font cache (needs `unzip` and
`fontconfig`):

```bash
mkdir -p ~/.local/share/fonts/ComicShannsMono
curl -fsSL -o /tmp/ComicShannsMono.zip https://github.com/ryanoasis/nerd-fonts/releases/download/v3.5.1/ComicShannsMono.zip
unzip -o /tmp/ComicShannsMono.zip '*.otf' -d ~/.local/share/fonts/ComicShannsMono
fc-cache -f ~/.local/share/fonts
fc-list | grep "ComicShannsMono Nerd Font Mono"   # should list the font
```

Then set the font in the terminal:

- GNOME Terminal: menu --> Preferences --> pick your profile --> `Text` tab -->
  tick `Custom font` and select the font
- Ptyxis:

  ```bash
  gsettings set org.gnome.Ptyxis use-system-font false
  gsettings set org.gnome.Ptyxis font-name 'ComicShannsMono Nerd Font Mono 12'
  ```

- kitty: `font_family ComicShannsMono Nerd Font Mono`
- alacritty: `font.normal.family = "ComicShannsMono Nerd Font Mono"`
- wezterm: `config.font = wezterm.font("ComicShannsMono Nerd Font Mono")`
- ghostty: `font-family = ComicShannsMono Nerd Font Mono`

Over SSH, the font is drawn by the terminal on the machine you are sitting at,
so install it there (the Windows/MacOS steps above), not on the remote Linux box.

The family to pick is `ComicShannsMono Nerd Font Mono`. The zip also contains
`ComicShannsMono Nerd Font` (double-width icons) and
`ComicShannsMono Nerd Font Propo` (proportional), which are not what you want in
a terminal.

## Additional Package

Note that these additional packages should be installed FIRST, before starting nvim to make sure eveything compiles on first try.

NeoVim itself must be `0.11.2` or newer (LazyVim's floor). This matters on
Linux, where the distro package is usually older -- `install-linux.sh` installs
the official release tarball into `~/.local` instead.

Python debugging needs a real `python` on `PATH`, because Mason shells out to it
to build `debugpy`. On Windows the 0-byte Microsoft Store alias in `WindowsApps`
does not count -- Mason reports `Unable to find python3 installation in PATH`
even though `where python` finds something. `uv python install --default` gives
you a real one.

### Windows

#### Powershell 7.X

Newer version of the powershell. Should be more reliable than default legacy version
Note that the `wix` flag is very important -- otherwise, winget will install powershell to AppData folder, which can cause permission issues

`winget install --id Microsoft.PowerShell --source winget --installer-type wix`

#### NeoVim

`winget install -e --id Neovim.Neovim`

#### Git

Needed by `lazy.nvim` to fetch plugins

`winget install -e --id Git.Git`

#### fd-find

`winget install -e --id sharkdp.fd`

#### node.js

~~For support Lsp Mason installing Pyright~~
NOT for lsp anymore (switched to ty), but for markdownpreview

`winget install OpenJS.NodeJS`

#### uv

Provides `ty` and `ruff` below

`winget install -e --id astral-sh.uv`

#### ty

For fast LSP

`uv tool install ty@latest`

#### Ruff

`uv tool install ruff@latest`

or

Start `nvim` from an activated python environment

#### RipGrep

`winget install BurntSushi.ripgrep.GNU`

#### C compiler to power treesitter

`winget install --id=BrechtSanders.WinLibs.POSIX.UCRT -e`

#### LazyGit

`winget install -e --id=JesseDuffield.lazygit`

----

### Linux

#### C compiler

~~Zig (lightweight)~~ (Does not work out of the box)

~~`sudo apt install zig`~~

Build essentials

`sudo apt install build-essential`

#### NeoVim (from tarball)

The apt package is older than 0.11.2, so install the official build:

```bash
mkdir -p ~/.local/share/nvim-release ~/.local/bin
curl -fsSL https://github.com/neovim/neovim/releases/download/stable/nvim-linux-x86_64.tar.gz \
  | tar -xz -C ~/.local/share/nvim-release --strip-components=1
ln -sf ~/.local/share/nvim-release/bin/nvim ~/.local/bin/nvim
```

#### uv (installer script)

`curl -LsSf https://astral.sh/uv/install.sh | sh`

#### ty

(Same as windows)

`uv tool install ty@latest`

#### LazyGit

`sudo apt install lazygit`

Only packaged on recent Debian/Ubuntu. Otherwise grab the binary from the
[releases page](https://github.com/jesseduffield/lazygit/releases) and drop it
in `~/.local/bin`.

#### Node.js

`curl -o- https://raw.githubusercontent.com/nvm-sh/nvm/v0.40.1/install.sh | bash`

`source ~/.bashrc`

`nvm install --lts`

#### RipGrep

`sudo apt install ripgrep`

#### fd-find

`sudo apt install fd-find`

Debian and Ubuntu install the binary as `fdfind`; snacks.nvim looks for `fd`, so
link it:

`ln -sf "$(command -v fdfind)" ~/.local/bin/fd`

----

### MacOS

Same tool list as Linux. Homebrew replaces apt, and the Xcode Command Line Tools
replace `build-essential`.

#### C compiler (Xcode CLT)

`xcode-select --install`

#### Everything else

`brew install git neovim ripgrep fd lazygit node uv`

Homebrew's `neovim` formula is current, so no tarball dance is needed here, and
`node` from brew is fine in place of nvm.

#### ty and Ruff

(Same as windows)

`uv tool install ty@latest`

`uv tool install ruff@latest`

#### Nerdfont (cask)

`brew install --cask font-comic-shanns-mono-nerd-font`

----

#### Troubleshoot

**Markdown Preview**:
Sometimes, `markdownpreview` does not work properly -- `<leader>cp` results in nothing happening. This is likely due to failed installation of markdown preview. A quick fix is to go to `C:\Users\Heyuan\AppData\Local\nvim-data\lazy\markdown-preview.nvim\app`, open a terminal, and run `install.cmd`

**Python debugging**:
If you see message like 'Executable `debugpy-adapter` not found, fix the adapter definition for `python` (ENOENT: no such file or directory)'. It usually means that debugpy is not installed in Mason. Run this command in LazyVim: `:MasonInstall debugpy`
