#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
/usr/bin/ruby scripts/fetch_and_compute.rb
