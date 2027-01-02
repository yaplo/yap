import json
import sys

from pathlib import Path

from lzstring import LZString

from math import log2

import os

WORD_REMOVE = [
    "+", "-", "\\", "%", "*", ">", "<", "==",
    "~+", "~-", "~\\", "~%", "~*", "~>", "~<",
    "|", "&", "^", ":", ".", "~",
    ";", "=", ",", "(", ")", "[", "]", ">>", "<<", '"', "'", "put"
]

class Function:
    def __init__(self):
        self.name     = None
        self.args     = None
        self.all_arg  = None
        self.n_parts  = None
        self.text     = None
        self.path     = None
        self.line     = None
        self.words    = None
        self.d_words  = None
        self.s_tags   = None
        self.freq     = None

def words_add(words, text):
    split = text.split()

    for word in split:
        for r in WORD_REMOVE:
            word = word.replace(r, "")

        if len(word) == 0:
            continue

        if not word in words:
            words[word] = 0

        words[word] = words[word] + 1

def parse_doc(func, lines, line):
    end   = line
    start = line

    while True:
        if start < 1:
            break

        if not lines[start - 1].strip().startswith("///"):
            break
        start -= 1

    lines = lines[start:line]

    func.args    = {}
    func.returns = ""
    func.d_words = {}
    func.note    = ""
    func.s_tags  = []

    if len(lines) == 0:
        return

    s = ""
    for l in lines:
        s += l[3:]

    s = " ".join(s.split())

    if not s.startswith("@"):
        print(f"{func.name} in {func.path}")
        print(f"Documentation does not start with @.")
        print(f"Ignoring.")
        return

    rest = s
    while len(rest) > 0:
        if not rest.startswith("@"):
            print(f"{func.name} in {func.path}")
            print(f"Internal error...")
            print(f"Ignoring.")
            return

        rest = rest[1:]

        if ":" not in rest:
            print(f"{func.name} in {func.path}")
            print(f"No : after a tag.")
            print(f"Ignoring.")
            return

        tag      = rest[:rest.index(":")]
        tag_end = len(rest)
        if "@" in rest:
            tag_end = rest.index("@")

        tag_text = rest[rest.index(":") : tag_end]
        words_add(func.d_words, tag_text)

        tag = tag.split()
        if len(tag) < 1:
            print(f"{func.name} in {func.path}")
            print(f"Empty tag.")
            print(f"Ignoring.")
            return

        if tag[0] == "returns" and len(tag) == 1:
            if func.returns != "":
                print(f"{func.name} in {func.path}")
                print(f"Duplicate returns.")
                print(f"Ignoring.")
                return
            func.returns = tag_text

        elif tag[0] == "note" and len(tag) == 1:
            if func.note != "":
                print(f"{func.name} in {func.path}")
                print(f"Duplicate note.")
                print(f"Ignoring.")
                return

            func.note = tag_text

        elif tag[0] == "arg" and len(tag) == 2:
            if tag[1] in func.args:
                print(f"{func.name} in {func.path}")
                print(f"Duplicate arg.")
                print(f"Ignoring.")
                return

            if not tag[1] in func.all_arg:
                print(f"{func.name} in {func.path}")
                print(f"{tag[1]} not a real argument. Will be ignored.")

            func.args[tag[1]] = tag_text

        elif tag[0] == "tags" and len(tag) == 1:
            if len(func.s_tags) > 0:
                print(f"{func.name} in {func.path}")
                print(f"Duplicate tag tag.")
                print(f"Ignoring.")
                return


            split = tag_text[1:].lower().split()

            func.s_tags = split

        else:
            print(f"{func.name} in {func.path}")
            print(f"Unkown tag {tag[0]}.")
            print(f"Ignoring.")
            return


        rest = rest[tag_end:]

def parse_func_text_words(func, lines, line):
    for l in range(line, len(lines), 1):
        line = lines[l].strip()

        if "{" == line:
            start = l + 1
            break

    for l in range(start, len(lines), 1):
        line = lines[l].strip()

        if "}" == line:
            end = l
            break

    lines = lines[start : end]

    words = {}
    for line in lines:
        words_add(words, line)

    text = ""
    num = start + 1
    for l in lines:
        text += f"{num:>6}: {l}\n"
        num += 1

    func.text  = text[:-1]
    func.words = words

def parse_func_name(f, line):
    args = line[line.index('(') + 1: line.index(')')].replace(" ", "").split(',')
    f.all_arg = []

    for a in args:
        if len(a) > 0:
            f.all_arg.append(a)

    line = line[:line.index('(')].strip()
    line = line[line.rfind(' ') + 1:]

    f.name = line
    f.n_parts = f.name.split("::")

def parse_file(path):
    with open(path) as f:
        lines = f.read().splitlines()

    check_hanging(lines, path)

    fn = []

    for l in range(len(lines)):

        line = lines[l]

        # Don't use fn in a multiline string. Also multiline strings are generally haram.
        if line.strip().startswith("fn"):
            f = Function()

            f.line = l + 1
            f.path = str(path)

            parse_func_name(f, line)
            parse_func_text_words(f, lines, l)
            parse_doc(f, lines, l)

            fn.append(f)

    return fn

def list_to_json(funcs):
    temp = []

    for f in funcs:
        temp.append(vars(f))

    return json.dumps(temp)

def text_to_lz(text):
    lz = LZString()

    return lz.compressToBase64(text)

def check_hanging(lines, path):
    yap_comment = False

    for l in range(len(lines)):
        line = lines[l].strip()

        if yap_comment:
            if line.startswith("///"):
                pass
            else:
                if line.startswith("fn"):
                    yap_comment = False
                else:
                    print(f"{path}: Hanging yap comment at line {l + 1}.")

        elif line.startswith("///"):
            yap_comment = True


root = Path(sys.argv[1])
files = [p for p in root.rglob("*") if p.is_file()]

fn = []
for f in files:
    fn.extend(parse_file(f))

for func in fn:
    func.freq = 2

for f in files:
    with open(f) as content:
        text = content.read()

    for func in fn:
        func.freq += text.count(func.name)

max_freq = 0
for func in fn:
    max_freq = max(func.freq, max_freq)

max_freq_log2 = log2(max_freq)
freq_weight = 0.3 / max_freq_log2

for func in fn:
    func.freq = 1.0 + log2(func.freq) * freq_weight

compressed = text_to_lz(list_to_json(fn))

BASE = os.path.expanduser("~/.local/share/yap/yap/doc/")

with open(BASE + "/" + "base.html") as f:
    base = f.read()

with open(BASE + "/" + "lz-string.js") as f:
    lz = f.read()

with open(BASE + "/" + "levenshtein.js") as f:
    ls = f.read()

base = base.replace("__SCRIPT_LZ__", lz)
base = base.replace("__SCRIPT_LS__", ls)
base = base.replace("__COMPRESSED__", compressed)


with open ("doc.html", "w") as f:
    f.write(base)
