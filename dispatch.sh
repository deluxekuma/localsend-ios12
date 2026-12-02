set -euo pipefail
tok=$(git -C /workspace/DXlist remote get-url origin | sed -E 's#https://([^@]+)@github.com.*#\1#')
repo=deluxekuma/localsend-ios12
echo "[*] dispatching workflow"
curl -sf -X POST -H "Authorization: token $tok" -H "Accept: application/vnd.github+json" \
  -d '{"ref":"main","inputs":{"tag":"v1.17.0"}}' \
  "https://api.github.com/repos/$repo/actions/workflows/build-ios12.yml/dispatches"
echo "[*] dispatched, waiting for run id"
rid=""
for i in $(seq 1 30); do
  sleep 5
  rid=$(curl -sf -H "Authorization: token $tok" "https://api.github.com/repos/$repo/actions/runs?event=workflow_dispatch&per_page=1" | python3 -c "import sys,json;d=json.load(sys.stdin);runs=d.get('workflow_runs') or [];print(runs[0]['id'] if runs else '')")
  [ -n "$rid" ] && break
done
[ -n "$rid" ] || { echo "!! no run started"; exit 1; }
echo "[*] run id: $rid"
for i in $(seq 1 120); do
  sleep 20
  st=$(curl -sf -H "Authorization: token $tok" "https://api.github.com/repos/$repo/actions/runs/$rid" | python3 -c "import sys,json;d=json.load(sys.stdin);print(d['status'],d.get('conclusion'))")
  echo "[*] $st"
  case "$st" in
    completed*) break;;
  esac
done
con=$(echo "$st" | awk '{print $2}')
if [ "$con" != "success" ]; then
  echo "[!] run failed: $st"
  curl -sf -H "Authorization: token $tok" "https://api.github.com/repos/$repo/actions/runs/$rid/jobs" | python3 -c "
import sys,json
d=json.load(sys.stdin)
for j in d.get('jobs',[]):
    print('JOB',j['name'],j['conclusion'])
    for s in j.get('steps',[]):
        print('  ',s['conclusion'],s['name'])
"
  exit 1
fi
echo "[*] run succeeded, downloading artifact"
art=$(curl -sf -H "Authorization: token $tok" "https://api.github.com/repos/$repo/actions/runs/$rid/artifacts" | python3 -c "import sys,json;d=json.load(sys.stdin);print(d['artifacts'][0]['archive_download_url'] if d.get('artifacts') else '')")
[ -n "$art" ] || { echo "!! no artifact"; exit 1; }
cd /root/localsend-ios12-build
curl -sfL -H "Authorization: token $tok" -o artifact.zip "$art"
unzip -o -q artifact.zip -d out
ls -lh out
