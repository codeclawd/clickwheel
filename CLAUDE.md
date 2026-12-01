@AGENTS.md

## Claude Code

- Run `scripts/test.sh` before you say a change to `app/` works. It needs no phone.
- A change isn't verified on the phone until `scripts/install_app.sh` has run and you've looked at the screen. Say which of the two you did.
- Ask before running anything that writes to the phone (`apply.sh`, `revert.sh`, `install_app.sh`, raw `ssh`/`scp`). Respring and app restarts interrupt whatever the owner is listening to.
