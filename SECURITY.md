# Security policy

Vantix AC is an anticheat, so a public description of how to get around it helps cheaters before it helps server owners. Please report these things in private.

Puedes escribir el aviso en español.

## What to report in private

- A way to avoid a detection, or to stop the client checks or the heartbeat without the server noticing.
- A way to get banned players back in (ban evasion that the identifiers, hardware tokens, marker and machine fingerprint all miss).
- A way to get another player flagged, kicked or banned who did nothing.
- A panel action that works without the permission or rank it should need, or any way to open the panel without being on the team.
- A server event or export of this resource that a client can abuse.
- Anything that exposes stored data: identifiers, hardware tokens, IPs, screenshots, recordings or Discord webhooks.

## How to report it

Use GitHub's private reporting on this repository: **Security** tab > **Report a vulnerability**, or go straight to
<https://github.com/krrr002/vantix-ac/security/advisories/new>.

Only the maintainer can see what you send there. Please include:

- The Vantix AC version (`vantix status` prints it) and the FXServer artifact number.
- What happens and what you expected to happen.
- The steps to reproduce it on a clean server. For a bypass, describe the technique; do not send the cheat itself or links to it.
- Whether you have seen it used on a live server.

## What to expect

This is a free project maintained in spare time, so there is no guaranteed response time. Reports are read, the fix goes into the next version, and you are credited in the release notes unless you ask not to be. Please give a fix a reasonable chance to ship before talking about the problem in public.

## What is not a vulnerability

Open a normal issue for these:

- False positives. Say which rule went off and which script or situation caused it.
- The limits already listed in the README under "What it covers of a cheat menu, and what it does not": external ESP, streamproof menus, heavily smoothed aimbots, and money exploits in scripts that trust the client.
- Bugs in the panel that do not let anyone do something they should not be able to do.

## Testing

Only test on a server you own or run. Do not test bypasses on other people's servers or against other players.

## Supported versions

Only the latest release gets fixes.
