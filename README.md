# FoxPro in the browser

Runs FoxPro applications in a Docker container and shows them in a web browser.
Nothing needs to be installed on the computer you view them from.

| App built with | Runs in | Runtime |
|---|---|---|
| Visual FoxPro 5 – 9 | Wine | included |
| FoxPro 2.x for Windows (16-bit) | Wine | ship it with the app (`FOXW*.ESL`) |
| FoxPro 2.x for DOS | DOSBox-X | ship it with the app (`FOXD*.ESL`, `FOXDX*.ESL`) |

The right one is chosen from the program file itself.

## Start

1. Copy your complete app folder (EXE, DBFs, DLLs, ...) into `apps/`. Use a copy, not your only original.
2. Run `docker compose up -d --build`. The first build downloads a lot and creates an image of about 2.3 GB.
3. Open <http://localhost:8080>.

If the build fails with `wineserver: socket: Function not implemented`, you have Docker
Engine 29.4.2, which [broke 32-bit programs](https://github.com/moby/moby/releases/tag/docker-v29.4.3).
Update to 29.4.3 or newer.

A single program starts immediately; with several you get a list to choose from.
Closing the browser tab does **not** close the app, so you can reconnect later.

> **Quit the app from its own menu before stopping the container.** FoxPro keeps
> changes in memory, and many apps refuse to close when asked from outside.
> `docker compose down` then has to kill them, which can lose data.

## Settings

Put these into a `.env` file next to `compose.yaml`:

| Variable | Default | Meaning |
|---|---|---|
| `APP_DIR` | `./apps` | Folder with your app(s) |
| `APP` | – | Program to start, relative to that folder, e.g. `erp/main.exe` |
| `APP_ARGS` | – | Command-line arguments for the program |
| `PRINT_DIR` | `./prints` | Folder where printed pages arrive as PDF |
| `PASSWORD` | – | Password for the browser; VNC only uses the first 8 characters |
| `PORT` | `8080` | Port on this computer |
| `FOX_LANG` | `C.UTF-8` | Language, date format and code page, e.g. `de_DE.UTF-8` |
| `PUID`, `PGID` | `1000` | Owner of the app and print folders (`id -u`, `id -g`) |
| `RESOLUTION` | `1280x800` | Initial screen size; it then follows the browser window |

**Paths:** the app folder is drive `F:`. If the app expects data on another drive,
mount it as `/drives/<letter>`. If it expects `C:\MYAPP`, mount the folder at
`/wine/drive_c/MYAPP` (Windows apps) or `/drives/c/MYAPP` (DOS apps). Anything else
the app writes to `C:` is lost when the container is recreated.

**ActiveX:** `.ocx` files in the app folder are registered at startup.

**DOS:** put a `dosbox.conf` next to the program to override
[the defaults](rootfs/etc/foxpro/dosbox-x.conf). If the app needs preparation, write
a `.bat` file and set `APP` to it.

**Printing:** everything the app prints is saved as a PDF in `prints/` on the Docker host,
not in the browser of whoever is viewing. Windows apps see a default printer named "PDF"
(A4 unless the app chooses otherwise). DOS apps print to `LPT1`, an Epson-compatible
printer; their PDF appears about 15 seconds after the last page.

**`.APP` / `.FXP` files** without an EXE are started with the bundled VFP 7 loader.
For files compiled with VFP 8 or 9, put `VFP8RUN.EXE` / `VFP9RUN.EXE` from your FoxPro
installation next to them.

## Limits

- **One container is one screen.** Everyone who opens the page sees and controls the same session.
- **Don't let several containers use the same data folder.** Wine does not enforce
  exclusive file access between containers, so tables could be damaged.
- There is no sound, and printing only goes to PDF files, not to a real printer.
- Apps that need MS Office, SQL Server drivers, dongles or similar need those added.
- Bold labels can be cut off slightly, because the free Arial substitute is a bit wider.
- Not every app works in Wine. `docker compose logs` shows what was started.

## Tested with

The project was built without a FoxPro installation or a customer app at hand, so coverage
varies:

| Version | Tested with | Result |
|---|---|---|
| Visual FoxPro 9 | Several public programs | Forms, typing, reading and writing files work |
| Visual FoxPro 7 | Own test program (`tests/vfp`) | Tables, reports and printing work; checked by CI |
| FoxPro 2.x for DOS | Two public apps | Both start and show their screens; their data was incomplete |
| Visual FoxPro 6 | One public app, EXE only | Starts, then stops at a missing file or path |
| Visual FoxPro 5 and 8 | – | Runtime is installed, but no app was available |
| FoxPro 2.x for Windows | – | Only a 16-bit Windows program that isn't FoxPro |

Printing was tested with VFP 7 and with plain DOS output to `LPT1`, not with other versions.

If you try your own app, please open an issue and say which FoxPro version it uses and
whether it worked. `tests/smoke.sh` runs the automatic checks against a built image.

## Security

By default only your own computer can connect, without a password. Anyone who can open
the page can use the app and its data. Before making it reachable for others, set
`PASSWORD` **and** put a reverse proxy with HTTPS and a real login in front (it must
forward WebSockets). The VNC password alone is weak and the connection is unencrypted.

## Licensing

The build downloads Microsoft's VFP runtimes from
[VFPX](https://github.com/VFPX/VFPRuntimeInstallers), with pinned checksums. They remain
subject to Microsoft's Visual FoxPro license; check it before you publish a built image.
