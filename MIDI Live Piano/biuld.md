# Build Instructions

## Overview

The included `midi_bridge.exe` is a compiled executable generated from the provided Python source code, `midi_bridge.py`.

The complete source code is included with this mod. The executable is provided for convenience so users do not need to install Python or manually install dependencies.

## Requirements

- Python 3.x
- PyInstaller
- mido
- python-rtmidi

## Install Dependencies

Install the required Python packages:

```
pip install mido python-rtmidi pyinstaller
```

## Build

Run the following command in the directory containing `midi_bridge.py`:

```
pyinstaller --onefile --console --hidden-import=mido.backends.rtmidi --collect-all=mido --collect-all=rtmidi --name midi_bridge midi_bridge.py
```

The compiled executable will be generated in the `dist` directory:

```
dist/midi_bridge.exe
```

## Source Code

- `midi_bridge.py` — Complete Python source code used to build the executable.
- `hooks/midi_live.lua` — Lua source code for the PAYDAY 2 mod.

The executable is distributed alongside its corresponding source code for transparency and review.