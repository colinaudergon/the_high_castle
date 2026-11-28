"""Resize text on matching KiCad PCB footprints."""

import argparse
import json
import re
from dataclasses import dataclass, field
from decimal import Decimal, InvalidOperation
from pathlib import Path

TOKEN = re.compile(r'"(?:\\.|[^"\\])*"|[()]|[^\s()"]+')


@dataclass
class Expression:
    children: list = field(default_factory=list)


def parse_board(text):
    root = Expression()
    stack = [root]
    previous_end = 0
    for token in TOKEN.finditer(text):
        if text[previous_end:token.start()].strip():
            raise ValueError("Invalid KiCad expression")
        previous_end = token.end()
        if token.group() == "(":
            expression = Expression()
            stack[-1].children.append(expression)
            stack.append(expression)
        elif token.group() == ")":
            if len(stack) == 1:
                raise ValueError("Unexpected closing parenthesis")
            stack.pop()
        else:
            stack[-1].children.append((token.group(), token.start(), token.end()))
    if len(stack) != 1 or text[previous_end:].strip():
        raise ValueError("Incomplete KiCad expression")
    boards = expressions(root, "kicad_pcb")
    if len(boards) != 1 or len(root.children) != 1:
        raise ValueError("Expected one KiCad PCB")
    return boards[0]


def expressions(parent, name):
    return [
        child for child in parent.children
        if isinstance(child, Expression) and child.children
        and isinstance(child.children[0], tuple) and child.children[0][0] == name
    ]


def string_argument(expression, index):
    try:
        token = expression.children[index]
        if not isinstance(token, tuple):
            raise ValueError
        return json.loads(token[0])
    except (IndexError, ValueError):
        raise ValueError("Invalid quoted string in KiCad expression") from None


def font_size(text_expression, required):
    parent = text_expression
    for name in ("effects", "font", "size"):
        matches = expressions(parent, name)
        if not matches and not required and name == "effects":
            return None
        if len(matches) != 1:
            raise ValueError(f"Expected exactly one {name} in a text field")
        parent = matches[0]
    if len(parent.children) != 3 or not all(
        isinstance(child, tuple) for child in parent.children[1:]
    ):
        raise ValueError("Expected two values in text size")
    return parent.children[1], parent.children[2]


def resize_board(text, footprint_name, width, height, target):
    board = parse_board(text)
    matching_footprints = [
        footprint for footprint in expressions(board, "footprint")
        if string_argument(footprint, 1) == footprint_name
    ]
    if not matching_footprints:
        raise ValueError(f"No footprints found for {footprint_name}")

    replacements = []
    for footprint in matching_footprints:
        properties = [
            item for item in expressions(footprint, "property")
            if len(item.children) > 1 and isinstance(item.children[1], tuple)
            and item.children[1][0].startswith('"')
        ]
        if target == "value":
            properties = [item for item in properties if string_argument(item, 1) == "Value"]
            if len(properties) != 1:
                raise ValueError("Expected exactly one Value property in each footprint")
            text_fields = [(properties[0], True)]
        else:
            text_fields = [(item, False) for item in properties]
            text_fields += [(item, True) for item in expressions(footprint, "fp_text")]

        for text_field, required in text_fields:
            size = font_size(text_field, required)
            if size:
                for token, dimension in zip(size, (width, height)):
                    replacements.append((token[1], token[2], dimension))
    for start, end, dimension in sorted(replacements, reverse=True):
        text = text[:start] + dimension + text[end:]
    return text, len(matching_footprints), len(replacements) // 2


def positive_size(value):
    try:
        number = Decimal(value)
        if not number.is_finite() or number <= 0:
            raise ValueError
    except (InvalidOperation, ValueError):
        raise argparse.ArgumentTypeError("size must be a positive finite number") from None
    return format(number, "f")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("board", type=Path, help="Path to the KiCad PCB file")
    parser.add_argument("--footprint", required=True, help="Exact library footprint name")
    parser.add_argument("--size", required=True, nargs=2, type=positive_size,
                        metavar=("WIDTH", "HEIGHT"), help="Text size in mm")
    parser.add_argument("--target", required=True, choices=("value", "properties"),
                        help="Value only, or all text properties and footprint text")
    arguments = parser.parse_args()
    try:
        board_text = arguments.board.read_bytes().decode("utf-8")
        updated_text, footprint_count, text_count = resize_board(
            board_text, arguments.footprint, *arguments.size, arguments.target
        )
        if updated_text != board_text:
            arguments.board.write_bytes(updated_text.encode("utf-8"))
    except (OSError, UnicodeError, ValueError) as error:
        parser.exit(1, f"Error: {error}\n")
    print(f"Resized {text_count} text fields on {footprint_count} footprints in {arguments.board}")


if __name__ == "__main__":
    main()
