"""leStats' data updater: checks the guide data against WoWSims Forever on your own PC.

Double-click tools\\update_data.cmd (Windows), or run: python3 tools/update_data.py

It asks before each change. In order, it:

1. Gets the latest leStats from GitHub (git pull), so you check what's there.
2. Reads each spec's stat caps from the WoWSims Forever sim (github.com/wowsims/forever, the
   ui/specs/<class>/<spec>/spec.ts files) and lists where they differ from the targets in
   tools/guides.json. It changes nothing there: the guides' numbers are the defaults (the
   owner's rule), and Wowhead can't be read by a script, so ask Claude to "check the guides"
   when something here looks off, or the guides are old.
3. Rebuilds leStats/Data/Guides.lua from tools/guides.json (tools/gen_data.py).
4. Runs the tests (it can install lupa, the one thing they need, into .venv).
5. Commits and pushes, if anything changed and you say so, and can install it into the game.

Needs Python 3 and git, nothing else.
"""
import datetime
import hashlib
import json
import os
import pathlib
import re
import shutil
import subprocess
import sys
import urllib.request

ROOT = pathlib.Path(__file__).resolve().parent.parent
TOOLS = ROOT / "tools"
GUIDES = TOOLS / "guides.json"
sys.path.insert(0, str(TOOLS))

LINE = "=" * 78
STEP, STEPS = 0, 0

# WoWSims Forever's spec pages, and the leStats profiles each one covers (healers have no caps).
WOWSIMS = "https://raw.githubusercontent.com/wowsims/forever/master/ui/specs/{}/spec.ts"
WOWSIMS_SPECS = {
    "warrior/dps": ["warrior_arms", "warrior_fury"],
    "warrior/protection": ["warrior_protection"],
    "rogue/dps": ["rogue_assassination", "rogue_combat", "rogue_subtlety"],
    "hunter/dps": ["hunter_beast_mastery", "hunter_marksmanship", "hunter_survival"],
    "mage/dps": ["mage_arcane", "mage_fire", "mage_frost"],
    "warlock/dps": ["warlock_affliction", "warlock_demonology", "warlock_destruction"],
    "priest/dps": ["priest_shadow"],
    "druid/balance": ["druid_balance"],
    "druid/feralcat": ["druid_feral_cat"],
    "druid/feralbear": ["druid_feral_bear"],
    "shaman/elemental": ["shaman_elemental"],
    "shaman/enhancement": ["shaman_enhancement"],
    "paladin/retribution": ["paladin_retribution"],
    "paladin/protection": ["paladin_protection"],
}
GUIDES_OLD_DAYS = 30  # guides read longer ago than this are worth reading again

# Output and questions, in revtunnel's style --------------------------------------------------

def say(*lines):
    for line in lines:
        print(f"    {line}")


def dim(*lines):
    for line in lines:
        print(f"    \033[2m{line}\033[0m")


def ok(text):
    print(f"    \033[32m[ok]\033[0m   {text}")


def warn(text):
    print(f"    \033[33m[!]\033[0m    {text}")


def bad(text):
    print(f"    \033[31m[x]\033[0m    {text}")


def step(title, *details):
    global STEP
    STEP += 1
    print(f"\n\033[36mStep {STEP} of {STEPS}: {title}\033[0m")
    dim(*details)


def banner(title, *lines):
    print(f"\n\033[33m{LINE}\n  {title}\n{LINE}\033[0m")
    for line in lines:
        print(f"  {line}")
    print(f"\033[33m{LINE}\033[0m")


def ask(question, default):
    answer = input(f"    {question} [{default}]: ").strip()
    return answer or default


def ask_yn(question, default=False):
    hint = "Y/n" if default else "y/N"
    while True:
        answer = input(f"    {question} [{hint}]: ").strip().lower()
        if answer in ("y", "yes"):
            return True
        if answer in ("n", "no"):
            return False
        if answer == "":
            return default


def counted(n, word):
    """"1 spec", "2 specs"."""
    return f"{n} {word}{'' if n == 1 else 's'}"


# WoWSims' caps ----------------------------------------------------------------------------------

def stat_line(stat):
    """The leStats line a WoWSims pseudo-stat caps, or None."""
    if stat == "PseudoStatMeleeHitPercent":
        return "hit"
    if stat == "PseudoStatExpertisePercent":
        return "expertise"
    if stat == "PseudoStatRangedHitPercent":
        return "rangedHit"
    if stat == "PseudoStatSpellHitPercent" or stat.startswith("PseudoStatSchoolHitPercent"):
        return "spellHit"
    if stat == "PseudoStatReducedCritTakenPercent":
        return "defense"
    return None


