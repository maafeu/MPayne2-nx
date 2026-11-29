# Building MPayne2-nx for your Switch

This guide makes the port, `MPayne2-nx.nro`, from **your own copy** of Max Payne 2 for the original Xbox, and lays
out the folder to copy to your SD card. One script does the work: you install three free tools once, drop your disc
image on `build_nro.bat`, and wait: about 5 minutes on a 16-core PC, longer on one with fewer cores.

## Why isn't the NRO posted here?

**The NRO is the game.** The port works by translating Max Payne 2's own Xbox program into code the Switch runs, so
every NRO contains the game's code, which belongs to its publishers. Posting it would be handing out copies of the
game: that is copyright infringement, and it would get this whole repository taken down. So this repository holds
only the tools, with none of the game in them, and you make the NRO from the disc you own.

## What you need

- A Windows 10 or 11 PC (64-bit) with 16 GB of memory (8 GB works, more slowly) and about 8 GB of free disk space.
- **Your own Max Payne 2: The Fall of Max Payne for the original Xbox, the US release (NTSC-U, `TT-012`)**, as an
  `.iso` disc image or as a folder of the disc's files. The script checks that it is this version: the port is
  built for its exact code, and other releases (PAL, other languages) do not work.
- A Switch running Atmosphère with hbmenu, about 2 GB free on its SD card, and any installed game (hbmenu is
  started by holding R on one).

## Step 1: install the tools (once)

