#!/usr/bin/env bash
set -o pipefail

# Run tailscale and capture its output and exit status
tailscale_output=$(/usr/bin/tailscale status --json 2>&1)
tailscale_status=$?
if [ $tailscale_status -ne 0 ]; then
  printf '%s\n' "$tailscale_output" >&2
  exit $tailscale_status
fi

# If tailscale returned nothing at all
if [ -z "$tailscale_output" ]; then
  printf 'tailscale returned no output\n' >&2
  exit 2
fi

# Run jq against the captured output and capture jq output/errors
matches=$(printf '%s' "$tailscale_output" | jq '.Peer[]
      | select(.KeyExpiry != null)
      | select(          (.KeyExpiry | fromdateiso8601) <= (now + 7*24*60*60)
        )
      | { HostName, DNSName, KeyExpiry }' 2>&1)
jq_status=$?
if [ $jq_status -ne 0 ]; then
  printf '%s\n' "$matches" >&2
  exit $jq_status
fi

# If jq produced any matches, print them and exit non-zero
if [ -n "$matches" ]; then
  printf 'Keys expired or expiring within 7 days:\n' >&2
  printf '%s\n' "$matches" >&2
  exit 1
fi

exit 0