def parse_caps(text):
    """A spec.ts's caps as {line: value} in leStats' units: its fixed caps (withPseudoStat) and the
    first breakpoint of each soft cap (fromPseudoStat ... breakpoints: [...]). Crit taken off a
    boss becomes Defense: 300 at 60, and 0.04% a point (5.6% is 440)."""
    found = []
    for stat, value in re.findall(r"withPseudoStat\(PseudoStat\.(\w+),\s*([0-9.]+)\)", text):
        found.append((stat, float(value)))
    for stat, points in re.findall(r"fromPseudoStat\(PseudoStat\.(\w+).*?breakpoints:\s*\[([^\]]*)\]", text, re.S):
        first = points.split(",")[0].strip()
        if first:
            found.append((stat, float(first)))
    caps = {}
    for stat, value in found:
        line = stat_line(stat)
        if line == "defense":
            value = round(300 + value / 0.04)
        if line and line not in caps:
            caps[line] = value
    return caps


def compare(guides, caps_by_spec):
    """Where WoWSims' caps and guides.json's targets differ: a list of (profile name, line, the
    guide's number or None, WoWSims')."""
    out = []
    for spec, keys in WOWSIMS_SPECS.items():
        caps = caps_by_spec.get(spec) or {}
        for key in keys:
            profile = guides["profiles"][key]
            lines = {l["key"]: l for l in profile["lines"]}
            for line, cap in sorted(caps.items()):
                if line not in lines:
                    continue
                target = lines[line].get("target")
                if target is None or abs(target - cap) > 0.01:
                    out.append((profile["name"], line, target, cap))
    return out


def fetch(spec):
    req = urllib.request.Request(WOWSIMS.format(spec), headers={"User-Agent": "leStats-data-tool"})
    with urllib.request.urlopen(req, timeout=60) as r:
        return r.read().decode("utf-8", errors="replace")


# Git, the venv ----------------------------------------------------------------------------------

def git(*args, quiet=False):
    """Runs git in the repo; returns (exit code, output)."""
    r = subprocess.run(["git", "-C", str(ROOT), *args], capture_output=True, text=True)
    out = (r.stdout + r.stderr).strip("\n")
    if not quiet and out:
        for line in out.splitlines():
            dim(line)
    return r.returncode, out


def file_hash(path):
    return hashlib.sha256(path.read_bytes()).hexdigest() if path.exists() else None


def venv_python():
    win = ROOT / ".venv" / "Scripts" / "python.exe"
    return win if win.exists() else ROOT / ".venv" / "bin" / "python"


def has_lupa(python):
    return python.exists() and subprocess.run([str(python), "-c", "import lupa"], capture_output=True).returncode == 0


# The steps ----------------------------------------------------------------------------------------

def show_status():
    guides = json.loads(GUIDES.read_text(encoding="utf-8"))
    reads = sorted(p["guide"]["read"] for p in guides["profiles"].values())
    say(f"tools/guides.json: {counted(len(guides['profiles']), 'spec')}, guides read {reads[0]}"
        + (f" to {reads[-1]}" if reads[-1] != reads[0] else ""))
    age = (datetime.date.today() - datetime.date.fromisoformat(reads[0])).days
    if age > GUIDES_OLD_DAYS:
        warn(f"The oldest was read {age} days ago: ask Claude to check the guides again.")


def get_latest(choice):
    step("Get the latest leStats from GitHub",
         "So you check what's there. Only what's pushed comes down.")
    if not shutil.which("git"):
        warn("git isn't installed, so this step is skipped.")
        return True
    before = file_hash(pathlib.Path(__file__))
    code, out = git("pull", "--ff-only")
    if code != 0:
        bad("git pull failed (see above).")
        # The usual reason: GitHub's history was rewritten, so this copy's last commit isn't in it
        # (merge-base exits 1 then, 128 when it can't tell).
        git("fetch", "origin", "--tags", "--force", quiet=True)
        if subprocess.run(["git", "-C", str(ROOT), "merge-base", "--is-ancestor", "HEAD", "@{u}"],
                          capture_output=True).returncode == 1:
            say("This copy and GitHub have different histories, usually because GitHub's was rewritten.",
                "To move this copy onto GitHub's, run these two commands, then this script again.",
                "They throw away commits and edits made in this copy that aren't on GitHub.",
                f'  git -C "{ROOT}" fetch origin --tags --force',
                f'  git -C "{ROOT}" reset --hard origin/main')
        return ask_yn("Carry on with this copy anyway?")
    ok("Up to date with GitHub.")
    if file_hash(pathlib.Path(__file__)) != before:
        say("This script was updated: starting the new one.")
        sys.exit(subprocess.call([sys.executable, str(pathlib.Path(__file__)), "--pulled", choice]))
    return True


def check_wowsims():
    step("Compare the targets with WoWSims Forever",
         "Each spec's caps from the sim's own spec pages, against tools/guides.json. Nothing is",
         "changed: the guides' numbers are the defaults.")
    caps = {}
    for spec in WOWSIMS_SPECS:
        try:
            caps[spec] = parse_caps(fetch(spec))
        except Exception as e:
            warn(f"Couldn't read WoWSims' {spec}: {e}")
    if not caps:
        bad("Couldn't reach WoWSims at all; carrying on without the comparison.")
        return True
    guides = json.loads(GUIDES.read_text(encoding="utf-8"))
    differences = compare(guides, caps)
    if not differences:
        ok(f"The guides' targets match WoWSims' caps for all {counted(len(caps), 'spec page')}.")
        return True
    say("Where they differ (the readout uses the guide's number; with none, the maths' cap):")
    for name, line, target, cap in differences:
        dim(f"  {name}, {line}: the guide {'none' if target is None else f'{target:g}'}, WoWSims {cap:g}")
    say("If a guide's number looks wrong, ask Claude to check that guide (only /forever/ pages).")
    return True


