# HomeAssistant Kiosk Power Management

Motion-activated kiosk “power manager” for a HomeAssistant dashboard. I have HomeAssistant running on a local server, and wanted to have a kiosk near the entry of my home that would power on when motion was detected, and power off after a period of inactivity.

Using a Raspberry Pi 5 with a PIR motion sensor, and an old monitor I had lying around, I was able to achieve what I was looking for... Here's how it works:

- Waits for the clock to sync (NTP) and for Home Assistant to respond, then launches `chromium` in kiosk mode pointed at your dashboard URL
- Uses a PIR motion sensor on a Raspberry Pi GPIO pin to detect motion
- Turns the HDMI output on/off using `wlr-randr` (Wayland / wlroots)
- Closes Chromium when the screen sleeps and relaunches it on wake, so the dashboard is always fresh
- A watchdog restarts Chromium if it crashes while the screen is on
- Clears Chromium's "didn't shut down correctly" popup after a power loss

## Hardware

### PIR sensor wiring (typical)

Most PIR modules have `VCC`, `GND`, `OUT`.

- **VCC**: 5V or 3.3V depending on your module (check your PIR module’s specs)
- **GND**: Pi GND
- **OUT**: Pi GPIO **17** (physical pin **11**) by default

If your PIR outputs 5V logic, use a level shifter or a PIR module with 3.3V output to avoid damaging the Pi.

### 3D-printed case

`enclosure/` has a parametric OpenSCAD case for the Pi 5 (with an Armor Lite V5 cooler) and an HC-SR501 PIR: about 94 x 90 x 38 mm, lens through the front, USB/Ethernet on the left, power and HDMI out the back, fan grille and a two-color "AyeJez Kiosk" inlay in a push-fit lid. Print `fit_test.stl` first, then `base.stl` and `lid.stl` + `lid_inlay.stl` (load the lid files together as one object, second filament for the inlay). No supports needed. Change sizes at the top of `ha-kiosk-case.scad` and export with `openscad -D 'part="lid"' -o lid.stl ha-kiosk-case.scad`.

## Setup (Raspberry Pi OS 64-bit desktop, Trixie / labwc)

Flash with Raspberry Pi Imager: set the hostname, user, Wi-Fi and SSH key, and leave desktop autologin on.

```bash
sudo apt install chromium python3-dotenv python3-websocket   # gpiozero and wlr-randr ship with Pi OS
git clone https://github.com/AlexJezior/ha-kiosk.git ~/ha-kiosk
cd ~/ha-kiosk && cp .env.example .env       # then edit .env

# Chromium policy: no password-save popup, camera allowed for the HA origin
sudo mkdir -p /etc/chromium/policies/managed
sudo cp chromium-policy.json /etc/chromium/policies/managed/ha-kiosk.json

# Keep the desktop from blanking the screen; the script handles screen power
sudo raspi-config nonint do_blanking 1
```

## Configuration

Settings live in `.env` (see `.env.example`):

| Variable | Default | Purpose |
|----------|---------|---------|
| `PIR_PIN` | `17` | GPIO (BCM) pin for PIR `OUT` |
| `OFF_DELAY` | `60` | Seconds of no motion before the screen turns off |
| `DISPLAY_NAME` | `HDMI-A-1` | Output name from `wlr-randr` |
| `HA_URL` | `https://ha-local.jezior.dev/dashboard-nebula/0?kiosk` | Page Chromium opens |
| `WATCHDOG_INTERVAL` | `300` | Seconds between browser health checks |
| `HA_WAIT_TIMEOUT` | `180` | Max seconds to wait for HA at startup |

`?kiosk` is read by the [kiosk-mode](https://github.com/NemesisRE/kiosk-mode) HACS plugin to hide the header and sidebar. Use an HTTPS (HTTP/2) URL if you can: plain `http://...:8123` is HTTP/1.1 and camera streams use up its connections, so dashboards load slowly.

## Run on boot

Run it as a **user** service, started from labwc's autostart once the Wayland session is up. Pi OS never activates `graphical-session.target`, so a unit that requires it never starts. Don't `enable` the unit.

```bash
mkdir -p ~/.config/systemd/user ~/.config/labwc
cp ha-kiosk.service ~/.config/systemd/user/
systemctl --user daemon-reload
echo "systemctl --user start ha-kiosk.service &" > ~/.config/labwc/autostart
```

The Pi has no RTC battery and boots with a stale saved time until NTP syncs. The script waits for the sync before opening Chromium: started earlier, it sends HA a login that looks expired and lands on the sign-in page.

Then reboot. Useful commands:

```bash
journalctl --user -u ha-kiosk -f        # logs
systemctl --user restart ha-kiosk       # restart kiosk + browser
```

## Logging in without a keyboard

Chromium exposes DevTools on `127.0.0.1:9222`, reachable only from the Pi itself. Over SSH, run:

```bash
python3 ~/ha-kiosk/ha-login.py
```

It prompts for your HA username and password, fills in the login form, ticks "Keep me logged in" and clicks **Log in**. Typing with `wtype` doesn't work, because Chromium on Wayland misreads its keys.

## Running manually

```bash
python3 ha-kiosk.py
```

Stop with `CTRL+C`. On exit, the script calls `turn_on()` so the screen is left on.
