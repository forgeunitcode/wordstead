# Wordstead

A word search that runs a homestead, starting with a farm. The top of the screen is the farm, the bottom is a grid of
letters. Something happens on the farm (the hens get hungry, a crow lands in the carrots) and a
card says what it is. Farm words you find in the letters go into your word bank. Tap a bank
word, then the card it fits, and the farmer walks over and does it.

Made in Godot 4.4 with GDScript only, so it runs in phone browsers and can be added to a
phone's home screen from play.drawnanddriven.org.

## How a day works

- Needs come from what is happening on the farm. The three beds go round: bare, thirsty,
  growing, ripe. In between, random things happen: crows, weeds, hungry hens, the cow, a
  muddy ditch (it must be dug before you can water), a broken fence, a woolly sheep. New kinds
  join over the first four days.
- Each need takes several words, and some are better than others. For thirsty: WATER works
  (+1, red), SPRAY is good (+2, yellow), SOAK is best (+3, green). The points fly up to the
  sunflower at the top, which grows as they land, and the best words do more (SOAK makes crops grow faster, SCARE keeps crows off that bed all
  day, PLANT skips straight to growing).
- The word bank holds six words (four on Hard). When it is full, a new word swaps out one no card wants (the oldest, if every word is wanted). If nothing in a full bank fits, the bank says so, and after a few seconds the letters glow where to look: the whole word on Easy, its first letter on Normal, nothing on Hard. The letters always hide a word for every
  waiting need, whatever is in the bank, and any word a card hints at is one of those. Plus a few
  more: better words, and words for jobs that have not come up yet. So it pays to keep
  looking, to bank a good word for later, and to swap a plain word for a better one.
- Every card has a colour and a picture for its kind of job (blue for watering, gold for the
  hens...), the same on the card, on the farm and on the words in the bank, so you can see
  at a glance which word fits where.
- Two clocks. Each card has a ring that empties: when it runs out the need is "late" and costs
  a point. And the day has a sun that sinks towards sunset (top right). When the sun sets the
  day ends, and you keep what you earned. You cannot lose.
- What a day earns is a sunflower, grown from your points against the day's jobs: nothing,
  a sprout, a bud or full bloom. A sprout or better opens the next day.
- **Select level** on the title screen shows the homesteads as picture tiles (the farm, and the
  frozen forest marked Coming soon), then a slim Easy / Normal / Hard switch, then every day as a card with your best sunflower on
  it, for each difficulty (the three dots). Any day can be played again to grow it further.
- Later days get more needs at once, words in more directions (diagonals, then backwards) and
  longer words (HARVEST, SCATTER, SHOVEL).
- Difficulty, picked under Select level. The timings were balanced with `tools/balance.gd`,
  which plays pretend days with a slow and a quick player:
  - **Easy:** a long, gentle day; a slow player finishes with a minute or more of sun left.
    Cards list the words to find and wait about a minute.
  - **Normal:** you notice the sun; a slow player finishes with a little to spare. Half way
    through, a card hints a first letter; once late, the whole word.
  - **Hard:** a little stressful: only quick players beat the sunset. No hints, cards wait
    about 20 seconds, a bank of four, and words run in every direction from day 1.
- At sunset a card shows the day at a glance: the sunflower beside the points, a picture of
  each kind of job done with how many, and the best words as tiles.
- **Settings** (title screen or Pause): music volume, sound effects on or off, and dark or
  light letters. They're kept with the progress.

## Homesteads

Wordstead is meant to grow into several homesteads, each with its own jobs and words: the farm
is the first, and a frozen forest (chopping, making a fire, trapping, boiling water) is planned
next. Each can have its own music (see `scripts/music.gd`) and, later, its own title painting.

## Files

| Path | What it is |
|---|---|
| `scripts/words.gd` | Every farm word, which jobs it does, and how good it is at each (1 to 3). Add words here. |
| `scripts/farm.gd` | What happens on the farm and what each word does. Add a new kind of need here. |
| `scripts/board.gd` | The letter grid: hiding words, refilling, reading a swipe. |
| `scripts/farm_view.gd` | Draws the farm, and the farmer doing each job. |
| `scripts/icons.gd` | The little pictures for each kind of need. |
| `scripts/title_screen.gd` | The title screen: a still painting of the farm at sunset, and the name dropping in as tiles. |
| `scripts/level_select.gd` | Select level: the homesteads, the difficulty switch, and the days with their sunflowers. |
| `scripts/help_art.gd` | The pictures on the How to play card, drawn like the real thing. |
| `scripts/sunflower.gd` | Draws the sunflower at any stage, and works out how grown it is. |
| `scripts/sun_clock.gd` | The sinking sun and time to sunset, at the top. |
| `scripts/score_view.gd` | The points and the growing sunflower at the top. |
| `scripts/save.gd` | Progress kept on the device: best sunflower per day and difficulty. |
| `scripts/grid_view.gd`, `scripts/bank_view.gd`, `scripts/needs_bar.gd` | The letters, the word bank, and the need cards. |
| `scripts/main.gd` | The screens (title, how to play, pause, settings, end of day) and the day itself. |
| `scripts/music.gd`, `assets/music/` | The music: a quiet loop under everything, at the volume set in Settings. |
| `scripts/sfx.gd` | The little sound effects, made in code when the game starts. |
| `web/` | The loading page, the home-screen file and the icons (stand-in art). |
| `addons/vapor/` | The Vapor add-on, copied from the Vapor repo. |
| `tools/test_logic.gd` | Checks for the grid and the farm. |
| `tools/balance.gd` | Plays pretend days at each difficulty and prints how the timings work out. |
| `tools/shots.tscn` | Saves pictures of the main screens, for checking the layout. Uses its own save file. |
| `tools/stuck_check.tscn` | A robot plays days fast and checks every waiting card can always be done (a bank word fits it, or one is hidden in the letters). Uses its own save file. |
| `scripts/continue_card.gd` | The Continue card on the title screen: homestead, day, difficulty and how complete it is. |
| `tools/make_music.gd` | Writes the farm tune to `assets/music/farm.wav`. Change the notes there and run it again. |

## Building and releasing

1. Double-click **Build for web.bat**. It needs the standard (not .NET) Godot 4.4.1 in
   `Downloads\Godot_v4.4.1-stable_win64\`, which is where it is now. The result is `build\web`.
2. Commit, including `build/web`, and publish a release with a higher tag (`v0.1.1`, ...) on
   GitHub. Vapor serves the `build/web` folder of the latest release (see Vapor's
   `docs/browser-games.md`).

Run the checks with:

```
Godot_v4.4.1-stable_win64_console.exe --headless --path . -s res://tools/test_logic.gd
```

## Vapor

The card is `catalog/wordstead.json` in the Vapor repo. Played from the Vapor launcher, a
finished day sends `level_completed` (level `farm`) and `counter_add` (`words_found`), which
community goals can count. Played from a phone's home screen, nothing is sent.
