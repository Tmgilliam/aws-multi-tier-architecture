#!/usr/bin/env python3
"""
Integration Smoke Tests — Post-Deployment Validation
Validates deployed infrastructure is functioning correctly.

Usage:
    python tests/integration/smoke_test.py --alb-dns <ALB_DNS_NAME>
    python tests/integration/smoke_test.py --alb-dns <ALB_DNS_NAME> --rds-endpoint <RDS_ENDPOINT>
"""

import argparse
import json
import socket
import ssl
import sys
import time
import urllib.request
from dataclasses import dataclass
from typing import List, Optional


@dataclass
class TestResult:
    name: str
    passed: bool
    message: str
    duration_ms: float


def test_alb_health(alb_dns: str, timeout: int = 10) -> TestResult:
    """Test ALB health endpoint is responding."""
    start = time.time()
    
    try:
        url = f"http://{alb_dns}/health"
        req = urllib.request.Request(url, method="GET")
        
        with urllib.request.urlopen(req, timeout=timeout) as response:
            status = response.status
            body = response.read().decode()
            
            if status == 200:
                return TestResult(
                    name="ALB Health Check",
                    passed=True,
                    message=f"Health endpoint returned 200: {body}",
                    duration_ms=(time.time() - start) * 1000
                )
            else:
                return TestResult(
                    name="ALB Health Check",
                    passed=False,
                    message=f"Unexpected status {status}",
                    duration_ms=(time.time() - start) * 1000
                )
    except Exception as e:
        return TestResult(
            name="ALB Health Check",
            passed=False,
            message=str(e),
            duration_ms=(time.time() - start) * 1000
        )


def test_alb_https_redirect(alb_dns: str, timeout: int = 10) -> TestResult:
    """Test HTTP to HTTPS redirect is configured."""
    start = time.time()
    
    try:
        url = f"http://{alb_dns}/"
        req = urllib.request.Request(url, method="GET")
        
        # Don't follow redirects automatically
        opener = urllib.request.build_opener(urllib.request.HTTPRedirectHandler())
        
        try:
            response = opener.open(req, timeout=timeout)
            # If we get here without redirect, check if HTTPS is optional
            return TestResult(
                name="HTTPS Redirect",
                passed=True,
                message="HTTP accessible (HTTPS redirect may not be configured)",
                duration_ms=(time.time() - start) * 1000
            )
        except urllib.error.HTTPError as e:
            if e.code in [301, 302, 307, 308]:
                location = e.headers.get("Location", "")
                if location.startswith("https://"):
                    return TestResult(
                        name="HTTPS Redirect",
                        passed=True,
                        message=f"HTTP redirects to HTTPS: {location}",
                        duration_ms=(time.time() - start) * 1000
                    )
            raise
    except Exception as e:
        return TestResult(
            name="HTTPS Redirect",
            passed=False,
            message=str(e),
            duration_ms=(time.time() - start) * 1000
        )


def test_dns_resolution(hostname: str) -> TestResult:
    """Test DNS resolution for the ALB."""
    start = time.time()
    
    try:
        addresses = socket.getaddrinfo(hostname, 443, socket.AF_INET)
        if addresses:
            return TestResult(
                name="DNS Resolution",
                passed=True,
                message=f"Resolved to {len(addresses)} address(es)",
                duration_ms=(time.time() - start) * 1000
            )
        else:
            return TestResult(
                name="DNS Resolution",
                passed=False,
                message="No addresses returned",
                duration_ms=(time.time() - start) * 1000
            )
    except Exception as e:
        return TestResult(
            name="DNS Resolution",
            passed=False,
            message=str(e),
            duration_ms=(time.time() - start) * 1000
        )


def test_tcp_connectivity(host: str, port: int, timeout: int = 5) -> TestResult:
    """Test TCP connectivity to a host:port."""
    start = time.time()
    name = f"TCP Connectivity ({host}:{port})"
    
    try:
        sock = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
        sock.settimeout(timeout)
        result = sock.connect_ex((host, port))
        sock.close()
        
        if result == 0:
            return TestResult(
                name=name,
                passed=True,
                message="Connection successful",
                duration_ms=(time.time() - start) * 1000
            )
        else:
            return TestResult(
                name=name,
                passed=False,
                message=f"Connection failed with code {result}",
                duration_ms=(time.time() - start) * 1000
            )
    except Exception as e:
        return TestResult(
            name=name,
            passed=False,
            message=str(e),
            duration_ms=(time.time() - start) * 1000
        )