def rebuild():
    import gen_data
    step("Rebuild leStats' guide data", "Writes leStats/Data/Guides.lua from tools/guides.json.")
    try:
        data = json.loads(GUIDES.read_text(encoding="utf-8"))
        gen_data.check(data)
        text = gen_data.render(data)
    except (SystemExit, ValueError) as e:
        bad(f"tools/guides.json: {e}")
        return False
    gen_data.OUT.parent.mkdir(parents=True, exist_ok=True)
    gen_data.OUT.write_text(text, encoding="utf-8")
    ok(f"Wrote leStats/Data/Guides.lua: {counted(len(data['profiles']), 'spec')}.")
    return True


def run_tests():
    step("Check it", "leStats' tests load the addon with the data into a fake game client.")
    python = venv_python()
    if not has_lupa(python):
        say("The tests need lupa (Lua for Python), in a .venv folder here (a few MB).")
        if not ask_yn("Set that up now?", default=True):
            warn("Tests skipped.")
            return None
        subprocess.run([sys.executable, "-m", "venv", str(ROOT / ".venv")])
        python = venv_python()
        subprocess.run([str(python), "-m", "pip", "install", "--quiet", "lupa"])
        if not has_lupa(python):
            bad("Couldn't install lupa (a very new Python may not have it yet), so the tests are skipped.")
            return None
    r = subprocess.run([str(python), str(ROOT / "tests" / "run_tests.py")], capture_output=True, text=True)
    for line in (r.stdout + r.stderr).strip().splitlines()[-15:]:
        dim(line)
    if r.returncode == 0:
        ok("The tests pass.")
        return True
    bad("The tests fail (see above).")
    return False


def save(tested):
    step("Save it", "Commit the rebuilt data and push it to GitHub, if anything changed.")
    if not shutil.which("git"):
        warn("git isn't installed: the rebuilt file is leStats/Data/Guides.lua.")
        return
    _, changes = git("status", "--porcelain", "--", "leStats/Data", "tools/guides.json", quiet=True)
    if not changes:
        ok("Nothing changed: the data was already up to date.")
        return
    for line in changes.splitlines():
        dim(line)
    if tested is False:
        warn("The tests failed, so committing isn't offered. Undo with: git checkout -- leStats/Data tools/guides.json")
        return
    if tested is None and not ask_yn("The tests didn't run. Commit anyway?"):
        return
    if ask_yn("Commit the rebuilt data?", default=True):
        code, _ = git("add", "--", "leStats/Data", "tools/guides.json")
        if code == 0:
            code, _ = git("commit", "-m", "Rebuild the guide data")
        if code != 0:
            bad("The commit failed (see above).")
            return
        ok("Committed.")
        if ask_yn("Push it to GitHub?", default=True):
            code, _ = git("push")
            if code == 0:
                ok("Pushed.")
            else:
                bad("The push failed (see above).")


def install():
    script = TOOLS / "install_forever.cmd"
    if os.name != "nt" or not script.exists():
        return
    if ask_yn("Install it into the game now (tools\\install_forever.cmd)?", default=True):
        subprocess.call(["cmd", "/c", str(script)])


def main():
    global STEPS
    if os.name == "nt":
        os.system("")  # turns on colours in the Windows console
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(errors="replace")
    print("\033[36mleStats update_data - check the guide data against WoWSims Forever\033[0m")
    # After a pull that changed this script, the new one is started with --pulled and the choice.
    pulled = sys.argv[1:2] == ["--pulled"]
    print()
    show_status()
    if pulled and sys.argv[2:3]:
        choice = sys.argv[2]
    else:
        print()
        say("What would you like to do?")
        say("  1  Update everything: get the latest, compare with WoWSims, rebuild and test")
        say("  2  The same without WoWSims (offline)")
        say("  3  Nothing (quit)")
        choice = ask("Choice", "1")
    if choice not in ("1", "2"):
        return
    STEPS = (5 if choice == "1" else 4) - (1 if pulled else 0)
    if not pulled and not get_latest(choice):
        return
    if choice == "1":
        check_wowsims()
    if not rebuild():
        return
    tested = run_tests()
    save(tested)
    if tested is not False:
        install()
    banner("DONE", "leStats' guide data is built and checked.",
           "Run this again after a WoWSims or Forever update; ask Claude to check the guides when they're old.")


if __name__ == "__main__":
    try:
        main()
    except KeyboardInterrupt:
        print()
        warn("Stopped.")
        sys.exit(1)
