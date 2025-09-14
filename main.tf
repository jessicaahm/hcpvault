#####################
### AWS RESOURCES ###
#####################
data "aws_caller_identity" "current" {}

module "vpc" { # Create VPC
  source = "terraform-aws-modules/vpc/aws"

  name = "my-vpc"
  cidr = "10.0.0.0/16"

  azs             = ["${var.region}a"]
  private_subnets = ["10.0.1.0/24","10.0.2.0/24"]  # Added new private subnet 
  public_subnets  = ["10.0.101.0/24"]

  enable_nat_gateway = true

  tags = {
    Terraform = "true"
    Environment = "dev"
  }
}

module "tgw" { # Create TGW
  source  = "terraform-aws-modules/transit-gateway/aws"
  version = "~> 2.0"

  name        = "my-tgw"
  description = "My TGW shared with several other AWS accounts"

  enable_auto_accept_shared_attachments = true
  enable_default_route_table_association = true
  enable_default_route_table_propagation = true

  vpc_attachments = {
    vpc = {
      vpc_id       = module.vpc.vpc_id
      subnet_ids   = [module.vpc.private_subnets[0]]  # Use only the first private subnet for TGW attachment
      dns_support  = true
      enable_route_table_association = true
      enable_route_table_propagation = true
      transit_gateway_default_route_table_association = true
      transit_gateway_default_route_table_propagation = true
    #   ipv6_support = true
    }
  }
  tags = {
    Purpose = "tgw-complete-example"
  }
}

# Security Group for EC2 instance
resource "aws_security_group" "ec2_sg" {
  name        = "ec2-security-group"
  description = "Security group for EC2 instance"
  vpc_id      = module.vpc.vpc_id

  # Inbound rules
  ingress {
    description = "HTTPS"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    description = "HTTP"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    description = "VAULT_HVN5696"
    from_port   = 5696
    to_port     = 5696
    protocol    = "tcp"
    cidr_blocks = ["172.25.16.0/20"]
  }

  ingress {
    description = "VAULT_HVN8200"
    from_port   = 8200
    to_port     = 8200
    protocol    = "udp"
    cidr_blocks = ["172.25.16.0/20"]
  }

  ingress {
    description = "ICMP from Azure"
    from_port   = -1
    to_port     = -1
    protocol    = "icmp"
    cidr_blocks = ["10.1.0.0/16"]  # Azure VNet CIDR
  }
  
  # Outbound rules
  egress {
    description = "All outbound traffic"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name        = "ec2-security-group"
    Terraform   = "true"
    Environment = "dev"
  }
}

module "ec2_instance" {
  source  = "terraform-aws-modules/ec2-instance/aws"

  name = "single-instance"

  instance_type = "t3.micro"
  # key_name      = aws_key_pair.main.key_name  # Commented out - no SSH access
  monitoring    = true
  subnet_id     = module.vpc.public_subnets[0]
  create_eip    = true

  # Attach the security group
  vpc_security_group_ids = [aws_security_group.ec2_sg.id]

  # Enable Session Manager for browser-based access instead of SSH
  create_iam_instance_profile = true
  iam_role_policies = {
    SSMInstanceProfile = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
  }

  tags = {
    Terraform   = "true"
    Environment = "dev"
  }
}

########################
### AWS S-2-S CONFIG ###
########################

resource "aws_customer_gateway" "aws_custgw" {
  bgp_asn    = 65000 #ASN must match azure
  ip_address = azurerm_public_ip.s2s-public-ip.ip_address #public ip address of azure vpn gateway
  type       = "ipsec.1"

  tags = {
    Name = "aws-customer-gateway"
  }
}

# AWS VPN Connection
resource "aws_vpn_connection" "azure" {
  customer_gateway_id = aws_customer_gateway.aws_custgw.id
  transit_gateway_id  = module.tgw.ec2_transit_gateway_id
  type               = "ipsec.1"
  
  tunnel1_preshared_key = var.vpn_shared_key
  tunnel1_inside_cidr   = "169.254.21.0/30"
  tunnel1_phase1_dh_group_numbers = [14]
  tunnel1_phase1_encryption_algorithms = ["AES256"]
  tunnel1_phase1_integrity_algorithms = ["SHA2-256"]
  tunnel1_phase2_encryption_algorithms = ["AES256"]
  tunnel1_phase2_integrity_algorithms = ["SHA2-256"]
  tunnel1_phase2_dh_group_numbers = [14]
  tunnel1_ike_versions = ["ikev2"]
  tunnel2_preshared_key = var.vpn_shared_key
  tunnel2_inside_cidr   = "169.254.22.0/30"

  tags = {
    Name = "aws-to-azure-vpn"
  }
}

#######################
### AWS VPC ROUTING ###
#######################

resource "aws_route" "to_azure_public" {
  route_table_id         = module.vpc.public_route_table_ids[0]
  destination_cidr_block = "10.1.0.0/16"  # Azure VNet CIDR
  transit_gateway_id     = module.tgw.ec2_transit_gateway_id
}

resource "aws_route" "to_azure_private" {
  route_table_id         = module.vpc.private_route_table_ids[0]
  destination_cidr_block = "10.1.0.0/16"  # Azure VNet CIDR
  transit_gateway_id     = module.tgw.ec2_transit_gateway_id
}

#######################
### AZURE RESOURCES ###
#######################

resource "azurerm_resource_group" "example" {
  name     = "myResourceGroup"
  location = var.azure_region
}