1. **Visual Studio 2022 Build Tools** (free, Microsoft:
   [visualstudio.microsoft.com/visual-cpp-build-tools](https://visualstudio.microsoft.com/visual-cpp-build-tools/)).
   In its installer, tick the workload **Desktop development with C++**, then on the **Individual components** tab
   tick **C++ Clang tools for Windows**, and install. (Visual Studio Community 2022 with the same two works too.)
2. **devkitPro**, the Switch homebrew toolchain
   ([devkitpro.org/wiki/Getting_Started](https://devkitpro.org/wiki/Getting_Started)): run its Windows installer,
   tick **Switch Development**, and keep its folder `C:\devkitPro`. Then open **MSYS2** from the devkitPro folder in
   the Start menu and run:

   ```
   pacman -S --needed switch-dev deko3d cmake make
   ```

   Press Enter to accept, and Y to install. `deko3d` is the Switch graphics library the port draws with.
3. **Python 3** ([python.org/downloads](https://www.python.org/downloads/)). In its installer, tick **Add
   python.exe to PATH**.

## Step 2: get the source

Either clone it:

```
git clone https://github.com/maafeu/MPayne2-nx C:\MPayne2-nx
```

or, on the GitHub page, click **Code > Download ZIP** and extract it to `C:\MPayne2-nx`.

Any folder works as long as its path has no accented letters (`C:\Users\Name\Desktop\MPayne2-nx` is fine; a path
through `Área de Trabalho` is not).

## Step 3: build

Drag your `.iso` (or your disc's folder) onto **`build_nro.bat`** in that folder. Or run it from a terminal with the
disc's path:

```
C:\MPayne2-nx\build_nro.bat "D:\Games\Max Payne 2.iso"
```

The window goes through five steps:

1. **Checking the tools.** Anything missing is listed with what to install; install it and run again.
2. **Reading your disc.** It extracts the disc's files (about 1.7 GB) and checks that `default.xbe`, the game's
   program, is the supported version.
3. **Recompiling.** The Xbox program is translated to C++ (a minute or two).
4. **Building the NRO.** devkitPro compiles that C++ and the port for the Switch. This is the long part: about
   4 minutes on a 16-core PC with 32 GB, roughly 10 to 30 on a 4- to 8-core PC with 16 GB.
5. **Laying out the SD card folder.**

When it says **Done**, the folder `sd\switch\MPayne2-nx` beside the script holds:

```
MPayne2-nx.nro      the port
MPayne2-nx.toml     its settings (the shipped ones)
game\               your disc's files
```

## Step 4: copy it to the SD card

Copy the `sd\switch` folder to the **root** of your SD card. It merges with the `switch` folder already there, so the
card ends up with `switch/MPayne2-nx/MPayne2-nx.nro`.

Already have the port on the card? Copy only the new `MPayne2-nx.nro` over the old one: your settings
(`MPayne2-nx.toml`) and your saves (the `hdd` folder) stay as they are.

## Step 5: play

On the Switch, **hold R while starting any installed game**: hbmenu opens in its place. Pick **MPayne2-nx**.

Start it this way, not from the Album: from the Album, homebrew gets too little memory for the game.

The settings that hold 60 fps everywhere, the port's options panel (Minus + R3) and an optional Horizon-OC profile
are in [package/TESTING.md](package/TESTING.md).

## Updating to a new release

Get the new source (`git pull` in the folder, or download the ZIP again), run `build_nro.bat` again with the same
disc, and copy the new `MPayne2-nx.nro` to the card. A rerun keeps the extracted disc and compiles only what
changed.

## Options

Options go after the disc: `build_nro.bat "D:\Games\Max Payne 2.iso" -Jobs 4`

| Option | What it does |
| --- | --- |
| `-Jobs N` | How many files are compiled at a time. By default about one per 2.5 GB of memory. Lower it if the build runs out of memory. |
| `-Out D:\folder` | Where to lay out the SD card folder (by default `sd` beside the script). |
| `-NoGameFiles` | Leave out the disc's files: only the NRO and its settings (for a card that already has `game\`). |
| `-DevkitPro D:\devkitPro` | devkitPro is installed somewhere other than `C:\devkitPro`. |

## Troubleshooting

- **"Missing: …"**: install what it names (step 1) and run again. For devkitPro packages, the `pacman` line above
  installs them all.
- **"this default.xbe is not the version the port supports"**: the port works only with the US Xbox disc
  (`TT-012`); other releases differ in their code.
- **"this folder's path has an accented or special character"**: move the folder to a plain path such as
  `C:\MPayne2-nx`.
- **The build stops with "Killed", "out of memory", or no message**: run again with `-Jobs 2`. It continues where
  it stopped.
- **"the build failed"**: the end of `build\build_nro.log` says why. Running again continues where it stopped.
- **Windows asks whether to run the script, or says running scripts is disabled**: `build_nro.bat` runs the script
  for this one time with PowerShell's `-ExecutionPolicy Bypass`; it changes no setting on your PC. You can also run
  `powershell -ExecutionPolicy Bypass -File build_nro.ps1 "<your disc>"` yourself.
- **On the Switch it closes at once, or says it is out of memory**: start it by holding R on a game, not from the
  Album.
- **It crashes in the game**: see "Reporting a crash" in the [README](README.md).

## What the script does, step by step

For anyone who would rather run each step by hand (in the source folder):

1. Extract the disc: `python tools\extract_xiso.py "<your disc>.iso" <folder>` (or use your disc's folder).
2. Copy that folder's `default.xbe` to `exemplos\mp2\assets\default.xbe`. Its SHA-256 must be the one in
   `installer\release\manifest.json` (`exe_sha256`).
3. Recompile it: `powershell -ExecutionPolicy Bypass -File ferramentas\recompilar.ps1 exemplos\mp2`. This writes the
   C++ to `exemplos\mp2\generated\`.
4. Build the NRO in devkitPro's MSYS2, from the source folder (`cd /c/MPayne2-nx`):

   ```
   PYTHON_EXECUTABLE=/c/path/to/python.exe CMAKE_EXTRA=-DPORT_RENDERER=dk JOBS=6 BUILD_DIR=build/mp2-dk ./ferramentas/build_switch.sh exemplos/mp2
   ```

   The NRO is `build\mp2-dk\MPayne2-nx.nro`.
5. On the SD card, make `switch/MPayne2-nx/` with the NRO, `package\MPayne2-nx.toml`, and the disc's files in
   `game/`. The [web installer](https://maafeu.github.io/MPayne2-nx/) can also do this step in your browser from
   your NRO and your disc.

The NRO you build holds the game's code: it is for your own console. **Never share it.**
