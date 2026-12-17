class_name Words
extends RefCounted

## Every word the farm understands, and what it does. A word can answer more than one kind of
## need, and some words do a job better than others:
##   1 = it works, 2 = good, 3 = the best word for it (the farm does something extra).
## So WATER fixes thirsty seedlings, but SOAK does it best and they grow twice as fast.

const VOCAB := {
	"SOW": {"sow": 1},
	"SEED": {"sow": 2},
	"PLANT": {"sow": 3},

	"WATER": {"water": 1},
	"SPRAY": {"water": 2},
	"SOAK": {"water": 3},

	"PICK": {"pick": 1},
	"REAP": {"pick": 2},
	"HARVEST": {"pick": 3},

	"SHOO": {"shoo": 1},
	"CHASE": {"shoo": 2},
	"SCARE": {"shoo": 3},

	"FEED": {"feed": 1},
	"GRAIN": {"feed": 2},
	"SCATTER": {"feed": 3},

	"MILK": {"milk": 3},

	"PULL": {"weed": 1},
	"WEED": {"weed": 2},
	"HOE": {"weed": 3, "dig": 1},

	"CLEAR": {"dig": 1, "weed": 1},
	"DIG": {"dig": 2},
	"SHOVEL": {"dig": 3},

	"FIX": {"mend": 1},
	"MEND": {"mend": 2},
	"REPAIR": {"mend": 3},

	"TRIM": {"shear": 1, "weed": 1},
	"CLIP": {"shear": 2},
	"SHEAR": {"shear": 3},

	## A helping word: it does a plain job on lots of chores.
	"TEND": {"water": 1, "feed": 1, "milk": 1},
}

## What each tier is called on screen.
const TIER_NAMES := ["", "Okay word", "Good word", "Best word!"]
## Red, yellow, green: how good the word was, wherever points show.
const TIER_COLORS: Array[Color] = [Color("8d958c"), Color("ec6f5e"), Color("f2c14b"), Color("7fd067")]

## The first day each kind of need can happen (matches Farm.KINDS).
const KIND_FROM := {"sow": 1, "water": 1, "pick": 1, "shoo": 1, "feed": 1, "milk": 2, "weed": 2,
	"dig": 3, "mend": 3, "shear": 4}


## How well `word` answers a `kind` of need: 0 (not at all) to 3.
static func tier(word: String, kind: String) -> int:
	if not VOCAB.has(word):
		return 0
	return int(VOCAB[word].get(kind, 0))


static func known(word: String) -> bool:
	return VOCAB.has(word)


## The words that answer `kind`, plainest first.
static func for_kind(kind: String, max_len := 99) -> Array:
	var out: Array = []
	for w in VOCAB:
		if VOCAB[w].has(kind) and w.length() <= max_len:
			out.append(w)
	out.sort_custom(func(a, b): return VOCAB[a][kind] < VOCAB[b][kind])
	return out


## Words that can turn up on `day`: ones whose chores happen by then. Day 1 keeps to short words.
static func for_day(day: int, max_len := 99) -> Array:
	var out: Array = []
	for w in VOCAB:
		if w.length() > max_len or (day <= 1 and w.length() > 5):
			continue
		for kind in VOCAB[w]:
			if KIND_FROM.get(kind, 99) <= day:
				out.append(w)
				break
	return out
