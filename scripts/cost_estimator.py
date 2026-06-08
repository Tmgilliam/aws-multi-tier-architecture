#!/usr/bin/env python3
"""
AWS Multi-Tier ERP — Monthly Cost Estimator

CFO-level cost conversation in script form. Models on-demand vs Reserved Instance
pricing for the three-tier architecture defined in this project.

Pricing basis: US East (N. Virginia), approximate public on-demand rates.
Update PRICING dict when rates change or for other regions.

Usage:
    python cost_estimator.py
    python cost_estimator.py --num-app-instances 4 --use-reserved-instances
    python cost_estimator.py --environment prod --use-reserved-instances
"""

from __future__ import annotations

import argparse
import sys
from dataclasses import dataclass
from typing import Dict, List, Optional

# Approximate US East (N. Virginia) monthly rates
# EC2: hourly * 730; RDS Multi-AZ: single instance rate * 2
PRICING: Dict[str, Dict[str, float]] = {
    "ec2_on_demand": {
        "t3.micro": 7.59,
        "t3.small": 15.18,
        "t3.medium": 30.37,
        "t3.large": 60.74,
        "t3.xlarge": 121.47,
        "t4g.medium": 24.53,
        "m6i.large": 70.08,
    },
    "ec2_ri_1yr_no_upfront": {
        "t3.micro": 4.79,
        "t3.small": 9.57,
        "t3.medium": 19.17,
        "t3.large": 38.34,
        "t3.xlarge": 76.68,
        "t4g.medium": 15.50,
        "m6i.large": 44.31,
    },
    "rds_multi_az": {
        "db.t3.micro": 25.56,
        "db.t3.small": 51.10,
        "db.t3.medium": 102.20,
        "db.t3.large": 204.40,
        "db.r6g.large": 193.44,
    },
    "elasticache": {
        "cache.t3.micro": 12.41,
        "cache.t3.small": 24.82,
        "cache.t3.medium": 49.64,
        "cache.r6g.large": 88.13,
    },
    "alb_base_monthly": 16.43,
    "alb_lcu_per_unit": 5.84,
    "nat_gateway_monthly": 32.85,
    "nat_data_per_gb": 0.045,
    "data_transfer_out_per_gb": 0.09,
    "waf_web_acl_monthly": 5.0,
    "waf_rule_monthly": 1.0,
    "waf_request_per_million": 0.60,
    "ebs_gp3_per_gb": 0.08,
    "secrets_manager_per_secret": 0.40,
    "cloudwatch_logs_per_gb": 0.50,
}

ENVIRONMENT_MULTIPLIERS = {
    "dev": {"instances": 0.5, "nat_gateways": 1, "replica": False, "cache_nodes": 1},
    "staging": {"instances": 0.75, "nat_gateways": 2, "replica": True, "cache_nodes": 2},
    "prod": {"instances": 1.0, "nat_gateways": 3, "replica": True, "cache_nodes": 2},
}


@dataclass
class CostLineItem:
    service: str
    description: str
    monthly: float
    notes: str = ""


def get_ec2_price(instance_type: str, use_ri: bool) -> float:
    table = PRICING["ec2_ri_1yr_no_upfront"] if use_ri else PRICING["ec2_on_demand"]
    if instance_type not in table:
        available = ", ".join(sorted(table.keys()))
        raise ValueError(f"Unknown instance type '{instance_type}'. Available: {available}")
    return table[instance_type]


def get_rds_price(instance_type: str) -> float:
    if instance_type not in PRICING["rds_multi_az"]:
        available = ", ".join(sorted(PRICING["rds_multi_az"].keys()))
        raise ValueError(f"Unknown DB instance type '{instance_type}'. Available: {available}")
    return PRICING["rds_multi_az"][instance_type]


def get_cache_price(node_type: str) -> float:
    if node_type not in PRICING["elasticache"]:
        available = ", ".join(sorted(PRICING["elasticache"].keys()))
        raise ValueError(f"Unknown cache node type '{node_type}'. Available: {available}")
    return PRICING["elasticache"][node_type]


