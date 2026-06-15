#!/usr/bin/env bash
set -eu
git mv src/auth.py src/authentication.py
git commit -q -m "rename auth.py to authentication.py"
