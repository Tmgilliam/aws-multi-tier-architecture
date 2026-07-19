#!/usr/bin/env python3
"""
Architecture Diagrams as Code
Generates visual architecture diagrams from Python code.

Requirements:
    pip install diagrams

Usage:
    python diagrams/architecture.py
    # Outputs: diagrams/*.png

Documentation: https://diagrams.mingrammer.com/
"""

from diagrams import Cluster, Diagram, Edge
from diagrams.aws.compute import EC2AutoScaling, EC2
from diagrams.aws.database import RDS, ElastiCache
from diagrams.aws.network import (
    ALB,
    VPC,
    NATGateway,
    Route53,
    CloudFront,
    InternetGateway,
)
from diagrams.aws.security import WAF, KMS, SecretsManager, GuardDuty, SecurityHub
from diagrams.aws.management import Cloudwatch, Config, CloudwatchAlarm
from diagrams.aws.integration import SNS
from diagrams.aws.storage import S3
from diagrams.aws.devtools import Codepipeline
from diagrams.aws.general import Users
from diagrams.onprem.monitoring import Grafana
from diagrams.generic.blank import Blank


def main_architecture():
    """Generate the main three-tier architecture diagram."""
    
    with Diagram(
        "AWS Multi-Tier ERP Architecture",
        filename="diagrams/main-architecture",
        show=False,
        direction="TB",
        graph_attr={"fontsize": "20", "bgcolor": "white"},
    ):
        users = Users("Users")
        
        with Cluster("AWS Cloud"):
            # Edge Services
            with Cluster("Edge"):
                dns = Route53("Route 53\nDNS")
                waf = WAF("AWS WAF\nOWASP Rules")
            
            with Cluster("VPC (10.0.0.0/16)"):
                # Presentation Tier
                with Cluster("Public Subnets (3 AZs)"):
                    alb = ALB("Application\nLoad Balancer")
                    nats = [
                        NATGateway("NAT GW\nAZ-a"),
                        NATGateway("NAT GW\nAZ-b"),
                        NATGateway("NAT GW\nAZ-c"),
                    ]
                
                # Application Tier
                with Cluster("Private Subnets (3 AZs)"):
                    with Cluster("Auto Scaling Group"):
                        asg = [
                            EC2("App\nAZ-a"),
                            EC2("App\nAZ-b"),
                            EC2("App\nAZ-c"),
                        ]
                    
                    redis = ElastiCache("ElastiCache\nRedis\n(Sessions)")
                
                # Database Tier
                with Cluster("Isolated Subnets (3 AZs)"):
                    with Cluster("RDS Multi-AZ"):
                        rds_primary = RDS("PostgreSQL\nPrimary")
                        rds_replica = RDS("Read\nReplica")
        
        # Flow
        users >> dns >> waf >> alb
        alb >> asg
        asg >> redis
        asg >> rds_primary
        asg >> rds_replica
        rds_primary - Edge(style="dashed") - rds_replica


def security_architecture():
    """Generate the security architecture diagram."""
    
    with Diagram(
        "Security Architecture",
        filename="diagrams/security-architecture",
        show=False,
        direction="LR",
        graph_attr={"fontsize": "18", "bgcolor": "white"},
    ):
        with Cluster("Detection & Response"):
            guardduty = GuardDuty("GuardDuty\nThreat Detection")
            securityhub = SecurityHub("Security Hub\nFindings")
            config = Config("AWS Config\nCompliance")
        
        with Cluster("Protection"):
            waf = WAF("AWS WAF\nOWASP + Rate Limit")
            kms = KMS("KMS\nEncryption Keys")
            secrets = SecretsManager("Secrets Manager\nCredential Rotation")
        
        with Cluster("Audit"):
            cloudtrail = S3("CloudTrail\nAPI Logs")
            flowlogs = Cloudwatch("VPC Flow Logs")
        
        with Cluster("Alerting"):
            sns = SNS("SNS Topics")
            alarms = CloudwatchAlarm("CloudWatch\nAlarms")
        
        # Flows
        guardduty >> securityhub
        config >> securityhub
        securityhub >> sns
        alarms >> sns
        
        waf >> cloudtrail
        kms >> secrets


