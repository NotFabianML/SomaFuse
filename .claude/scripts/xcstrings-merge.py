import json, subprocess, sys

path = sys.argv[1] if len(sys.argv) > 1 else "App/Localizable.xcstrings"

def load(ref):
    return json.loads(subprocess.run(["git", "show", f"{ref}:{path}"], capture_output=True, text=True, check=True).stdout)

base_ref = subprocess.run(["git", "merge-base", "HEAD", "MERGE_HEAD"], capture_output=True, text=True, check=True).stdout.strip()
base, ours, theirs = load(base_ref), load("HEAD"), load("MERGE_HEAD")
merged = dict(theirs["strings"])
for key in set(base["strings"]) | set(ours["strings"]):
    in_base, in_ours = key in base["strings"], key in ours["strings"]
    if in_ours and (not in_base or ours["strings"][key] != base["strings"][key]):
        merged[key] = ours["strings"][key]
    elif in_base and not in_ours and theirs["strings"].get(key) == base["strings"][key]:
        merged.pop(key, None)
theirs["strings"] = dict(sorted(merged.items()))
with open(path, "w") as handle:
    json.dump(theirs, handle, ensure_ascii=False, indent=2, separators=(",", " : "))
    handle.write("\n")
