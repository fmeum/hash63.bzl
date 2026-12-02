"""Tests of hash63."""

load("@rules_testing//lib:test_suite.bzl", "test_suite")
load("//:hash63.bzl", "hash63")
load(":golden.bzl", "CUT_HASHES", "INPUT", "PAIR_HASHES", "PREFIX_HASHES")

_ALL_BYTES = (
    "\000\001\002\003\004\005\006\007\010\011\012\013\014\015\016\017" +
    "\020\021\022\023\024\025\026\027\030\031\032\033\034\035\036\037" +
    " !\042#$%&'()*+,-./" +
    "0123456789:;<=>?" +
    "@ABCDEFGHIJKLMNO" +
    "PQRSTUVWXYZ[\134]^_" +
    "`abcdefghijklmno" +
    "pqrstuvwxyz{|}~\177" +
    "\200\201\202\203\204\205\206\207\210\211\212\213\214\215\216\217" +
    "\220\221\222\223\224\225\226\227\230\231\232\233\234\235\236\237" +
    "\240\241\242\243\244\245\246\247\250\251\252\253\254\255\256\257" +
    "\260\261\262\263\264\265\266\267\270\271\272\273\274\275\276\277" +
    "\300\301\302\303\304\305\306\307\310\311\312\313\314\315\316\317" +
    "\320\321\322\323\324\325\326\327\330\331\332\333\334\335\336\337" +
    "\340\341\342\343\344\345\346\347\350\351\352\353\354\355\356\357" +
    "\360\361\362\363\364\365\366\367\370\371\372\373\374\375\376\377"
)

_EXAMPLES = [
    ("", 0),
    ("a", 303380576917085576),
    ("ab", 1272387806096709020),
    ("abcdefgh", 7606270036595377361),
    ("abcdefghi", 565620803586766037),
    ("//go/private:context.bzl", 4498101502862463729),
    ("Hello, world!", 6405423744951426120),
    # NUL-only inputs exercise padding and length mixing on both sides of the loop threshold.
    ("\000", 4562289321820806185),
    ("\000" * 7, 1311067726827604554),
    ("\000" * 8, 5959113112702806304),
    ("\000" * 9, 2199571001997398940),
    ("\000" * 127, 3027044499187192633),
    ("\000" * 128, 6199383604279804262),
    ("\000" * 129, 6594485653082487322),
    (_ALL_BYTES, 5910746722643558691),
    # Every byte value at every position of an 8-byte group.
    ((_ALL_BYTES + "x") * 8, 1665707804966830944),
    ("\377\377\377\377\377\377\377\377\377", 3681452146529531260),
    ("x" * 1000, 7484902698373353346),
    ("0123456789" * 10, 3372350576852125851),
]

def _test_examples(env):
    for value, want in _EXAMPLES:
        env.expect.where(value = repr(value)).that_int(hash63(value)).equals(want)

def _test_golden(env):
    for n, want in enumerate(PREFIX_HASHES):
        env.expect.where(length = n).that_int(hash63(INPUT[:n])).equals(want)

def _test_golden_pairs(env):
    for n, want in enumerate(PAIR_HASHES):
        parts = (INPUT[:n // 2], INPUT[n // 2:n])
        env.expect.where(length = n).that_int(hash63(*parts)).equals(want)

        # The same bytes as a single string hash differently, on both sides of the loop threshold.
        encoded = "".join([str(len(p)) + ":" + p for p in parts])
        env.expect.where(length = n).that_bool(hash63(encoded) != want).equals(True)

def _test_golden_cuts(env):
    for cuts, want in CUT_HASHES:
        parts = [INPUT[cuts[i]:cuts[i + 1]] for i in range(len(cuts) - 1)]
        env.expect.where(cuts = cuts).that_int(hash63(*parts)).equals(want)

def _test_range(env):
    for n in range(len(INPUT) + 1):
        for h in [hash63(INPUT[:n]), hash63(INPUT[:n // 2], INPUT[n // 2:n])]:
            env.expect.where(length = n, hash = h).that_bool(h >= 0 and h < (1 << 63)).equals(True)

def _test_several_strings(env):
    # All of these would hash the same if hash63 joined its arguments, and some if it skipped empty ones.
    values = [
        ("abc",),
        ("abc", ""),
        ("", "abc"),
        ("ab", "c"),
        ("a", "bc"),
        ("a", "", "bc"),
        ("a", "b", "c"),
        # How hash63 encodes ("a", "bc"), as a single string.
        ("1:a2:bc",),
    ]
    hashes = {hash63(*v): None for v in values}
    env.expect.that_int(len(hashes)).equals(len(values))

    # Likewise for empty strings only.
    hashes = {hash63(*([""] * k)): None for k in range(1, 5)}
    env.expect.that_int(len(hashes)).equals(4)

def _test_single_bytes_are_distinct(env):
    hashes = {hash63(c): None for c in _ALL_BYTES.elems()}
    env.expect.that_int(len(hashes)).equals(256)

def _test_trailing_nul_bytes(env):
    for value in ["", "a", "x" * 127, "x" * 128, "x" * 129]:
        hashes = {hash63(value + "\000" * k): None for k in range(16)}
        env.expect.where(length = len(value)).that_int(len(hashes)).equals(16)

def _test_utf8(env):
    # Bazel represents strings as bytes, so non-ASCII text is hashed as its UTF-8 encoding.
    for value, utf8, want in [
        ("é", "\303\251", 7039410334861646481),
        ("€", "\342\202\254", 4044434749677666548),
        ("😀", "\360\237\230\200", 3414529262427279954),
        # A four-byte character crosses an 8-byte group boundary, in both loop paths.
        ("é€😀", "\303\251\342\202\254\360\237\230\200", 115262847033663066),
        ("é€😀" * 15, "\303\251\342\202\254\360\237\230\200" * 15, 4808697285562678414),
    ]:
        env.expect.where(value = repr(value)).that_int(hash63(value)).equals(want)
        env.expect.where(value = repr(utf8)).that_int(hash63(utf8)).equals(want)
    env.expect.that_int(hash63("é", "€😀")).equals(hash63("\303\251", "\342\202\254\360\237\230\200"))

def hash63_test_suite(name):
    test_suite(
        name = name,
        basic_tests = [
            _test_examples,
            _test_golden,
            _test_golden_pairs,
            _test_golden_cuts,
            _test_range,
            _test_several_strings,
            _test_single_bytes_are_distinct,
            _test_trailing_nul_bytes,
            _test_utf8,
        ],
    )
