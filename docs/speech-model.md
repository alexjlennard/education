# The speech model

Meadow listens with [pasketti-phonetic](https://huggingface.co/drivendata/pasketti-phonetic) by DrivenData, a fine-tune of WavLM Large on 116 hours of children's speech. It writes down the sounds it hears (IPA), one label for every 20 ms. `Meadow/Model/Ear.swift` runs it and `Meadow/Model/Phonetics.swift` compares the result with what she was asked to read.

## What was changed

`tools/make_ear.py` makes the files in `Meadow/Ear` from the published weights:

- Converted to Core ML and split into four parts that run one after the other.
- Weights stored in 4 bits each: about 155 MB in place of 1.26 GB.
- Layer norms work on a scaled-down copy, because the original overflows in half precision.
- Input is filled up to 2, 4 or 8 seconds with very quiet noise in front. A long silence at the end makes the model drop the last sound of a word.

Nothing was trained further.

## How well it works

The authors report a phone error rate of 36% for ages 3 to 4 (66% for the next best open model they compared). That is for the original; the smaller version hasn't been measured on children.

We checked the smaller version on Meadow's own recordings, which are an adult voice, raised in pitch and with noise added:

| | Right one accepted | Wrong one accepted |
|---|---|---|
| Words | 97% | 0.8% |
| Story lines (40) | 95% | 0.5% |
| Single letter sounds | 57 to 60% | 3 to 4% |

So words and lines count as read, while single sounds are only noted in the learning record. The usual ways young children say a sound ("wed" for "red") are accepted.

## License

BigCode OpenRAIL-M v1, in `Meadow/Resources/pasketti-license.txt` and in the app under **Grown-ups > Settings**. Anyone who passes on Meadow or the model has to pass on the use restrictions in Attachment A too. The authors also ask that it isn't used to profile children, to drive compulsive use, or to make high-stakes decisions without a person.
