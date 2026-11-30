# dps_hud

The DPS HUD, for FiveM for GTAV Enhanced. One HUD owns the screen. Scripts send it plain values.

![The four slots filled at once: a tracker and three readouts top left, small rings bottom left, warnings, speed, height and fuel bottom right](docs/hud-slots.png)

*Every slot filled at once, to show them all. In play the HUD is nearly empty. This is the real
page drawn by the real code, over a drawn backdrop, not a picture taken in game.*

## What it is for

On most servers every script draws on the screen its own way. One floats text in the air,
another draws its own bar, a third keeps repeating a notification. Nothing matches, and each
one is another layer over the game.

Here one HUD draws everything, in one look. A script says what is true, such as "fuel is 17"
or "tow the Sultan to Davis lot". The HUD decides how that looks, where it sits and when it
fades.

**The rule: the HUD is empty when the player is fine.** Each thing appears when it matters and
drifts away when it does not.

## What it shows by itself

| Thing | When |
|---|---|
| Health | Only when it is low, or just changed |
| Armour | Only for a few seconds after it changes |
| Speed | While you drive, fly or sail. mph or km/h on the road, knots on water and in the air. |
| Fuel | Only when it is low, or just changed |
| Height | In an aircraft |
| The minimap | In a vehicle. Off on foot. |

Only the driver, pilot or skipper gets the dials.

The game's own cash, job text, area name, street name and vehicle name are hidden.

While a player is down the HUD steps back, so the medical prompts have the screen. It is hidden,
not cleared. When they get up it all comes back.

## The four slots

A script gets these and nothing else.

| Slot | What it is | Example |
|---|---|---|
| `dial` | A number, a unit, a ring | Speed, altitude, fuel |
| `readout` | A label and a value | Lap 2 of 5 |
| `tracker` | One line for what you are doing now | Tow the Sultan to Davis lot |
| `warning` | Lights up, then clears | Low fuel. Meter expired. |

## The calls

