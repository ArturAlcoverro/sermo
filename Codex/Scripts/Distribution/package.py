"""Build the drag-to-install disk image from a dedicated ad hoc release build."""

import hashlib
import json
from pathlib import Path
import plistlib
import subprocess
from tempfile import TemporaryDirectory

from dmgbuild import build_dmg


DIST = Path("build/Distribution")
PRODUCT = DIST / "DerivedData/Build/Products/Release/Sermo.app"
DMG = DIST / "Sermo-macOS-arm64.dmg"


def notices():
    """Bundle notices for the resolved Swift packages and vendored components."""
    root = Path("build/SourcePackages/checkouts")
    packages = {path.name.lower(): path for path in root.iterdir() if path.is_dir()}
    lock = Path("Sermo.xcodeproj/project.xcworkspace/xcshareddata/swiftpm/Package.resolved")
    sections = ["Sermo · Third-party notices", "codex-asr\n" + Path("build/codex-asr/LICENSE-MIT").read_text()]
    for pin in json.loads(lock.read_text())["pins"]:
        package = packages[pin["identity"]]
        files = [p for p in package.iterdir() if p.name.lower().startswith(("license", "notice")) and p.is_file()]
        if not any(p.name.lower().startswith("license") for p in files):
            raise RuntimeError(f"No license found for {package.name}")
        if package.name == "FluidAudio":
            files.extend(p for p in (package / "ThirdPartyLicenses").rglob("*") if p.is_file())
        if package.name == "mlx-swift":
            files.extend(p for p in (package / "Source/Cmlx").rglob("LICENSE*") if p.is_file())
        title = f"{package.name} {pin['state']['version']}\n{pin['location']}"
        sections.append(title + "\n\n" + "\n\n".join(
            f"{path.relative_to(package)}\n{path.read_text().strip()}" for path in sorted(files)
        ))
    return "\n\n".join(sections) + "\n"


def verify(app):
    contents = app / "Contents"
    metadata = plistlib.loads((contents / "Info.plist").read_bytes())
    if metadata["CFBundleIdentifier"] != "es.sermo.Codex":
        raise RuntimeError("Unexpected app bundle")
    for name in ("Sermo", "codex-asr"):
        binary = contents / "MacOS" / name
        subprocess.run(["lipo", binary, "-verify_arch", "arm64"], check=True)
        for link in subprocess.check_output(["otool", "-L", binary], text=True).splitlines()[1:]:
            if not link.strip().startswith(("/usr/lib/", "/System/Library/")):
                raise RuntimeError(f"Unexpected dependency in {name}: {link}")
    for path in app.rglob("*"):
        if path.name in {"auth.json", "history.json", ".env", "Signing.local.xcconfig"}:
            raise RuntimeError(f"Unexpected private file in app: {path.name}")
        if path.is_file() and bytes(Path.home()) + b"/" in path.read_bytes():
            raise RuntimeError(f"Local build path found in {path.name}")
    subprocess.run(["codesign", "--verify", "--deep", "--strict", app], check=True)
    return metadata["CFBundleShortVersionString"]


def main():
    with TemporaryDirectory(dir=DIST) as work:
        app = Path(work) / "Sermo.app"
        subprocess.run(["ditto", PRODUCT, app], check=True)
        resources = app / "Contents/Resources"
        (resources / "ThirdPartyNotices.txt").write_text(notices())
        # Remove debug paths and local symbols before signing the staged copy.
        executable = app / "Contents/MacOS/Sermo"
        subprocess.run(["codesign", "--remove-signature", executable], check=True)
        subprocess.run(["xcrun", "strip", "-S", "-x", executable], check=True)
        for component in (app / "Contents/MacOS/codex-asr", app):
            subprocess.run(["codesign", "--force", "--sign", "-", "--options", "runtime",
                            "--timestamp=none", component], check=True)
        version = verify(app)
        print(f"Packaging Sermo {version} for Apple silicon", flush=True)
        image = Path(work) / DMG.name
        build_dmg(str(image), "Sermo", settings={
            "format": "UDZO",
            "files": [str(app)],
            "symlinks": {"Applications": "/Applications"},
            "icon": str(resources / "Sermo.icns"),
            "background": str(DIST / "background.png"),
            "window_rect": ((220, 180), (560, 292)),
            "icon_locations": {"Sermo.app": (144, 119), "Applications": (416, 119)},
            "icon_size": 116,
            "text_size": 14,
        })
        subprocess.run(["hdiutil", "verify", "-quiet", image], check=True)
        image.replace(DMG)
    with DMG.open("rb") as stream:
        digest = hashlib.file_digest(stream, "sha256").hexdigest()
    DMG.with_suffix(".dmg.sha256").write_text(f"{digest}  {DMG.name}\n")
    print(f"{DMG}  SHA-256 {digest}")


if __name__ == "__main__":
    main()
