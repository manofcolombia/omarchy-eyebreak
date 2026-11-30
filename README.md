# Look Away

Stretchly-style break reminders for the Omarchy shell: an eye-strain and
20-20-20 break timer that makes you look away from the screen. Every few
minutes all monitors go dark with a break idea (or a fortune) and a countdown,
with longer stretch breaks in between, then you go back to work.

![Warning before a break](screenshots/toast.png)

| Status | Settings | Stats |
|---|---|---|
| ![Status](screenshots/status.png) | ![Settings](screenshots/settings.png) | ![Stats](screenshots/stats.png) |

## Install

```bash
omarchy plugin add https://github.com/manofcolombia/omarchy-look-away.git --enable
```

Omarchy asks which bar section to use; it defaults to the right. Move it later
with `omarchy bar move io.github.manofcolombia.look-away --section <section>`, or by dragging it on the bar.

## Update

```bash
omarchy plugin update io.github.manofcolombia.look-away
```

## Remove

```bash
omarchy plugin remove io.github.manofcolombia.look-away
```

This takes the widget off the bar (with its settings) and deletes the plugin
folder. Your break stats and pause state are kept in a separate folder; delete
them too with:

```bash
rm -rf ~/.local/state/io.github.manofcolombia.look-away
```

## Dependencies

Required (a standard Omarchy install already has all of these):

| Dependency | Package | Used for |
|---|---|---|
| Omarchy shell (Quickshell) | `omarchy`, `quickshell` | Runs the plugin |
| `sh` | `bash` | Creating the stats folder, checking for `fortune` |
| `pw-play` | `pipewire-audio` | End-of-break chime (Settings > Chime) |
| `complete.oga` sound | `sound-theme-freedesktop` | The chime itself |

`pipewire-audio` and `sound-theme-freedesktop` come with Omarchy's audio
stack rather than directly with `omarchy`. If either is missing, breaks work
as normal and only the chime is silent.

Optional:

| Dependency | Package | Used for |
|---|---|---|
| `fortune` | `fortune-mod` (Arch `extra`) | Fortunes as break ideas. Install with `sudo pacman -S fortune-mod`, or the button in Settings > Break ideas, which opens a terminal running that command so pacman can ask you to confirm |
| `node` | `nodejs` | Running the tests only |

## What it changes on your system

- **`~/.config/omarchy/shell.json`**: only this widget's own entry, and only
  when you change a setting or press Restore defaults in the panel. Just the
  setting you changed is written (a value equal to its default is removed);
  everything else in the entry and the file is left as you wrote it.
- **`~/.local/state/io.github.manofcolombia.look-away/data.json`**: pause state and 30 days of
  break stats.
- It reads `~/.local/state/omarchy/notifications/quiet.json` to know when Do
  Not Disturb is on.

Nothing else on your system is written. The plugin makes no network requests.

## Using it

Bar icon: **left-click** opens the panel, **right-click** pauses/resumes,
**middle-click** starts a break now. The label shows time to the next break;
the icon turns the alert colour while the pre-break warning is up.

The panel has three tabs:

- **Status**: what's next, countdown, start a mini or long break now, skip the
  next break, reset the cycle, and pause (30 min, 1/2/5 hours, until morning,
  indefinitely).
- **Settings**: every option below. Changes save immediately.
- **Stats**: today's taken/skipped/postponed/natural breaks, rest time, share
  of breaks taken, clean-day streak, and a 7-day chart.

## Settings

Edited from the panel, or by hand on this widget's entry in
`~/.config/omarchy/shell.json` (only values that differ from the defaults are
written):

| Key | Default | Meaning |
|---|---|---|
| `miniEnabled` | `true` | Mini breaks on |
| `miniInterval` | `10` | Minutes between breaks |
| `miniDuration` | `20` | Mini break length, seconds |
| `miniNotify` | `10` | Warning before a mini break, seconds (0 = none) |
| `miniPostpone` | `2` | Postpone a mini break by, minutes |
| `longEnabled` | `true` | Long breaks on |
| `longAfter` | `2` | Mini breaks before each long break |
| `longDuration` | `5` | Long break length, minutes |
| `longNotify` | `30` | Warning before a long break, seconds (0 = none) |
| `longPostpone` | `5` | Postpone a long break by, minutes |
| `postponeLimit` | `1` | Postpones allowed per break |
| `strict` | `false` | No skip or postpone |
| `naturalBreaks` | `true` | Being idle counts as a break and restarts the cycle |
| `naturalIdle` | `5` | Idle minutes for a natural break |
| `respectDnd` | `true` | Hold the countdown while Omarchy's Do Not Disturb is on |
| `sounds` | `true` | Chime when a break ends |
| `morningHour` | `7` | Hour "pause until morning" resumes |
| `ideas` | `true` | Show a break idea |
| `fortune` | `true` | Use `fortune` for ideas when it's installed |
| `showCountdown` | `true` | Countdown label beside the bar icon |

Example: `{ "id": "io.github.manofcolombia.look-away", "miniInterval": 20, "strict": true }`

## Fortune

With `fortune-mod` installed (`sudo pacman -S fortune-mod`, or the button in
Settings > Break ideas), break ideas come from `fortune -s`. The Settings tab
says whether it's installed and being used.

## Tests

`node tests/schedule.test.js` covers the scheduling, settings, and stats logic.

## Acknowledgements

Inspired by [Stretchly](https://github.com/hovancik/stretchly) by Jan
Hovancik: the mini/long break model, the default timings, the pre-break
warning, postpone, strict mode, pause options, and natural breaks follow its
design. No Stretchly code, text, sounds, or images are included; this plugin
is an independent QML implementation. Stretchly is licensed under the BSD
2-Clause License, which this plugin also uses.

## License

BSD 2-Clause. See [LICENSE](LICENSE).
