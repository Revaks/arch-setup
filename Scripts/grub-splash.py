#!/usr/bin/env python3
"""Transfer only the splash-related arguments in GRUB's local Linux entries."""
import re
import shlex
import sys
from pathlib import Path

BEGIN = "### BEGIN /etc/grub.d/10_linux ###"
END = "### END /etc/grub.d/10_linux ###"
FLAGS = ("quiet", "splash")
WORD = re.compile(r"""(?:[^\s'"\\]+|\\[^\r\n]|"(?:\\.|[^"\\])*"|'[^']*')+""")
LINUX = re.compile(r"^\s*linux(?:efi|16)?\s+")


def words(line):
    tokens = []
    end = 0
    for match in WORD.finditer(line):
        if line[end:match.start()].strip():
            raise ValueError("Не удалось разобрать аргументы Linux в GRUB")
        if match.group().startswith("#"):
            return tokens
        tokens.append(match)
        end = match.end()
    if line[end:].strip():
        raise ValueError("Не удалось разобрать аргументы Linux в GRUB")
    return tokens


def flag(token):
    raw = token.group()
    for name in FLAGS:
        if raw in (name, f"'{name}'", f'"{name}"'):
            return name
    return None


def local_entries(lines):
    first = [i for i, line in enumerate(lines) if line.rstrip() == BEGIN]
    last = [i for i, line in enumerate(lines) if line.rstrip() == END]
    if len(first) != 1 or len(last) != 1 or first[0] >= last[0]:
        raise ValueError("Не найден однозначный раздел локального Linux 10_linux в GRUB")
    entries = []
    title = None
    for i in range(first[0] + 1, last[0]):
        line = lines[i]
        if re.match(r"^\s*menuentry\s", line):
            title = shlex.split(line, comments=True)[1]
        if LINUX.match(line):
            tokens = words(line)
            if not title or len(tokens) < 2:
                raise ValueError("Не удалось определить загрузочный пункт Linux")
            key = (title, tokens[0].group(), tokens[1].group())
            entries.append((i, key, {name for t in tokens[2:] if (name := flag(t))}))
    if not entries:
        raise ValueError("В локальном разделе GRUB отсутствуют команды загрузки ядра")
    return entries


def set_flags(line, desired):
    # Remove only literal complete arguments; preserve other tokens, spacing,
    # quoted values, comments, and the original line ending.
    tokens = words(line)
    for token in reversed(tokens[2:]):
        name = flag(token)
        if name and name not in desired:
            start = token.start()
            while start and line[start - 1] in " \t":
                start -= 1
            line = line[:start] + line[token.end():]
    tokens = words(line)
    present = {name for token in tokens[2:] if (name := flag(token))}
    missing = [name for name in FLAGS if name in desired and name not in present]
    if missing:
        end = tokens[-1].end()
        line = line[:end] + " " + " ".join(missing) + line[end:]
    return line


def reconcile(old, candidate, enable):
    original = old.splitlines(keepends=True)
    desired = local_entries(candidate.splitlines(keepends=True))
    existing = local_entries(original)
    if [key for _, key, _ in existing] != [key for _, key, _ in desired]:
        raise ValueError("Изменились загрузочные пункты локального Linux; GRUB не обновлён")
    if enable and not any("splash" in flags for _, _, flags in desired):
        raise ValueError("Параметр splash отсутствует в новом разделе локального Linux")
    for (index, _, _), (_, _, flags) in zip(existing, desired):
        original[index] = set_flags(original[index], flags)
    return "".join(original)


def main():
    old, candidate, action = sys.argv[1:]
    old_path, output_path = Path(old), Path(candidate)
    try:
        # Keep the original file byte-for-byte outside the modified Linux lines.
        result = reconcile(old_path.read_bytes().decode("utf-8", "surrogateescape"),
                           output_path.read_bytes().decode("utf-8", "surrogateescape"),
                           action == "--enable")
        output_path.write_bytes(result.encode("utf-8", "surrogateescape"))
    except (OSError, ValueError, IndexError) as error:
        print(f"Ошибка: {error}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
