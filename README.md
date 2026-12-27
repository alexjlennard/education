# Meadow

A quiet app for iPhone and iPad that teaches a child to read with systematic phonics.

| Meadow | A new sound | Blending | A story |
|---|---|---|---|
| ![](docs/screens/phone/06-home-sprout.jpg) | ![](docs/screens/phone/02-meet.jpg) | ![](docs/screens/phone/08-blend-revealed.jpg) | ![](docs/screens/phone/13-story-after.jpg) |

## Put it on an iPhone or iPad

You need a Mac with Xcode 16 or later, and iOS 17 or later on the device.

1. Clone this repository and open `Meadow.xcodeproj`.
2. Select the Meadow target, open Signing & Capabilities, and choose your Apple ID under Team.
3. Plug in the device, choose it at the top of the window, and press Run.
4. In the app, hold **Grown-ups** for two seconds and record the letter sounds in your own voice.

With a free Apple ID the app stops opening after 7 days, and you press Run again. A paid developer account extends that to a year.

## How it teaches

There are 20 lessons, each split into two or three short visits:

1. **Sounds:** meet one to three letters, trace them, and pick them out by ear.
2. **Words:** slide a finger under a word to blend it, then build words from letters.
3. **Story:** read five or so lines made only of letters already taught, plus a few "heart words" such as *the*.

Letters she misses come back in later visits.

## How it stays calm

- No music, timers, scores, streaks, notifications, ads or network access.
- A wrong answer says its own sound and fades. There is no buzzer.
- Nothing moves on until she presses the arrow.
- Pictures appear only after she has read the word, as a small reward that can't be used to guess.
- Each visit grows one plant a little. After two visits the meadow rests until tomorrow. You can change the number.

## Change the lessons

Edit `tools/make_curriculum.py` and run `python3 tools/make_curriculum.py`. It refuses to save a word that uses a letter not yet taught.

Letter font: [Andika](https://software.sil.org/andika/) by SIL, under the Open Font License.
