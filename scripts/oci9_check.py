"""Run plan-only compatibility checks in an isolated copy with OCI 9.12.1."""
import argparse
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

repo = Path(__file__).resolve().parents[1]
parser = argparse.ArgumentParser()
parser.add_argument("--root", default=".")
args = parser.parse_args()
relative = (repo / args.root).resolve().relative_to(repo)


def run(directory, *args):
    print("+ tofu", *args, flush=True)
    subprocess.run(["tofu", *args], cwd=directory, check=True)


if relative == Path("."):
    subprocess.run([sys.executable, str(repo / "scripts/check_descriptions.py")], check=True)

run(repo / relative, "fmt", "-check", "-recursive")
scratch = repo / ".terraform"
scratch.mkdir(exist_ok=True)
with tempfile.TemporaryDirectory(prefix="oci9-plan-", dir=scratch) as temp:
    work = Path(temp) / repo.name
    shutil.copytree(repo, work, ignore=shutil.ignore_patterns(
        ".git", ".local", ".terraform", ".terraform.lock.hcl", "*.tfvars", "*.tfvars.json",
        "*.tfstate*", "*.tfplan", "*.plan", "*.key", "*.pem", "client-ssh.*", "*.log"
    ))
    root = work / relative
    (root / "ci_override.tf").write_text('''terraform {
  required_providers {
    oci = {
      source  = "oracle/oci"
      version = "= 9.12.1"
    }
  }
}
''')
    run(root, "init", "-backend=false", "-input=false")
    run(root, "validate")
    run(root, "test")
