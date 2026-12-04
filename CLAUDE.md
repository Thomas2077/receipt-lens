# Project instructions

## File changes

- Create files with the built-in Write tool and change existing files with the built-in Edit tool.
- Do not create or modify file contents with shell commands or scripts, including `python`, `sed`,
  `awk`, `perl`, `echo` or `printf` redirection, heredocs and `tee`. This applies to every file,
  however small the change or however many places it touches.
- The shell is still fine for creating folders, moving or deleting files, and running builds, tests
  and generators (for example Maven, Xcode tools or the Spec Kit scripts in `.specify/scripts/`).
- If the built-in tools cannot make a change, say so and ask before using a script.
