"""Run Jarvis root tests without private inputs or real provider operations."""

import shutil
import subprocess
import sys
import tempfile
from pathlib import Path


def stage_root(repo: Path, destination: Path) -> Path:
    source = repo / "terraform/proxmox/jarvis"
    # Mirror the repo layout: the root reads the packer registry through
    # path.root/../../../packer, so staging keeps the terraform/ level.
    staged = destination / "terraform/proxmox/jarvis"
    tracked = subprocess.run(
        ["git", "ls-files", "-z", "--", "terraform/proxmox/jarvis"],
        cwd=repo, stdout=subprocess.PIPE, stderr=subprocess.PIPE, check=True,
    ).stdout
    for name in tracked.split(b"\0"):
        if not name:
            continue
        path = repo / name.decode(errors="surrogateescape")
        relative = path.relative_to(source)
        if not (
            (len(relative.parts) == 1 and (path.suffix == ".tf" or path.name == ".terraform.lock.hcl"))
            or relative.parts[0] in {"templates", "tests"}
        ):
            continue
        if path.is_symlink():
            raise OSError(f"Refusing a symlink in test inputs: {relative}")
        target = staged / relative
        target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(path, target)
    shutil.copyfile(staged / "tests/datastores.tf.fixture", staged / "mock_override.tf")
    (staged.parent / "modules").symlink_to(repo / "terraform/proxmox/modules", target_is_directory=True)
    # The registry lives at the Packer images root, outside the root. It is
    # a committed build artifact, so staging copies it instead of querying it.
    registry = destination / "packer/images/registry.json"
    registry.parent.mkdir(parents=True, exist_ok=True)
    shutil.copyfile(repo / "packer/images/registry.json", registry)
    return staged


def run_tests(repo: Path, args: list[str]) -> int:
    providers = repo / "terraform/proxmox/jarvis/.terraform/providers"
    if not providers.is_dir():
        raise FileNotFoundError("Run task tf:init once to install the root providers.")
    with tempfile.TemporaryDirectory(prefix="homelab-root-test-") as directory:
        staged = stage_root(repo, Path(directory))
        tofu = ["tofu", f"-chdir={staged}"]
        result = subprocess.run(
            [*tofu, "init", "-backend=false", "-input=false", f"-plugin-dir={providers}"],
            cwd=repo / "terraform/proxmox",
        )
        if result.returncode:
            return result.returncode
        return subprocess.run([*tofu, "test", *args], cwd=repo / "terraform/proxmox").returncode


def main(argv: list[str] | None = None) -> int:
    try:
        return run_tests(Path(__file__).resolve().parents[1], sys.argv[1:] if argv is None else argv)
    except subprocess.CalledProcessError as error:
        print(error.stderr.decode(errors="replace"), file=sys.stderr, end="")
        return error.returncode
    except OSError as error:
        print(f"Root tests failed: {error}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    sys.exit(main())
