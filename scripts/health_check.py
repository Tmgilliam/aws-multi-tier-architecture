#!/usr/bin/env python3
"""
ERP Application Health Check

Validates application tier health endpoints for the AWS multi-tier architecture.
Use after deployment, during chaos testing, or in CI/CD smoke tests.

Usage:
    python health_check.py --url https://erp.example.com/health
    python health_check.py --url http://alb-dns-name/health --timeout 10
    python health_check.py --url https://erp.example.com/health --checks 5 --interval 2
"""

from __future__ import annotations

import argparse
import json
import sys
import time
import urllib.error
import urllib.request
from dataclasses import dataclass
from typing import List, Optional


@dataclass
class HealthResult:
    attempt: int
    success: bool
    status_code: Optional[int]
    latency_ms: float
    body: str
    error: str = ""


def check_health(url: str, timeout: float) -> HealthResult:
    start = time.perf_counter()
    attempt = 1

    try:
        request = urllib.request.Request(url, method="GET")
        request.add_header("User-Agent", "erp-health-check/1.0")

        with urllib.request.urlopen(request, timeout=timeout) as response:
            latency_ms = (time.perf_counter() - start) * 1000
            body = response.read().decode("utf-8", errors="replace")
            status = response.status

            success = status == 200
            if success and body.strip():
                try:
                    payload = json.loads(body)
                    success = payload.get("status") == "healthy"
                except json.JSONDecodeError:
                    success = "healthy" in body.lower() or status == 200

            return HealthResult(
                attempt=attempt,
                success=success,
                status_code=status,
                latency_ms=latency_ms,
                body=body[:200],
            )

    except urllib.error.HTTPError as exc:
        latency_ms = (time.perf_counter() - start) * 1000
        return HealthResult(
            attempt=attempt,
            success=False,
            status_code=exc.code,
            latency_ms=latency_ms,
            body="",
            error=str(exc),
        )
    except Exception as exc:
        latency_ms = (time.perf_counter() - start) * 1000
        return HealthResult(
            attempt=attempt,
            success=False,
            status_code=None,
            latency_ms=latency_ms,
            body="",
            error=str(exc),
        )


def run_checks(url: str, timeout: float, count: int, interval: float) -> List[HealthResult]:
    results: List[HealthResult] = []

    for i in range(1, count + 1):
        start = time.perf_counter()
        result = check_health(url, timeout)
        result.attempt = i
        results.append(result)

        if i < count and interval > 0:
            elapsed = time.perf_counter() - start
            time.sleep(max(0, interval - elapsed))

    return results


def print_results(results: List[HealthResult], url: str) -> None:
    print(f"Health Check: {url}")
    print("-" * 60)

    for r in results:
        status = "PASS" if r.success else "FAIL"
        code = r.status_code if r.status_code is not None else "---"
        print(f"  [{status}] Attempt {r.attempt}: HTTP {code} | {r.latency_ms:.0f}ms")
        if r.error:
            print(f"         Error: {r.error}")
        elif r.body:
            print(f"         Body: {r.body[:80]}")

    passed = sum(1 for r in results if r.success)
    total = len(results)
    avg_latency = sum(r.latency_ms for r in results if r.success) / max(passed, 1)

    print("-" * 60)
    print(f"  Result: {passed}/{total} passed")
    if passed:
        print(f"  Avg latency (successful): {avg_latency:.0f}ms")


def parse_args(argv: Optional[List[str]] = None) -> argparse.Namespace:
    parser = argparse.ArgumentParser(description="ERP application health check")
    parser.add_argument("--url", required=True, help="Health endpoint URL (e.g. https://alb/health)")
    parser.add_argument("--timeout", type=float, default=5.0, help="Request timeout in seconds")
    parser.add_argument("--checks", type=int, default=1, help="Number of health checks to run")
    parser.add_argument("--interval", type=float, default=1.0, help="Seconds between checks")
    return parser.parse_args(argv)


def main(argv: Optional[List[str]] = None) -> int:
    args = parse_args(argv)
    results = run_checks(args.url, args.timeout, args.checks, args.interval)
    print_results(results, args.url)

    return 0 if all(r.success for r in results) else 1


if __name__ == "__main__":
    sys.exit(main())
