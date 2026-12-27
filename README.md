# Meadow

A quiet app for iPhone and iPad that teaches a child to read with systematic phonics.

| The meadow | Tracing grows a vine | A story | Watering |
|---|---|---|---|
| ![](docs/screens/phone/18-meadow-day.jpg) | ![](docs/screens/phone/04-trace-vine.jpg) | ![](docs/screens/phone/12-page-open.jpg) | ![](docs/screens/phone/16-bloom-and-visitor.jpg) |

## Put it on an iPhone or iPad

You need a Mac with Xcode 16 or later, and iOS 17 or later on the device.

1. Clone this repository and open `Meadow.xcodeproj`.
2. Select the Meadow target, open Signing & Capabilities, and choose your Apple ID under Team.
3. Plug in the device, choose it at the top of the window, and press Run.
4. In the app, hold **Grown-ups** for two seconds and choose her starting lesson.

With a free Apple ID the app stops opening after 7 days, and you press Run again. A paid developer account extends that to a year.

## How it teaches

There are 20 lessons. Each grows one plant over two or three short visits:

1. **Sounds:** choose a seed, meet one to three letters, trace each one so a vine grows along it, and pick letters out by ear.
2. **Words:** slide a finger under a word to blend it, read a word and find its picture, then build words from letters.
3. **Story:** read about five lines made only of letters already taught, plus a few "heart words" such as *the*. Leaves part to show the picture once she has read the line.

Every answer grows the plant a little, and at the end she waters it. When a plant is fully grown, an animal moves into the meadow. Tapping a plant reads its story again. Letters she misses come back in later visits.

## How it stays calm

- No music, timers, scores, streaks, notifications, ads or network access.
- A wrong answer says its own sound and fades. There is no buzzer.
- Nothing moves on until she presses the arrow.
- Movement is slow and small, and follows the device's Reduce Motion setting. Grown-ups can turn it and the three soft sounds off.
- The meadow follows the time of day. After two visits it rests until tomorrow. You can change the number.

## Change the lessons

Edit `tools/make_curriculum.py` and run `python3 tools/make_curriculum.py`. It refuses to save a word that uses a letter not yet taught.

## Change the art or the voice

- Drawings: `tools/sprites.py` and `tools/make_art.py`. Letter strokes: `tools/make_strokes.py`.
- Voice: `tools/make_voice.py` records every line ahead of time with [ElevenLabs](https://elevenlabs.io), so the app itself needs no account, key or connection. Recording again needs an ElevenLabs key in `ELEVENLABS_API_KEY`, which must never be committed.

Letter font: [Andika](https://software.sil.org/andika/) by SIL, under the Open Font License.
