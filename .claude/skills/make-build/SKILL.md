---
name: make-build
description: Has GitHub build this game and downloads the zips into builds/. Use when the user says "make a build", "build the game", "I need a Windows build" or similar. Not for builds they want made on this computer (that is `kit export`).
---

<!-- Installed by GodotKit; updating the kit replaces it. -->

GitHub builds what is pushed: uncommitted or unpushed work isn't in the build.

1. From the repository's root run this in the background (it takes minutes), with the platforms the user named, or none for all:

   ```bash
   addons/kit/pipeline/kit build [windows] [macos] [linux] [web]
   ```

   On Windows it is `kit.cmd`.
2. It soon prints the build's address: give it to the user. It ends with the paths of the zips.
3. Tell the user the version (it is in the file names), and that uncommitted changes aren't in it if it said so.

When it stops:
- **The branch differs from GitHub's:** ask before pushing. Never commit or push for a build unasked.
- **gh missing, not signed in, or no secret SENTRY_DSN:** the user does what the message says. Never print or type the address.
- **The build failed:** read `gh run view <id> --log-failed`, report the cause, and ask before changing the game.