**A script never names this resource.** It calls
[dps_core](https://github.com/DPS-Enhanced/dps_core).

On a player's own game:

```lua
exports.dps_core:Hud(slot, id, values)       -- set or update
exports.dps_core:HudClear(slot, id)          -- take away
```

On the server:

```lua
exports.dps_core:HudFor(target, slot, id, values)
exports.dps_core:HudClearFor(target, slot, id)
```

`target` is one player or a list of players, so a job can set a tracker for a whole crew in one
call. A player's game can set only its own screen. Only the server can set another player's.

### What each slot takes

**dial**

| Value | Meaning |
|---|---|
| `value` | The number. Needed. |
| `max` | The top of the ring. 100 when left out. |
| `kind` | `speed`, `altitude`, `fuel`, `health`, `armour`, `hunger`, `thirst`, `stress`, `air`, `stamina`, `depth`. Decides where it sits and how it is drawn. |
| `unit` | A short unit, such as `feet`. Not for speed: see below. |
| `glyph` | A name from the list below |
| `lowBelow`, `highAbove` | Where it lights up. One or both. |
| `quiet` | `true` hides it while the value is fine. It shows when it crosses a mark, or for a few seconds after it moves. |

For speed a script sends `kind = 'speed'` and the raw number in metres a second. **No script
picks the unit.** The HUD shows mph or km/h by the server's setting, and knots in a boat or an
aircraft.

The HUD glides between values, so a few updates a second look smooth.

**readout**

| Value | Meaning |
|---|---|
| `label` | The small word above |
| `value` | The words or number shown |
| `countdown` | Seconds. The HUD counts down by itself. |
| `countup` | Seconds to start from. The HUD counts up by itself. |
| `stop` | `true` freezes the clock where it is |
| `glyph` | A name from the list below |

**The HUD only shows a clock. It never decides anything.** The script that owns it, on the
server, decides when a meter expired or a lap ended. Do not build a rule on the HUD's clock.

**tracker**

| Value | Meaning |
|---|---|
| `text` | The one line |

**warning**

| Value | Meaning |
|---|---|
| `text` | The words |
| `level` | `quiet` is simply true. `look` lights up cream. `now` is red. `look` when left out. |
| `seconds` | Clears itself after this long. Without it, it stays until cleared. |
| `glyph` | A name from the list below |

Setting a warning again with the same values does nothing. Setting it again with different
values updates it. So a script can say "low fuel" as often as it likes and the screen is not
flooded.

### What a script cannot send

A colour, a size, a position, a picture file or HTML. Only the values above are read. Anything
else is dropped. Every piece of text is cut to plain characters and a set length.

### Glyphs

A script names a glyph from this list. A name that is not on it shows no glyph. That is not an
error. The list grows by request. A script never ships its own picture.

`health` `armour` `hunger` `thirst` `stress` `air` `stamina` `fuel` `engine` `belt` `anchor`
`depth` `gear` `low` `hook` `clock` `pin`

### Whose is whose

- What a script sets belongs to it. Two scripts using the same `id` each get their own.
- A script can only change or clear what it set.
- When a script stops, everything it set is cleared.

### How many show at once

| Slot | Shows | The rest |
|---|---|---|
| Tracker | 1 | The newest wins. The older one returns when the newer clears. |
| Readout | 3, and 2 at most from one script | Oldest first. A countdown in its last 30 seconds jumps the queue. |
| Dial | 4 | The HUD's own come first |
| Warning | 3 | Red before cream before quiet |

### When a player's HUD is cleared

| Event | What happens |
|---|---|
| They drop | Everything goes |
| They switch character | Everything a script set is cleared |
| They go down | Everything is hidden, and comes back when they get up. A red warning stays. |

### An example: a tow job

```lua
-- Server, when the job starts. One call for the whole crew.
exports.dps_core:HudFor(crew, 'tracker', 'job',  { text = 'Tow the Sultan RS to Davis lot' })
exports.dps_core:HudFor(crew, 'readout', 'pay',  { label = 'Pay', value = '$180' })
exports.dps_core:HudFor(crew, 'readout', 'time', { label = 'Time', countup = 0 })

-- The driver's game, while the hook is off.
exports.dps_core:Hud('warning', 'hook', { text = 'Hook not attached', level = 'look', glyph = 'hook' })

-- Server, when the job ends.
exports.dps_core:HudClearFor(crew, 'tracker', 'job')
```

## The look

Version 1 of the [DPS look](https://github.com/DPS-Enhanced/dps-enhanced/blob/main/docs/design-language.md).
Words and small rings sitting on the world, with no boxes. A dial is the sun ring. A dial that
needs you lights up cream. Far past the mark it turns red. Fuel is a horizon line with a small
sun riding it.

No blur. Nothing is loaded from the internet: the two fonts ship in `web/fonts`.

## What it costs

- **One screen layer, for three jobs.** The HUD, the city's short sounds and the command box
  with its bubbles all live on this one page. Before, that was three pages.
- **One loop runs every frame.** It hides the game's own cash, job, area, street and vehicle
  text. The game only offers "hide this for one frame", so it has to.
- Health is read twice a second. The vehicle dials ten times a second, and only while you drive.
- The page is only sent a message when what is on screen changes.

**Not yet measured in game.**

## Requirements

- [ox_lib](https://github.com/overextended/ox_lib)
- [dps_core](https://github.com/DPS-Enhanced/dps_core) is how every script reaches it

## Install

It comes with the pack. In `server.cfg` it starts before `dps_lib` and `dps_core`:

```
ensure dps_hud
ensure dps_lib
ensure dps_core
```

## The command box

The command box, the `/me` bubbles over heads and the minimap ring belong to
[dps_chat](https://github.com/DPS-Enhanced/dps_chat). They are drawn on this page.

This resource is only the bridge. `dps_chat` keeps every rule: which commands a player sees,
what a command does, who gets a bubble. Only `dps_chat` can use this part of the page. If
`dps_chat` stops while its box is open, the HUD gives the player their keyboard back.

The page side is `web/chat.js` and `web/chat.css`.

![The command box at the bottom of the screen with two matching commands above it, and two bubbles over heads](docs/command-box.png)

## Sounds

The HUD's page also plays the city's short sounds, such as the click of handcuffs, so no second
hidden page is needed only for sound.

[dps_lib](https://github.com/DPS-Enhanced/dps_lib) decides who hears what, on the server. Only
`dps_lib` can ask this page to play one. The files are in `web/sounds`. They come from
[interact-sound](https://github.com/qbcore-framework/interact-sound), MIT licence, copyright
2017 Scott Plunkett. His licence text is beside them.

## Settings

At the top of `client/own.lua`.

```lua
healthLowBelow = 50,      -- health lights up below this
fuelLowBelow = 20,        -- fuel lights up below this
minimapOnFoot = false,    -- the minimap is always on in a vehicle
```

And one server setting, for the road unit:

```
setr dps_hud:roadUnit "mph"     # or "kmh"
```

## Preview pages

Two pages in `web` are for looking at designs in a browser. They are not loaded in game.

- `preview.html` is the first drawing of the HUD, with a switch between states.
- `counter.html` is a first drawing of the counter, the layout for every big menu.

## What is planned

- Hunger, thirst and stress, when the city has them.
- Voice: range, a glow while talking, the radio channel.
- Cash, only when it changes. Ammo, only with a weapon out.
- The place and street, on entering a new area.
- Heading for boats and aircraft. A passenger gets heading and nothing more.
- Seatbelt, harness, anchor and landing gear.
- A player's own choice of mph or km/h.

## Known limits

- **Not yet tried in game.** It starts clean on the test server.
- Only the driver gets dials. A passenger gets nothing yet.
- No script uses the four slots yet. The HUD's own parts are the first.

## Licence

GPL-3.0-or-later. See `LICENSE`.

## Recent changes

- **29 November 2026, v0.3.0.** The command box, the bubbles over heads and the minimap ring
  are drawn on this page for `dps_chat`, which no longer needs a page of its own.
- **29 November 2026, v0.2.0.** The city's short sounds play from this page. `dps_lib` no longer
  needs a page of its own.
- **29 November 2026, v0.1.0.** First version: the four slots, the clocks, ownership by script,
  fairness between scripts, and the HUD's own health, armour, speed, fuel and height. The game's
  own cash and job text are hidden. Starts clean. Not yet tried in game.
