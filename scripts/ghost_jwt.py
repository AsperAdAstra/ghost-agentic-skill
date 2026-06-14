#!/usr/bin/env python3
"""Generate a short-lived Ghost Admin API JWT."""

import argparse
import json
import os
import sys
import time

import jwt


def parse_key(api_key):
    if ":" not in api_key:
        raise ValueError("GHOST_API_KEY must be formatted as id:secret")
    key_id, secret = api_key.split(":", 1)
    if not key_id or not secret:
        raise ValueError("GHOST_API_KEY must include both id and secret")
    try:
        secret_bytes = bytes.fromhex(secret)
    except ValueError as exc:
        raise ValueError("GHOST_API_KEY secret must be hex") from exc
    return key_id, secret_bytes


def build_token(api_key, lifetime):
    key_id, secret = parse_key(api_key)
    now = int(time.time())
    payload = {
        "iat": now,
        "exp": now + lifetime,
        "aud": "/admin/",
    }
    headers = {
        "alg": "HS256",
        "typ": "JWT",
        "kid": key_id,
    }
    token = jwt.encode(payload, secret, algorithm="HS256", headers=headers)
    return token, key_id, payload


def main():
    parser = argparse.ArgumentParser(description="Generate a Ghost Admin API JWT")
    parser.add_argument("--api-key", default=os.environ.get("GHOST_API_KEY"))
    parser.add_argument("--lifetime", type=int, default=300)
    parser.add_argument("--json", action="store_true", help="print token metadata as JSON")
    args = parser.parse_args()

    if not args.api_key:
        print("ghost_jwt: GHOST_API_KEY is required", file=sys.stderr)
        return 2
    if args.lifetime < 1 or args.lifetime > 300:
        print("ghost_jwt: lifetime must be between 1 and 300 seconds", file=sys.stderr)
        return 2

    try:
        token, key_id, payload = build_token(args.api_key, args.lifetime)
    except ValueError as exc:
        print(f"ghost_jwt: {exc}", file=sys.stderr)
        return 2

    if args.json:
        print(json.dumps({"token": token, "key_id": key_id, "payload": payload}, sort_keys=True))
    else:
        print(token)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