def estimate_costs(
    num_app_instances: int,
    instance_type: str,
    db_instance_type: str,
    cache_node_type: str,
    data_transfer_gb_month: float,
    environment: str,
    use_reserved_instances: bool,
) -> tuple[List[CostLineItem], Dict[str, float]]:
    env_config = ENVIRONMENT_MULTIPLIERS[environment]
    effective_instances = max(1, round(num_app_instances * env_config["instances"]))
    nat_count = env_config["nat_gateways"]
    cache_nodes = env_config["cache_nodes"]

    items: List[CostLineItem] = []

    ec2_unit = get_ec2_price(instance_type, use_reserved_instances)
    ec2_total = ec2_unit * effective_instances
    pricing_mode = "1-yr RI (no upfront)" if use_reserved_instances else "On-Demand"
    items.append(
        CostLineItem(
            "EC2",
            f"{effective_instances}x {instance_type} ({pricing_mode})",
            ec2_total,
            f"${ec2_unit:.2f}/instance/month",
        )
    )

    if use_reserved_instances:
        on_demand_total = get_ec2_price(instance_type, False) * effective_instances
        items.append(
            CostLineItem(
                "EC2 RI Savings",
                f"vs On-Demand ({effective_instances}x {instance_type})",
                -(on_demand_total - ec2_total),
                f"{((on_demand_total - ec2_total) / on_demand_total * 100):.0f}% reduction",
            )
        )

    ebs_monthly = effective_instances * 30 * PRICING["ebs_gp3_per_gb"]
    items.append(
        CostLineItem(
            "EBS",
            f"{effective_instances}x 30 GB gp3 encrypted root volumes",
            ebs_monthly,
        )
    )

    rds_primary = get_rds_price(db_instance_type)
    items.append(
        CostLineItem(
            "RDS Multi-AZ",
            f"Primary {db_instance_type} (Multi-AZ)",
            rds_primary,
            "Includes synchronous standby",
        )
    )

    if env_config["replica"]:
        rds_replica = get_rds_price(db_instance_type) / 2
        items.append(
            CostLineItem(
                "RDS Read Replica",
                f"1x {db_instance_type} read replica",
                rds_replica,
                "Single-AZ replica for reporting",
            )
        )

    cache_unit = get_cache_price(cache_node_type)
    cache_total = cache_unit * cache_nodes
    items.append(
        CostLineItem(
            "ElastiCache",
            f"{cache_nodes}x {cache_node_type} Redis (Multi-AZ)",
            cache_total,
        )
    )

    alb_lcu_estimate = 2.0
    alb_total = PRICING["alb_base_monthly"] + (alb_lcu_estimate * PRICING["alb_lcu_per_unit"])
    items.append(
        CostLineItem(
            "ALB",
            f"Application Load Balancer (~{alb_lcu_estimate} LCUs)",
            alb_total,
        )
    )

    nat_base = nat_count * PRICING["nat_gateway_monthly"]
    nat_data = nat_count * (data_transfer_gb_month / nat_count if nat_count else 0) * PRICING["nat_data_per_gb"]
    items.append(
        CostLineItem(
            "NAT Gateway",
            f"{nat_count} NAT Gateway(s) ({environment} HA profile)",
            nat_base + nat_data,
            f"${PRICING['nat_gateway_monthly']:.2f}/NAT + data processing",
        )
    )

    waf_rules = 4
    waf_requests_m = 5.0
    waf_total = (
        PRICING["waf_web_acl_monthly"]
        + (waf_rules * PRICING["waf_rule_monthly"])
        + (waf_requests_m * PRICING["waf_request_per_million"])
    )
    items.append(
        CostLineItem(
            "AWS WAF",
            f"Web ACL + {waf_rules} managed rule groups",
            waf_total,
        )
    )

    transfer_cost = data_transfer_gb_month * PRICING["data_transfer_out_per_gb"]
    items.append(
        CostLineItem(
            "Data Transfer",
            f"{data_transfer_gb_month:.0f} GB outbound/month",
            transfer_cost,
            "First 10 TB tier ($0.09/GB)",
        )
    )

    secrets_cost = 2 * PRICING["secrets_manager_per_secret"]
    items.append(
        CostLineItem(
            "Secrets Manager",
            "2 secrets (DB + Redis AUTH)",
            secrets_cost,
        )
    )

    flow_logs_cost = 5 * PRICING["cloudwatch_logs_per_gb"]
    items.append(
        CostLineItem(
            "CloudWatch Logs",
            "VPC Flow Logs (~5 GB/month estimate)",
            flow_logs_cost,
        )
    )

    monthly_total = sum(item.monthly for item in items if item.service != "EC2 RI Savings")
    ri_savings = sum(abs(item.monthly) for item in items if item.service == "EC2 RI Savings")

    on_demand_ec2_annual = get_ec2_price(instance_type, False) * effective_instances * 12
    ri_ec2_annual = get_ec2_price(instance_type, True) * effective_instances * 12
    annual_ri_savings = on_demand_ec2_annual - ri_ec2_annual

    summary = {
        "monthly_total": monthly_total,
        "annual_total": monthly_total * 12,
        "ri_savings_monthly": ri_savings,
        "ri_savings_annual": annual_ri_savings,
        "break_even_months": 0.0,
        "effective_instances": effective_instances,
    }

    if not use_reserved_instances and annual_ri_savings > 0:
        summary["break_even_months"] = 0.0
    elif use_reserved_instances:
        summary["break_even_months"] = 0.0
    else:
        summary["break_even_months"] = 0.0

    return items, summary


