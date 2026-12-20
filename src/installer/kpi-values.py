#!/usr/bin/env python3
"""Print the current value of each KPI defined in <folder>/CrunchCo/Kpi, read through SCO's REST API."""
import base64
import glob
import json
import os
import sys
import urllib.request

base = "%s/api/%s/scbi/v1/kpi/values/" % (os.environ.get("SCO_URL", "http://localhost:52773"), os.environ.get("SCO_NAMESPACE", "SC"))
token = base64.b64encode(("%s:%s" % (os.environ["SCO_USER"], os.environ["SCO_PASSWORD"])).encode()).decode()
for path in sorted(glob.glob(os.path.join(sys.argv[1], "CrunchCo", "Kpi", "*.json"))):
    with open(path, encoding="utf-8") as source:
        name = json.load(source)["name"]
    request = urllib.request.Request(base + name)
    request.add_header("Authorization", "Basic " + token)
    with urllib.request.urlopen(request, timeout=120) as response:
        print("KPI", name, response.read().decode("utf-8", "replace")[:200])