def observability_architecture():
    """Generate the observability architecture diagram."""
    
    with Diagram(
        "Observability Stack",
        filename="diagrams/observability-architecture",
        show=False,
        direction="TB",
        graph_attr={"fontsize": "18", "bgcolor": "white"},
    ):
        with Cluster("Data Sources"):
            with Cluster("Compute"):
                ec2 = EC2AutoScaling("ASG Instances")
            with Cluster("Database"):
                rds = RDS("RDS PostgreSQL")
                redis = ElastiCache("ElastiCache")
            with Cluster("Network"):
                alb = ALB("ALB")
                waf = WAF("WAF")
        
        with Cluster("CloudWatch"):
            with Cluster("Metrics"):
                metrics = Cloudwatch("Metrics\n(Golden Signals)")
            with Cluster("Logs"):
                logs = Cloudwatch("Centralized Logs")
            with Cluster("Dashboards"):
                dashboard = Cloudwatch("Operations\nDashboard")
        
        with Cluster("Alerting"):
            alarms = CloudwatchAlarm("Alarms")
            sns = SNS("SNS")
        
        # Flows
        ec2 >> metrics
        rds >> metrics
        redis >> metrics
        alb >> metrics
        waf >> logs
        
        metrics >> dashboard
        logs >> dashboard
        metrics >> alarms >> sns


def cicd_architecture():
    """Generate the CI/CD pipeline diagram."""
    
    with Diagram(
        "CI/CD Pipeline",
        filename="diagrams/cicd-architecture",
        show=False,
        direction="LR",
        graph_attr={"fontsize": "18", "bgcolor": "white"},
    ):
        with Cluster("Source"):
            github = Codepipeline("GitHub\nRepository")
        
        with Cluster("CI Pipeline"):
            validate = Codepipeline("Terraform\nValidate")
            security = Codepipeline("tfsec\nSecurity Scan")
            plan = Codepipeline("Terraform\nPlan")
            cost = Codepipeline("Infracost\nEstimate")
        
        with Cluster("CD Pipeline"):
            apply_staging = Codepipeline("Apply\nStaging")
            smoke_test = Codepipeline("Smoke\nTests")
            apply_prod = Codepipeline("Apply\nProd")
        
        with Cluster("Infrastructure"):
            staging = VPC("Staging\nEnvironment")
            prod = VPC("Production\nEnvironment")
        
        # Flow
        github >> validate >> security >> plan
        plan >> cost
        plan >> apply_staging >> smoke_test >> apply_prod
        apply_staging >> staging
        apply_prod >> prod


def dr_architecture():
    """Generate the disaster recovery architecture diagram."""
    
    with Diagram(
        "Disaster Recovery Architecture",
        filename="diagrams/dr-architecture",
        show=False,
        direction="LR",
        graph_attr={"fontsize": "18", "bgcolor": "white"},
    ):
        with Cluster("Primary Region (us-east-1)"):
            with Cluster("Production"):
                rds_primary = RDS("RDS Primary\nMulti-AZ")
                backup_vault = S3("AWS Backup\nVault")
            
            cloudtrail = S3("CloudTrail\nLogs")
        
        with Cluster("DR Region (us-west-2)"):
            backup_dr = S3("DR Backup\nVault")
            rds_dr = RDS("RDS\n(Restore Target)")
        
        with Cluster("Cross-Region"):
            route53 = Route53("Route 53\nFailover")
        
        # Flows
        rds_primary >> Edge(label="Backup") >> backup_vault
        backup_vault >> Edge(label="Cross-Region Copy") >> backup_dr
        backup_dr >> Edge(style="dashed", label="Restore") >> rds_dr
        route53 >> Edge(style="dashed") >> rds_dr


def generate_all():
    """Generate all architecture diagrams."""
    print("Generating architecture diagrams...")
    
    main_architecture()
    print("  ✓ Main architecture diagram")
    
    security_architecture()
    print("  ✓ Security architecture diagram")
    
    observability_architecture()
    print("  ✓ Observability architecture diagram")
    
    cicd_architecture()
    print("  ✓ CI/CD pipeline diagram")
    
    dr_architecture()
    print("  ✓ DR architecture diagram")
    
    print("\nDiagrams generated in diagrams/ directory")


if __name__ == "__main__":
    generate_all()
