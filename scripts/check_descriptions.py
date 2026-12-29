"""Check root .tf files without initializing OpenTofu or loading providers."""
from pathlib import Path
import re
import sys


# Scan HCL tokens, keeping quoted strings and heredocs intact so their braces
# cannot change nesting. OpenTofu's validate step handles full HCL syntax.
TOKEN = re.compile(
    r'#[^\n]*|//[^\n]*|/\*.*?\*/|"(?:\\.|[^"\\])*"'
    r'|<<-?(?P<marker>[\w-]+)\s*?\n.*?^[ \t]*(?P=marker)[ \t]*$'
    r'|[\w-]+|[^\s]', re.MULTILINE | re.DOTALL
)


def missing_descriptions(root):
    for path in sorted(root.glob("*.tf")):
        tokens = [m[0] for m in TOKEN.finditer(path.read_text(encoding="utf-8"))
                  if not m[0].startswith(("#", "//", "/*"))]
        depth = 0
        block = None
        for i, token in enumerate(tokens):
            if token == "{":
                if depth == 0 and i >= 2 and tokens[i - 2] in ("variable", "output"):
                    block = f"{tokens[i - 2]} {tokens[i - 1]}"
                depth += 1
            elif token == "}":
                depth -= 1
                if depth == 0 and block:
                    yield f"{path.name}: {block}"
                    block = None
            elif block and depth == 1 and tokens[i:i + 2] == ["description", "="]:
                value = tokens[i + 2]
                if value.startswith("<<"):
                    value = "\n".join(value.splitlines()[1:-1])
                elif value.startswith('"'):
                    value = re.sub(r'\\[nrt]', ' ', value[1:-1])
                else:
                    continue
                if value.strip():
                    block = None


if __name__ == "__main__":
    root = Path(sys.argv[1]) if len(sys.argv) > 1 else Path(__file__).resolve().parents[1]
    if not root.is_dir():
        sys.exit(f"Module directory does not exist: {root}")
    missing = list(missing_descriptions(root))
    if missing:
        sys.exit("Missing or blank descriptions:\n" + "\n".join(missing))
    print("All root variables and outputs have descriptions.")
