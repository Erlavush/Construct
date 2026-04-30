# AI Setup Notes

This Godot project is named `Construct`.

## Godot Executables

Use these local Godot 4.6.1 executables when checking, opening, or running the project:

```powershell
Z:\Godot_v4.6.1-stable_win64.exe\Godot_v4.6.1-stable_win64.exe
Z:\Godot_v4.6.1-stable_win64.exe\Godot_v4.6.1-stable_win64_console.exe
```

Prefer the console executable for automated checks because it prints errors and warnings to the terminal.
Quick startup validation:

```powershell
& 'Z:\Godot_v4.6.1-stable_win64.exe\Godot_v4.6.1-stable_win64_console.exe' --headless --path 'Z:\abcd\construct' --quit
```

Short smoke test:

```powershell
& 'Z:\Godot_v4.6.1-stable_win64.exe\Godot_v4.6.1-stable_win64_console.exe' --headless --path 'Z:\abcd\construct' --quit-after 2
```

Open the editor with:

```powershell
& 'Z:\Godot_v4.6.1-stable_win64.exe\Godot_v4.6.1-stable_win64.exe' --path 'Z:\abcd\construct'
```

## Project Notes

- Keep temporary third-party placeholder assets out of public builds and repositories unless their license explicitly permits redistribution.
- If using Create mod assets privately during early testing, store them in a clearly separated local-only directory and replace them before sharing the project publicly.
