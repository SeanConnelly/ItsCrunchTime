#!/bin/bash
# Exit 0 when IRIS answers in namespace SC.
printf 'write "hr-ready",!\nhalt\n' | iris session IRIS -U SC 2>/dev/null | grep -q hr-ready
