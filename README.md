[![Terraform IaC CI](https://github.com/ParamitaDharChaudhury/gcp-secure-vpc-gke-terraform-repository/actions/workflows/terraform-ci.yml/badge.svg)](https://github.com/ParamitaDharChaudhury/gcp-secure-vpc-gke-terraform-repository/actions/workflows/terraform-ci.yml)

# Secure GCP VPC & Private GKE Infrastructure (Terraform)

## Project Overview
An Infrastructure-as-Code (IaC) solution built with **Terraform** that provisions a hardened Google Cloud networking and container foundation. It eliminates default networks, enforces private node isolation, restricts administrative access to Identity-Aware Proxy (IAP), and automates outbound internet routing via Cloud NAT.

## Architecture Diagram

```mermaid
flowchart LR
    IAP[Identity-Aware Proxy\n35.235.240.0/20] -->|Allowed Ingress| FW[VPC Firewall Rules]
    subgraph VPC [Custom Mode VPC]
        SUB[Private Subnet\nPrimary + Pod/Service Ranges]
        GKE[Private GKE Cluster\nLeast-Privilege Node SA]
        NAT[Cloud Router + Cloud NAT]
    end
    FW --> SUB
    SUB --> GKE
    GKE -->|Outbound Egress| NAT --> INET((Internet))
```

## Google Cloud Services & ACE Exam Domains
* **Custom VPC & Subnets (Section 2):** Disables auto-created subnetworks and defines dedicated secondary CIDR ranges for GKE Pods and Services.
* **Cloud NAT & Cloud Router (Section 2):** Enables private cluster nodes without external IP addresses to pull container images and OS updates securely.
* **Least-Privilege Firewall & IAM (Section 1 & 4):** Blocks public SSH (`0.0.0.0/0`), restricts administrative access to Google's IAP CIDR range, and assigns a custom Service Account to GKE nodes.
* **API & Environment Governance (Section 1):** Declaratively enables required Compute and Container APIs and applies consistent resource labels.

## Deployment Instructions (Cloud Shell)

1. **Clone the repository and navigate into the directory:**
   ```bash
   git clone https://github.com/ParamitaDharChaudhury/gcp-secure-vpc-gke-terraform-repository.git
   cd gcp-secure-vpc-gke-terraform-repository
   ```

2. **Initialize Terraform and preview the execution plan:**
   ```bash
   terraform init
   terraform plan -var="project_id=YOUR_PROJECT_ID"
   ```

3. **Apply the infrastructure configuration:**
   ```bash
   terraform apply -var="project_id=YOUR_PROJECT_ID"
   ```

4. **Clean up resources after testing to avoid ongoing charges:**
   ```bash
   terraform destroy -var="project_id=YOUR_PROJECT_ID"
   ```
