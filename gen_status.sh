#!/bin/zsh
# 生成 iARK 页面状态数据
OUTPUT_PATH="$(cd "$(dirname "$0")" && pwd)/status.json"

python3 - "$OUTPUT_PATH" << 'PYEOF'
import json, os, glob, subprocess, time, sys

sessions_dir = os.path.expanduser('~/.openclaw/agents/main/sessions/')
total_input = 0
total_output = 0
total_cost = 0.0
msg_count = 0

for f in glob.glob(sessions_dir + '*.jsonl'):
    try:
        with open(f) as fp:
            for line in fp:
                line = line.strip()
                if 'totalTokens' not in line: continue
                d = json.loads(line)
                def find_usage(obj):
                    global total_input, total_output, total_cost, msg_count
                    if isinstance(obj, dict):
                        if 'totalTokens' in obj:
                            total_input += obj.get('input', 0) or 0
                            total_output += obj.get('output', 0) or 0
                            cost = obj.get('cost', {})
                            if isinstance(cost, dict):
                                total_cost += cost.get('total', 0) or 0
                            msg_count += 1
                            return
                        for v in obj.values():
                            find_usage(v)
                    elif isinstance(obj, list):
                        for v in obj:
                            find_usage(v)
                find_usage(d)
    except:
        pass

gw_ok = False
try:
    r = subprocess.run(['curl','-s','-o','/dev/null','-w','%{http_code}','http://127.0.0.1:18789/health'],
                       capture_output=True, text=True, timeout=2)
    gw_ok = r.stdout.strip() == '200'
except:
    pass

session_count = len(glob.glob(sessions_dir + '*.jsonl'))

result = {
    "updated": int(time.time()),
    "gateway": "online" if gw_ok else "offline",
    "sessions": session_count,
    "messages": msg_count,
    "tokens": {
        "input": total_input,
        "output": total_output,
        "total": total_input + total_output
    },
    "cost": round(total_cost, 4)
}

output_path = sys.argv[1] if len(sys.argv) > 1 else '/tmp/iark_status.json'
with open(output_path, 'w') as f:
    json.dump(result, f, indent=2)
print(f"OK: {output_path}")
PYEOF
