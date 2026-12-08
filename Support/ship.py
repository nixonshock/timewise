import json
import re
import subprocess
import sys
import time
import urllib.error
import urllib.request

REPO = "nixonshock/timewise"
TAG = sys.argv[1]
WORKDIR = "/home/apple/timewise"

cred = open("/home/apple/.git-credentials").read()
match = re.search(r"https://([^:]+):([^@]+)@github\.com", cred)
if not match:
    raise SystemExit("no github credential found")
TOKEN = match.group(2)


def api(path, method="GET", data=None):
    req = urllib.request.Request(
        f"https://api.github.com/repos/{REPO}{path}",
        method=method,
        data=json.dumps(data).encode() if data else None,
        headers={
            "Authorization": f"token {TOKEN}",
            "Accept": "application/vnd.github+json",
            "Content-Type": "application/json",
        },
    )
    try:
        with urllib.request.urlopen(req) as r:
            return json.loads(r.read().decode() or "{}")
    except urllib.error.HTTPError as e:
        return {"error": e.code}


def find_run(sha, branch):
    for r in api("/actions/runs?per_page=20").get("workflow_runs", []):
        if r["head_sha"] == sha and r["head_branch"] == branch:
            return r
    return None


def wait_done(sha, branch, label, max_wait=3600):
    start = time.time()
    while time.time() - start < max_wait:
        r = find_run(sha, branch)
        if r and r["status"] == "completed":
            print(f"{time.strftime('%H:%M:%S')} {label} {r['id']} -> {r['conclusion']}", flush=True)
            return r
        time.sleep(20)
    print(f"{label}: timeout", flush=True)
    return None


def ensure_success(sha, branch, label, attempts=8):
    for attempt in range(1, attempts + 1):
        run = wait_done(sha, branch, f"{label} try{attempt}")
        if not run:
            return None
        if run["conclusion"] == "success":
            return run
        jobs = [j.get("conclusion") for j in api(f"/actions/runs/{run['id']}/jobs").get("jobs", [])]
        preempted = run["conclusion"] == "cancelled" or (jobs and all(j in ("cancelled", "skipped", None) for j in jobs))
        print(f"  jobs={jobs} preempted={preempted}", flush=True)
        if not preempted:
            print(f"{label}: real failure — stopping", flush=True)
            return run
        api(f"/actions/runs/{run['id']}/rerun", method="POST")
        print(f"  rerun requested for {run['id']}", flush=True)
        time.sleep(45)
    return None


sha = subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=WORKDIR, text=True).strip()
print("sha", sha, "tag", TAG, flush=True)

if not ensure_success(sha, "main", "build"):
    print("MAIN_BUILD_FAILED", flush=True)
    raise SystemExit(1)

subprocess.run(["git", "tag", "-f", TAG, sha], cwd=WORKDIR, check=True)
subprocess.run(
    ["git", "push", "-f", f"https://x-access-token:{TOKEN}@github.com/{REPO}.git", TAG],
    cwd=WORKDIR, check=True,
)
print("TAGGED", TAG, flush=True)

if not ensure_success(sha, TAG, "release-run"):
    print("RELEASE_RUN_FAILED", flush=True)
    raise SystemExit(1)

for _ in range(90):
    rel = api(f"/releases/tags/{TAG}")
    if "error" not in rel:
        assets = rel.get("assets", [])
        state = ",".join(f"{a['name']}:{a['size']}:{a['state']}" for a in assets)
        print(time.strftime("%H:%M:%S"), "ASSETS", state or "none", flush=True)
        if len(assets) >= 2 and all(a["state"] == "uploaded" for a in assets):
            print("RELEASE_READY", flush=True)
            break
    else:
        print(time.strftime("%H:%M:%S"), "release", rel.get("error"), flush=True)
    time.sleep(20)
