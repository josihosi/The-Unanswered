"""Export only allowlisted, separately reviewed community examples.

This tool accepts a separate sanitized projection. It never reads archive files,
private provider records, benchmark artifacts or exact training checkpoints.
"""
import argparse
import hashlib
import json
from pathlib import Path
import re

APPROVAL_FIELDS = {"schema","approved","status"}
ENTRY_FIELDS = {"row_id","projection_sha256","wording_permission","target_permission","release_review"}
ROW_FIELDS = {"row_id","wish","steps"}
STEP_FIELDS = {"call","public_result","supervise"}
CALL_FIELDS = {"name","arguments"}
PERMISSION = "cleared_for_public_redistribution"
SECRET = re.compile(
    r"(?i)(?:\b(?:sk-(?:or-v1-|proj-|live-|test-)?[a-z0-9_-]{12,}|gh[pousr]_[a-z0-9_-]{15,}"
    r"|github_pat_[a-z0-9_]{15,}|akia[0-9a-z]{16}|bearer\s+[a-z0-9._-]{12,}"
    r"|gen-[0-9]{7,}-[a-z0-9_-]{6,})\b|-----BEGIN [A-Z ]*PRIVATE KEY-----"
    r"|\b(?:libfile_fde3_|file_[a-z0-9]{12,})|(?:/workspace/|/home/[^\s/]+/|[A-Z]:\\Users\\)"
    r"|\b(?:[a-f0-9]{40}|[a-f0-9]{64})\b|\b[\w.+-]+@[\w.-]+\.[a-z]{2,}\b)"
)
FORBIDDEN_KEY = re.compile(r"(?i)(?:api_?key|credential|password|secret|authorization|account_id|email|"
                           r"ip_address|provider_logs?|training_fingerprint|benchmark|sealed|raw_response|raw_request)")

def fail_if(test,msg):
    if test:
        raise ValueError(msg)

def canonical(value):
    return json.dumps(value,sort_keys=True,separators=(",",":"),ensure_ascii=False,allow_nan=False).encode()

def sha(value):
    return hashlib.sha256(value).hexdigest()

def scan(value):
    if isinstance(value,dict):
        for key,v in value.items():
            fail_if(FORBIDDEN_KEY.search(key) is not None,"forbidden payload key")
            scan(key)
            scan(v)
    elif isinstance(value,list):
        for v in value:
            scan(v)
    elif isinstance(value,str):
        fail_if(SECRET.search(value) is not None,"restricted or secret-like value")

def load_unique(text):
    def pairs(items):
        obj={}
        for k,v in items:
            fail_if(k in obj,"duplicate JSON key")
            obj[k]=v
        return obj
    return json.loads(text,object_pairs_hook=pairs,
                      parse_constant=lambda _: (_ for _ in ()).throw(ValueError("nonfinite JSON")))

def transform(approvals, stream):
    fail_if(set(approvals)!=APPROVAL_FIELDS or approvals["schema"]!="community-review-allowlist-v1"
            or approvals["status"]!="exact_projection_reviewed" or type(approvals["approved"]) is not list,"wrong approval schema")
    eligible={}
    for entry in approvals["approved"]:
        fail_if(type(entry) is not dict or set(entry)!=ENTRY_FIELDS,"unexpected review fields")
        k=entry["row_id"]
        fail_if(not isinstance(k,str) or not re.fullmatch(r"public-[a-z0-9-]{1,40}",k) or k in eligible,
                "approval ID invalid or repeated")
        fail_if(entry["wording_permission"]!=PERMISSION or entry["target_permission"]!=PERMISSION
                or entry["release_review"]!="rights_secret_overlap_pass","permission or release review absent")
        fail_if(not isinstance(entry["projection_sha256"],str) or not re.fullmatch(r"[0-9a-f]{64}",entry["projection_sha256"]),
                "invalid approved projection hash")
        eligible[k]=entry["projection_sha256"]
    safe={}
    for line in stream:
        row=load_unique(line)
        fail_if(type(row) is not dict or set(row)!=ROW_FIELDS,"unexpected row fields")
        k=row["row_id"]
        fail_if(type(k) is not str or k not in eligible or k in safe,"unapproved or repeated projection")
        fail_if(type(row["wish"]) is not str or not 0<len(row["wish"])<=400,"invalid wish")
        fail_if(type(row["steps"]) is not list or not 1<=len(row["steps"])<=20,"invalid steps")
        for step in row["steps"]:
            fail_if(type(step) is not dict or set(step)!=STEP_FIELDS or type(step["supervise"]) is not bool
                    or type(step["public_result"]) is not dict,"unexpected step fields")
            call=step["call"]
            fail_if(type(call) is not dict or set(call)!=CALL_FIELDS,"unexpected call fields")
            fail_if(type(call["name"]) is not str or not re.fullmatch(r"[a-z][a-z_0-9]{0,29}",call["name"])
                    or type(call["arguments"]) is not dict,"invalid call type")
        scan(row)
        blob=canonical(row)
        fail_if(sha(blob)!=eligible[k],"row does not match approved projection")
        safe[k]=blob+b"\n"
    fail_if(set(safe)!=set(eligible),"allowlist and sanitized input differ")
    return b"".join(safe[k] for k in sorted(safe))

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("--allowlist",type=Path,required=True)
    p.add_argument("--allowlist-sha256",required=True)
    p.add_argument("--projections",type=Path,required=True)
    p.add_argument("--output",type=Path,required=True)
    args=p.parse_args()
    try:
        approval=args.allowlist.read_bytes()
        fail_if(sha(approval)!=args.allowlist_sha256,"unexpected allowlist bytes")
        with args.projections.open(encoding="utf-8") as source:
            result=transform(load_unique(approval),source)
        with args.output.open("xb") as out:
            out.write(result)
    except (OSError, KeyError, TypeError, ValueError) as exc:
        p.exit(2,f"Export rejected: {exc}\n")
    print(json.dumps({"rows":result.count(b"\n"),"sha256":sha(result)},sort_keys=True))

if __name__=="__main__":
    main()