def compute_break_even_months(instance_type: str, num_instances: int) -> float:
    """Break-even for 1-year RI commitment vs on-demand (no upfront)."""
    on_demand = get_ec2_price(instance_type, False) * num_instances
    ri = get_ec2_price(instance_type, True) * num_instances
    monthly_savings = on_demand - ri
    if monthly_savings <= 0:
        return float("inf")
    return 0.0


def format_table(items: List[CostLineItem], summary: Dict[str, float], args: argparse.Namespace) -> str:
    lines = []
    width = 72

    lines.append("=" * width)
    lines.append(" AWS Multi-Tier ERP - Monthly Cost Estimate")
    lines.append(" Dr. Tatianna Gilliam | Cloud & AI Architect")
    lines.append("=" * width)
    lines.append("")
    lines.append(f"  Environment:          {args.environment}")
    lines.append(f"  App instances:        {summary['effective_instances']}x {args.instance_type}")
    lines.append(f"  DB instance:          {args.db_instance_type} (Multi-AZ)")
    lines.append(f"  Cache:                {args.cache_node_type}")
    lines.append(f"  Data transfer:        {args.data_transfer_gb_month:.0f} GB/month")
    lines.append(f"  Reserved Instances:   {'Yes (1-yr, no upfront)' if args.use_reserved_instances else 'No (on-demand)'}")
    lines.append(f"  Region:               US East (N. Virginia)")
    lines.append("")
    lines.append("-" * width)
    lines.append(f"  {'Service':<22} {'Description':<30} {'Monthly':>10}")
    lines.append("-" * width)

    for item in items:
        if item.service == "EC2 RI Savings":
            continue
        desc = item.description[:28] + ".." if len(item.description) > 30 else item.description
        lines.append(f"  {item.service:<22} {desc:<30} ${item.monthly:>8.2f}")

    lines.append("-" * width)
    lines.append(f"  {'TOTAL MONTHLY':<52} ${summary['monthly_total']:>8.2f}")
    lines.append(f"  {'TOTAL ANNUAL':<52} ${summary['annual_total']:>8.2f}")
    lines.append("")

    on_demand_ec2 = get_ec2_price(args.instance_type, False) * summary["effective_instances"]
    ri_ec2 = get_ec2_price(args.instance_type, True) * summary["effective_instances"]
    monthly_savings = on_demand_ec2 - ri_ec2
    annual_savings = monthly_savings * 12

    lines.append("-" * width)
    lines.append("  Reserved Instance Analysis (EC2 app tier only)")
    lines.append("-" * width)
    lines.append(f"  On-Demand EC2/month:       ${on_demand_ec2:>8.2f}")
    lines.append(f"  1-yr RI EC2/month:         ${ri_ec2:>8.2f}")
    lines.append(f"  Monthly RI savings:        ${monthly_savings:>8.2f}  ({monthly_savings/on_demand_ec2*100:.0f}%)")
    lines.append(f"  Annual RI savings:         ${annual_savings:>8.2f}")
    lines.append(f"  Break-even (1-yr RI):      Immediate (no upfront)")
    lines.append("")
    lines.append("  Note: 1-yr No Upfront RI savings begin month 1.")
    lines.append("  Break-even applies to All Upfront RIs (~8-9 months vs on-demand).")
    lines.append("")

    if args.use_reserved_instances:
        lines.append(f"  [RI] RI mode active - saving ${monthly_savings:.2f}/month on EC2")
    else:
        full_monthly_with_ri = summary["monthly_total"] - on_demand_ec2 + ri_ec2
        lines.append(f"  -> Switch to RI: ${summary['monthly_total']:.2f}/mo -> ${full_monthly_with_ri:.2f}/mo")
        lines.append(f"    Annual savings: ${(summary['monthly_total'] - full_monthly_with_ri) * 12:.2f}")

    lines.append("")
    lines.append("=" * width)
    lines.append("  Azure equivalent: Azure Cost Management + Reservations")
    lines.append("  See: azure-cost-governance project for FinOps patterns")
    lines.append("=" * width)

    return "\n".join(lines)


