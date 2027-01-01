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
4. The app asks for her first name once, for the sign in the meadow. It stays on the device.
5. Hold **Grown-ups** for two seconds to see how she is doing, get an idea to try away from the screen, or change the settings.

With a free Apple ID the app stops opening after 7 days, and you press Run again. A paid developer account extends that to a year.

## How it teaches

**Listening first.** Eight short visits with the robin come before and between the first lessons. They have no letters in them: she taps the beats in a word, picks the picture that starts with a sound, finds rhymes, and guesses a word said very slowly. She plays the slow words before she is asked to blend letters. With "Which one starts with sss?" the app first says the sound before each word: sss, sun, sss, dog, sss, map. If she misses two of her last three, it shows two pictures instead of three. Three right in a row brings back the third picture, and three more in a row moves her on to hearing the words by themselves. Each visit adds a blossom to the robin's tree.

**Then letters and words.** There are 20 lessons. Each grows one plant over two or three short visits:

1. **Sounds:** choose a seed, meet one to three letters, trace each one so a vine grows along it, and pick letters out by ear.
2. **Words:** slide a finger under a word to blend it, read a word and find its picture, then build words from letters.
3. **Story:** read about five lines made only of letters already taught, plus a few "heart words" such as *the*. Leaves part to show the picture once she has read the line.

Every answer grows the plant a little, and at the end she waters it. When a plant is fully grown, an animal moves into the meadow. Tapping a plant reads its story again. Letters she misses come back in later visits.

**New sounds wait until the last ones are solid.** If a sound from the last two lessons isn't yet right in three of her last five first tries, a grown plant gets thirsty and she does a short practice visit before the next lesson opens. The grown-ups page says which sounds it is waiting for, and has a button to move on anyway.

## What else is in the meadow

Everything here practises reading, and most of it rests after two goes a day.

- **Her sign:** she hears the sound of each letter in her own name, then puts the letters on the sign.
- **The pond:** she catches the fish whose letter makes the sound she hears. Letters she has missed come first. Each go opens a water lily.
- **The word hunt:** she reads a word, finds the thing in the long grass, and keeps one to place in the meadow, where it wears its word as a label.

The listening words are in `Meadow/Resources/listening.json`.

## When she reads aloud

If a grown-up turns it on, Meadow listens when it asks her to say something. In stories each word turns green as she reads it, and the leaves open at the end of the line. Single letter sounds are harder to tell apart, so she always hears her own voice next to the right sound. It never tells her she is wrong. Recognition runs on the device, and nothing she says is sent anywhere or kept.

The speech model was made for children's voices and writes down sounds, not words. See [docs/speech-model.md](docs/speech-model.md) for how it works, how well, and its license.

## Moving to a new device

**Grown-ups > Settings > Save a copy** writes her name, her progress, how she learns and your voice recordings to one file, wherever you choose. **Restore a copy** brings them back. Deleting the app erases everything in it, so save a copy first.

## The weather outside

**Grown-ups > Settings > Match the weather outside** gives the meadow the real weather: clear, some clouds, cloudy, fog, rain or snow. It also gets the real sunrise and sunset. It is off until a grown-up turns it on. Thunder is only heavy rain, because the meadow never flashes or bangs.

It sends the device's location, rounded to 0.1 degrees (about 10 km), to [Open-Meteo](https://open-meteo.com), which also sees the device's internet address and [deletes its logs after 90 days](https://open-meteo.com/en/terms). Nothing about the child is sent, and Meadow doesn't keep the location. Open-Meteo is free for apps without subscriptions or ads. A paid version of Meadow would need its paid plan, or Apple's WeatherKit.

## What it records

Meadow notes how she learns: which games help a sound last to a later day, how long she stays focused, how many tries a sound takes, and how much help she needs. It is under **Grown-ups > How she learns**. It is only a record. Nothing in the app changes because of it, it stays on the device, and "Start over" erases it.

## How it stays calm

- No music, timers, scores, streaks, notifications or ads. The only thing that uses the network is the weather, and only if a grown-up turns it on.
- A wrong answer says its own sound and fades. There is no buzzer.
- Choices wait until the question has been asked, and nothing moves on until she presses the arrow.
- Animals stroll, hop, fly and swim one or two at a time, with long rests between, and some sleep at night.
- Movement is slow, and follows the device's Reduce Motion setting. Grown-ups can turn it and the three soft sounds off.
- The meadow follows the time of day, and night falls half an hour after sunset. With the weather on it uses the real sunset. Otherwise it estimates one from the clock and the season. After two visits it rests until tomorrow. You can change the number.

## Change the lessons

Edit `tools/make_curriculum.py` and run `python3 tools/make_curriculum.py`. It refuses to save a word that uses a letter not yet taught.

## Change the art or the voice

- Drawings: `tools/sprites.py` and `tools/make_art.py`. Letter strokes: `tools/make_strokes.py`.
- Voice: `tools/make_voice.py` records every line ahead of time with [ElevenLabs](https://elevenlabs.io), so the app itself needs no account, key or connection. Recording again needs an ElevenLabs key in `ELEVENLABS_API_KEY`, which must never be committed.

Letter font: [Andika](https://software.sil.org/andika/) by SIL, under the Open Font License.
