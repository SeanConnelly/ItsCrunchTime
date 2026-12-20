#!/usr/bin/env python3
"""Load the solution's SCO definitions through SCO's REST APIs: the Scenario Analysis template, then the KPIs.

Runs inside the SCO container (python3 is in the image) against the instance's own web server.
A KPI that exists is replaced (PUT); a template that exists is kept. The run can be repeated.
Environment: SCO_URL (default http://localhost:52773), SCO_NAMESPACE (SC), SCO_USER, SCO_PASSWORD.
Usage: load-definitions.py <folder holding CrunchCo/Kpi/*.json and CrunchCo/Scenario/*-template.json>
"""
import base64
import glob
import json
import os
import sys
import urllib.error
import urllib.request

root = sys.argv[1]
base = "%s/api/%s" % (os.environ.get("SCO_URL", "http://localhost:52773"), os.environ.get("SCO_NAMESPACE", "SC"))
token = base64.b64encode(("%s:%s" % (os.environ["SCO_USER"], os.environ["SCO_PASSWORD"])).encode()).decode()


def call(method, url, body=None):
    request = urllib.request.Request(url, method=method, data=None if body is None else json.dumps(body).encode())
    request.add_header("Authorization", "Basic " + token)
    request.add_header("Content-Type", "application/json")
    try:
        with urllib.request.urlopen(request, timeout=120) as response:
            return response.status, response.read().decode("utf-8", "replace")
    except urllib.error.HTTPError as error:
        return error.code, error.read().decode("utf-8", "replace")


def load(kind, collection, definition, replace=True):
    name = definition["name"]
    exists = call("GET", "%s/%s" % (collection, name))[0] == 200
    if exists and not replace:
        print("ok   kept %s %s (it exists)" % (kind, name))
        return True
    status, text = call("PUT" if exists else "POST", "%s/%s" % (collection, name) if exists else collection, definition)
    ok = status < 300 and '"error' not in text
    print("%s %s %s %s -> %s%s" % ("ok  " if ok else "FAIL", "PUT " if exists else "POST", kind, name, status, "" if ok else " " + text[:300]))
    return ok


failed = 0
total = 0
for path in sorted(glob.glob(os.path.join(root, "CrunchCo", "Scenario", "*-template.json"))):
    total += 1
    with open(path, encoding="utf-8") as source:
        # SCO refuses to update a template's transformation (400), so an existing template is left as it is;
        # to load a changed one, delete it first (DELETE scsam/v1/templates/<name>)
        failed += not load("template", base + "/scsam/v1/templates", json.load(source), replace=False)
for path in sorted(glob.glob(os.path.join(root, "CrunchCo", "Kpi", "*.json"))):
    total += 1
    with open(path, encoding="utf-8") as source:
        definition = json.load(source)
    # to check the values before SCO raises issues: HR_ISSUES names the KPIs that may ("" = none); unset = all
    if "HR_ISSUES" in os.environ and definition["name"] not in os.environ["HR_ISSUES"].split(","):
        definition["issueKpi"] = False
    # SCO copies the KPI description into the issue (128 characters); a longer one makes its issue step fail
    if len(definition.get("description", "")) > 128:
        failed += 1
        print("FAIL KPI %s: description is longer than 128 characters; shorten it" % definition["name"])
        continue
    failed += not load("KPI", base + "/scbi/v1/kpi/definitions", definition)
print("load-definitions: %d of %d loaded" % (total - failed, total))
sys.exit(1 if failed else 0)
