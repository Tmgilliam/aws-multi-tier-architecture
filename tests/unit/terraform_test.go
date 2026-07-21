// Terratest — Infrastructure Unit Tests
// Tests Terraform configuration validity and outputs
// Run with: go test -v -timeout 30m ./tests/unit/...

package test

import (
	"testing"

	"github.com/gruntwork-io/terratest/modules/terraform"
	"github.com/stretchr/testify/assert"
)

func TestTerraformValidate(t *testing.T) {
	t.Parallel()

	terraformOptions := terraform.WithDefaultRetryableErrors(t, &terraform.Options{
		TerraformDir: "../../infrastructure",
		NoColor:      true,
	})

	// Run terraform init and validate
	terraform.Init(t, terraformOptions)
	terraform.Validate(t, terraformOptions)
}

func TestTerraformPlanDev(t *testing.T) {
	t.Parallel()

	terraformOptions := terraform.WithDefaultRetryableErrors(t, &terraform.Options{
		TerraformDir: "../../infrastructure",
		VarFiles:     []string{"environments/dev/terraform.tfvars"},
		NoColor:      true,
		// Skip backend initialization for unit tests
		BackendConfig: map[string]interface{}{
			"skip": true,
		},
	})

	terraform.Init(t, terraformOptions)
	terraform.Plan(t, terraformOptions)
}

func TestTerraformPlanStaging(t *testing.T) {
	t.Parallel()

	terraformOptions := terraform.WithDefaultRetryableErrors(t, &terraform.Options{
		TerraformDir: "../../infrastructure",
		VarFiles:     []string{"environments/staging/terraform.tfvars"},
		NoColor:      true,
		BackendConfig: map[string]interface{}{
			"skip": true,
		},
	})

	terraform.Init(t, terraformOptions)
	terraform.Plan(t, terraformOptions)
}

func TestTerraformPlanProd(t *testing.T) {
	t.Parallel()

	terraformOptions := terraform.WithDefaultRetryableErrors(t, &terraform.Options{
		TerraformDir: "../../infrastructure",
		VarFiles:     []string{"environments/prod/terraform.tfvars"},
		NoColor:      true,
		BackendConfig: map[string]interface{}{
			"skip": true,
		},
	})

	terraform.Init(t, terraformOptions)
	terraform.Plan(t, terraformOptions)
}

func TestNetworkingModule(t *testing.T) {
	t.Parallel()

	terraformOptions := terraform.WithDefaultRetryableErrors(t, &terraform.Options{
		TerraformDir: "../../infrastructure/modules/networking",
		Vars: map[string]interface{}{
			"project_name":          "test-erp",
			"environment":           "test",
			"vpc_cidr":              "10.0.0.0/16",
			"availability_zones":    []string{"us-east-1a", "us-east-1b"},
			"public_subnet_cidrs":   []string{"10.0.1.0/24", "10.0.2.0/24"},
			"private_subnet_cidrs":  []string{"10.0.11.0/24", "10.0.12.0/24"},
			"database_subnet_cidrs": []string{"10.0.21.0/24", "10.0.22.0/24"},
		},
		NoColor: true,
	})

	terraform.Init(t, terraformOptions)
	terraform.Validate(t, terraformOptions)
}

// TestCIDRAllocation verifies CIDR blocks don't overlap
func TestCIDRAllocation(t *testing.T) {
	publicCIDRs := []string{"10.0.1.0/24", "10.0.2.0/24", "10.0.3.0/24"}
	privateCIDRs := []string{"10.0.11.0/24", "10.0.12.0/24", "10.0.13.0/24"}
	databaseCIDRs := []string{"10.0.21.0/24", "10.0.22.0/24", "10.0.23.0/24"}

	allCIDRs := append(append(publicCIDRs, privateCIDRs...), databaseCIDRs...)

	// Simple overlap check (all CIDRs should be unique)
	seen := make(map[string]bool)
	for _, cidr := range allCIDRs {
		assert.False(t, seen[cidr], "Duplicate CIDR found: %s", cidr)
		seen[cidr] = true
	}
}