module "avm-res-network-virtualnetwork" {
  source = "Azure/avm-res-network-virtualnetwork/azurerm"

  address_space       = ["10.1.0.0/16"]
  location            = var.azure_region
  name                = "hub-vnet"
  resource_group_name = azurerm_resource_group.example.name
  subnets = {
    "subnet1" = {
      name             = "GatewaySubnet"  # Required name for VPN Gateway subnet
      address_prefixes = ["10.1.0.0/24"]
    }
    "subnet2" = {
      name             = "WorkloadSubnet"
      address_prefixes = ["10.1.1.0/24"]
      route_table_id   = azurerm_route_table.to_aws.id  # Associate route table directly in subnet configuration
    }
     "subnet3" = {
      name             = "ResolverSubnet"
      address_prefixes = ["10.1.2.0/24"]
      route_table_id   = azurerm_route_table.to_aws.id  # Associate route table directly in subnet configuration
      delegation      = [
        {
          name = "Microsoft.Network.dnsResolvers"
          service_delegation = {
            name    = "Microsoft.Network/dnsResolvers"
            actions = ["Microsoft.Network/virtualNetworks/subnets/join/action"]
          }
        }
      ]
    }
  }
}

resource "azurerm_public_ip" "s2s-public-ip" {
  name                = "s2s-public-ip"
  location            = azurerm_resource_group.example.location
  resource_group_name = azurerm_resource_group.example.name
  sku              = "Standard"
  allocation_method = "Static"
  zones             = [ "1" ]
}
##########################  
### Azure S-2-S CONFIG ###
##########################

# Create Log Analytics Workspace for diagnostics
resource "azurerm_log_analytics_workspace" "vpn" {
  name                = "vpn-logs-workspace"
  location            = azurerm_resource_group.example.location
  resource_group_name = azurerm_resource_group.example.name
  sku                = "PerGB2018"
  retention_in_days   = 30
}

# Create Storage Account for diagnostics
resource "azurerm_storage_account" "vpnlogs" {
  name                     = "vpnlogssa${random_string.random.result}"
  resource_group_name      = azurerm_resource_group.example.name
  location                = azurerm_resource_group.example.location
  account_tier            = "Standard"
  account_replication_type = "LRS"
}

# Random string for storage account name
resource "random_string" "random" {
  length  = 8
  special = false
  upper   = false
}

resource "azurerm_virtual_network_gateway" "azure_networkgw" {
  name                = "test"
  location            = azurerm_resource_group.example.location
  resource_group_name = azurerm_resource_group.example.name

  type     = "Vpn"
  vpn_type = "RouteBased"

  active_active = false
  enable_bgp    = true
  sku           = "VpnGw1AZ"

  ip_configuration {
    name                          = "vnetGatewayConfig"
    public_ip_address_id          = azurerm_public_ip.s2s-public-ip.id
    private_ip_address_allocation = "Dynamic"
    subnet_id                     = module.avm-res-network-virtualnetwork.subnets["subnet1"].resource_id
  }

  bgp_settings {
    asn = 65000
    peering_addresses {
      ip_configuration_name = "vnetGatewayConfig" 
      apipa_addresses      = ["169.254.21.2", "169.254.22.2"]
    }
  }
}

resource "azurerm_local_network_gateway" "aws_localgw" {
  name                = "awsLocalGateway"
  resource_group_name = azurerm_resource_group.example.name
  location            = azurerm_resource_group.example.location
  gateway_address     = aws_vpn_connection.azure.tunnel1_address #Public IP Address of AWS
  address_space      = [module.vpc.vpc_cidr_block]  # AWS VPC CIDR
  bgp_settings {
    asn             = 64512
    bgp_peering_address = "169.254.21.1" # For Tunnel 1
   }
}

resource "azurerm_virtual_network_gateway_connection" "to_aws" {
  name                = "to-aws"
  location            = azurerm_resource_group.example.location
  resource_group_name = azurerm_resource_group.example.name

  type                       = "IPsec"
  virtual_network_gateway_id = azurerm_virtual_network_gateway.azure_networkgw.id
  local_network_gateway_id   = azurerm_local_network_gateway.aws_localgw.id

  shared_key = var.vpn_shared_key
  enable_bgp = true

  custom_bgp_addresses {
    primary = "169.254.21.2"
  }

  routing_weight = 0

  ipsec_policy {
    dh_group         = "DHGroup14"
    ike_encryption   = "AES256"
    ike_integrity    = "SHA256"
    ipsec_encryption = "AES256"
    ipsec_integrity  = "SHA256"
    pfs_group        = "PFS2048"
    sa_lifetime      = "27000"
  }
}

# Create a route table for Azure
resource "azurerm_route_table" "to_aws" {
  name                = "to-aws"
  location            = azurerm_resource_group.example.location
  resource_group_name = azurerm_resource_group.example.name

  route {
    name                   = "to-aws-vpc"
    address_prefix         = module.vpc.vpc_cidr_block  # AWS VPC CIDR
    next_hop_type          = "VirtualNetworkGateway"
  }

  tags = {
    Environment = "dev"
  }
}

# Enable diagnostic settings for VPN Gateway
resource "azurerm_monitor_diagnostic_setting" "vpn" {
  name                       = "vpn-diagnostics"
  target_resource_id        = azurerm_virtual_network_gateway.azure_networkgw.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.vpn.id
  storage_account_id        = azurerm_storage_account.vpnlogs.id

  enabled_log {
    category_group = "allLogs"
  }

  enabled_log {
    category_group = "audit"
  }
}
