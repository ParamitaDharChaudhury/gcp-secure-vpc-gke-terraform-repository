terraform {
  required_version = ">= 1.5.0"

  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 5.0"
    }
  }
}

provider "google" {
  project = var.project_id
  region  = var.region
}

locals {
  common_labels = {
    environment = var.environment
    managed_by  = "terraform"
    domain      = "ace-section-1-2"
  }
}

# ------------------------------------------------------------------------------
# 1. API Enablement (ACE Section 1: Setting up a cloud solution environment)
# ------------------------------------------------------------------------------
resource "google_project_service" "enabled_apis" {
  for_each = toset([
    "https://googleapis.com",
    "https://googleapis.com",
    "https://googleapis.com",
    "https://googleapis.com",
  ])

  project            = var.project_id
  service            = each.key
  disable_on_destroy = false
}

# ------------------------------------------------------------------------------
# 2. Custom VPC & Subnets (ACE Section 2: Planning and configuring networking)
# ------------------------------------------------------------------------------
resource "google_compute_network" "custom_vpc" {
  name                    = "ace-secure-vpc"
  auto_create_subnetworks = false
  routing_mode            = "REGIONAL"

  depends_on = [google_project_service.enabled_apis]
}

resource "google_compute_subnetwork" "gke_subnet" {
  name                     = "gke-private-subnet"
  ip_cidr_range            = "10.10.0.0/20"
  region                   = var.region
  network                  = google_compute_network.custom_vpc.id
  private_ip_google_access = true

  secondary_ip_range {
    range_name    = "gke-pods-range"
    ip_cidr_range = "10.20.0.0/16"
  }

  secondary_ip_range {
    range_name    = "gke-services-range"
    ip_cidr_range = "10.30.0.0/20"
  }
}

# ------------------------------------------------------------------------------
# 3. Cloud Router & Cloud NAT (Outbound access for private nodes without external IPs)
# ------------------------------------------------------------------------------
resource "google_compute_router" "nat_router" {
  name    = "ace-cloud-router"
  region  = var.region
  network = google_compute_network.custom_vpc.id
}

resource "google_compute_router_nat" "cloud_nat" {
  name                               = "ace-cloud-nat"
  router                             = google_compute_router.nat_router.name
  region                             = var.region
  nat_ip_allocate_option             = "AUTO_ONLY"
  source_subnetwork_ip_ranges_to_nat = "ALL_SUBNETWORKS_ALL_IP_RANGES"
}

# ------------------------------------------------------------------------------
# 4. Zero-Trust Firewall Rules (SSH allowed ONLY via Google IAP)
# ------------------------------------------------------------------------------
resource "google_compute_firewall" "allow_iap_ssh" {
  name    = "allow-iap-ssh-ingress"
  network = google_compute_network.custom_vpc.id

  direction = "INGRESS"
  priority  = 1000

  allow {
    protocol = "tcp"
    ports    = ["22"]
  }

  # Google Identity-Aware Proxy (IAP) TCP forwarding IP range
  source_ranges = ["35.235.240.0/20"]
  target_tags   = ["iap-ssh-allowed"]
}

# ------------------------------------------------------------------------------
# 5. Least-Privilege Service Account for GKE Nodes (ACE Section 4)
# ------------------------------------------------------------------------------
resource "google_service_account" "gke_node_sa" {
  account_id   = "gke-least-priv-node-sa"
  display_name = "Least-Privilege GKE Node Service Account"

  depends_on = [google_project_service.enabled_apis]
}

resource "google_project_iam_member" "gke_node_roles" {
  for_each = toset([
    "roles/logging.logWriter",
    "roles/monitoring.metricWriter",
    "roles/monitoring.viewer",
    "roles/artifactregistry.reader",
  ])

  project = var.project_id
  role    = each.key
  member  = "serviceAccount:${google_service_account.gke_node_sa.email}"
}

# ------------------------------------------------------------------------------
# 6. Private Zonal GKE Cluster (ACE Section 2 & 3)
# ------------------------------------------------------------------------------
resource "google_container_cluster" "private_gke" {
  name     = "ace-private-gke-cluster"
  location = var.zone

  network    = google_compute_network.custom_vpc.id
  subnetwork = google_compute_subnetwork.gke_subnet.id

  # Remove default node pool immediately to enforce custom least-privilege node pool
  remove_default_node_pool = true
  initial_node_count       = 1

  deletion_protection = false
  resource_labels     = local.common_labels

  ip_allocation_policy {
    cluster_secondary_range_name  = "gke-pods-range"
    services_secondary_range_name = "gke-services-range"
  }

  private_cluster_config {
    enable_private_nodes    = true
    enable_private_endpoint = false
    master_ipv4_cidr_block  = "172.16.0.0/28"
  }

  master_authorized_networks_config {
    cidr_blocks {
      cidr_block   = "0.0.0.0/0"
      display_name = "Cloud Shell / Admin Access (Restrict in Prod)"
    }
  }

  depends_on = [
    google_project_service.enabled_apis,
    google_project_iam_member.gke_node_roles
  ]
}

resource "google_container_node_pool" "primary_nodes" {
  name       = "spot-cost-optimized-pool"
  location   = var.zone
  cluster    = google_container_cluster.private_gke.name
  node_count = 1

  node_config {
    preemptible  = true
    machine_type = "e2-medium"

    service_account = google_service_account.gke_node_sa.email
    oauth_scopes    = ["https://googleapis.com"]

    labels = local.common_labels
    tags   = ["iap-ssh-allowed"]

    shielded_instance_config {
      enable_secure_boot          = true
      enable_integrity_monitoring = true
    }
  }
}