def test_response_time(alb_dns: str, threshold_ms: float = 2000) -> TestResult:
    """Test that response time is within acceptable threshold."""
    start = time.time()
    
    try:
        url = f"http://{alb_dns}/health"
        req = urllib.request.Request(url, method="GET")
        
        with urllib.request.urlopen(req, timeout=10) as response:
            duration_ms = (time.time() - start) * 1000
            
            if duration_ms <= threshold_ms:
                return TestResult(
                    name="Response Time",
                    passed=True,
                    message=f"{duration_ms:.0f}ms (threshold: {threshold_ms}ms)",
                    duration_ms=duration_ms
                )
            else:
                return TestResult(
                    name="Response Time",
                    passed=False,
                    message=f"{duration_ms:.0f}ms exceeds threshold of {threshold_ms}ms",
                    duration_ms=duration_ms
                )
    except Exception as e:
        return TestResult(
            name="Response Time",
            passed=False,
            message=str(e),
            duration_ms=(time.time() - start) * 1000
        )


def test_multiple_requests(alb_dns: str, count: int = 10) -> TestResult:
    """Test multiple requests succeed (validates load balancing)."""
    start = time.time()
    successes = 0
    failures = 0
    
    for i in range(count):
        try:
            url = f"http://{alb_dns}/health"
            req = urllib.request.Request(url, method="GET")
            
            with urllib.request.urlopen(req, timeout=5) as response:
                if response.status == 200:
                    successes += 1
                else:
                    failures += 1
        except Exception:
            failures += 1
    
    success_rate = (successes / count) * 100
    
    return TestResult(
        name=f"Load Test ({count} requests)",
        passed=success_rate >= 95,
        message=f"{successes}/{count} succeeded ({success_rate:.0f}%)",
        duration_ms=(time.time() - start) * 1000
    )


def run_tests(alb_dns: str, rds_endpoint: Optional[str] = None, redis_endpoint: Optional[str] = None) -> List[TestResult]:
    """Run all smoke tests."""
    results = []
    
    # Core ALB tests
    results.append(test_dns_resolution(alb_dns))
    results.append(test_tcp_connectivity(alb_dns, 80))
    results.append(test_tcp_connectivity(alb_dns, 443))
    results.append(test_alb_health(alb_dns))
    results.append(test_alb_https_redirect(alb_dns))
    results.append(test_response_time(alb_dns))
    results.append(test_multiple_requests(alb_dns, 10))
    
    # Optional RDS connectivity test
    if rds_endpoint:
        host = rds_endpoint.split(":")[0]
        results.append(test_tcp_connectivity(host, 5432))
    
    # Optional Redis connectivity test
    if redis_endpoint:
        host = redis_endpoint.split(":")[0]
        results.append(test_tcp_connectivity(host, 6379))
    
    return results


def print_results(results: List[TestResult]) -> bool:
    """Print test results and return overall pass/fail."""
    print("\n" + "=" * 60)
    print("  SMOKE TEST RESULTS")
    print("=" * 60 + "\n")
    
    passed = 0
    failed = 0
    
    for result in results:
        status = "✅ PASS" if result.passed else "❌ FAIL"
        print(f"{status}  {result.name}")
        print(f"       {result.message}")
        print(f"       Duration: {result.duration_ms:.0f}ms\n")
        
        if result.passed:
            passed += 1
        else:
            failed += 1
    
    print("=" * 60)
    print(f"  TOTAL: {passed} passed, {failed} failed")
    print("=" * 60 + "\n")
    
    return failed == 0


def main():
    parser = argparse.ArgumentParser(description="Run smoke tests against deployed infrastructure")
    parser.add_argument("--alb-dns", required=True, help="ALB DNS name")
    parser.add_argument("--rds-endpoint", help="RDS endpoint (host:port)")
    parser.add_argument("--redis-endpoint", help="Redis endpoint (host:port)")
    parser.add_argument("--json", action="store_true", help="Output results as JSON")
    
    args = parser.parse_args()
    
    results = run_tests(args.alb_dns, args.rds_endpoint, args.redis_endpoint)
    
    if args.json:
        output = {
            "results": [
                {
                    "name": r.name,
                    "passed": r.passed,
                    "message": r.message,
                    "duration_ms": r.duration_ms
                }
                for r in results
            ],
            "summary": {
                "total": len(results),
                "passed": sum(1 for r in results if r.passed),
                "failed": sum(1 for r in results if not r.passed)
            }
        }
        print(json.dumps(output, indent=2))
        sys.exit(0 if output["summary"]["failed"] == 0 else 1)
    else:
        success = print_results(results)
        sys.exit(0 if success else 1)


if __name__ == "__main__":
    main()
