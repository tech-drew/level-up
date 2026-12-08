# Screen sharing (Zoom, web calls, OBS)

Level-Up can share one chosen screen with Zoom, web calls in Firefox (Zoom's web client, Google Meet, Teams, Jitsi) and OBS. When an app asks to share, Level-Up's picker opens:

```text
Share: Pick a screen to share (Esc: cancel)
  Screen 1 (left): eDP-1, 1920x1200
  Screen 2 (right): HDMI-A-1, 2560x1440, Dell Inc. U2723QE
  Window: Quarterly report - LibreOffice Calc
```

Pick the screen with the arrow keys and Enter (or click it). Esc cancels, and the app gets nothing. Screens are numbered from left to right, as they are placed (the settings app in M4 arranges them).

How it works: [desktop.md](desktop.md), "Screen sharing".

## Web calls in Firefox (tested)

1. In the call, choose **Share screen**.
2. Firefox asks **Allow ... to see your screen?** Choose **Allow**.
3. Level-Up's picker opens: pick the screen.
4. To stop, use the call's **Stop sharing**, or the sharing icon in Firefox's address bar.

Tested in the test VM with two screens: a web page sharing the left screen gets exactly that screen (its size and picture).

## Zoom

- **Zoom's web client in Firefox** works as above (sign in at zoom.us, then "Join from your browser"). This is the tested way.
- **Zoom's desktop app** is not part of Level-Up (it is not a Fedora package) and is **not tested yet**. Zoom has had trouble sharing screens on Sway-like desktops; Zoom 7.0.0 (March 2026) says it fixed sharing on Wayland. If you install it:
  - In Zoom: Settings > Share Screen > Advanced, choose the PipeWire or "XDG desktop portal" capture mode if Zoom offers one.
  - Share **Screen**, not "Desktop" or a single app, then pick the screen in Level-Up's picker.
  - If the picker never opens, or others see a black screen, use the web client.

## OBS Studio (tested)

1. In **Sources**, click **+** and choose **Screen Capture (PipeWire)**.
2. Level-Up's picker opens: pick the screen. To pick another one later, choose **Reopen Selector** in the source's properties. OBS may ask again when it starts.

Tested in the test VM: OBS captures the chosen screen of two (its size and picture).

## If sharing does not work

- No picker opens: check that the portals run (each line should say `active`; the portals start when an app first asks):

  ```bash
  systemctl --user is-active graphical-session.target xdg-desktop-portal xdg-desktop-portal-wlr
  ```

  If `graphical-session.target` is `inactive`, log out and in again. Its logs: `journalctl --user -b -u xdg-desktop-portal -u xdg-desktop-portal-wlr`.
- The picker opens but the other side sees black: try sharing again; with the NVIDIA driver, try the open driver once to compare.
- A full-screen call keeps the screen awake; a window that is not full screen does not. Use the eye in Waybar to keep the screen on.