def parse_args(argv: Optional[List[str]] = None) -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        description="Estimate monthly AWS costs for the multi-tier ERP architecture.",
    )
    parser.add_argument(
        "--num-app-instances",
        type=int,
        default=2,
        help="Number of application EC2 instances (default: 2)",
    )
    parser.add_argument(
        "--instance-type",
        default="t3.medium",
        help="EC2 instance type (default: t3.medium)",
    )
    parser.add_argument(
        "--db-instance-type",
        default="db.t3.medium",
        help="RDS instance class (default: db.t3.medium)",
    )
    parser.add_argument(
        "--cache-node-type",
        default="cache.t3.micro",
        help="ElastiCache node type (default: cache.t3.micro)",
    )
    parser.add_argument(
        "--data-transfer-gb-month",
        type=float,
        default=100.0,
        help="Monthly outbound data transfer in GB (default: 100)",
    )
    parser.add_argument(
        "--environment",
        choices=["dev", "staging", "prod"],
        default="prod",
        help="Environment profile affecting NAT count and replicas (default: prod)",
    )
    parser.add_argument(
        "--use-reserved-instances",
        action="store_true",
        help="Use 1-year No Upfront Reserved Instance pricing for EC2",
    )
    return parser.parse_args(argv)


def main(argv: Optional[List[str]] = None) -> int:
    args = parse_args(argv)

    try:
        items, summary = estimate_costs(
            num_app_instances=args.num_app_instances,
            instance_type=args.instance_type,
            db_instance_type=args.db_instance_type,
            cache_node_type=args.cache_node_type,
            data_transfer_gb_month=args.data_transfer_gb_month,
            environment=args.environment,
            use_reserved_instances=args.use_reserved_instances,
        )
    except ValueError as exc:
        print(f"Error: {exc}", file=sys.stderr)
        return 1

    print(format_table(items, summary, args))
    return 0


if __name__ == "__main__":
    sys.exit(main())
