##########################
### AZURE DNS RESOLVER ###
##########################

# Create DNS Resolver
resource "azurerm_private_dns_resolver" "resolver" {
  name                = "dns-resolver"
  resource_group_name = azurerm_resource_group.example.name
  location            = azurerm_resource_group.example.location
  virtual_network_id  = module.avm-res-network-virtualnetwork.resource_id
}

# Create Outbound Endpoint
resource "azurerm_private_dns_resolver_outbound_endpoint" "outbound" {
  name                    = "outbound-endpoint"
  private_dns_resolver_id = azurerm_private_dns_resolver.resolver.id
  location               = azurerm_resource_group.example.location
  subnet_id              = module.avm-res-network-virtualnetwork.subnets["subnet3"].resource_id
}

# Create DNS Forwarding Ruleset
resource "azurerm_private_dns_resolver_dns_forwarding_ruleset" "aws" {
  name                = "aws-ruleset"
  resource_group_name = azurerm_resource_group.example.name
  location           = azurerm_resource_group.example.location
  
  private_dns_resolver_outbound_endpoint_ids = [
    azurerm_private_dns_resolver_outbound_endpoint.outbound.id
  ]
}

# Create Forwarding Rule for HCP Vault domain
resource "azurerm_private_dns_resolver_forwarding_rule" "hashicorp" {
  name                      = "vault-forwarding-rule"
  dns_forwarding_ruleset_id = azurerm_private_dns_resolver_dns_forwarding_ruleset.aws.id
  domain_name              = "z1.hashicorp.cloud."  # domain match
  
  # Forward to both inbound resolver endpoints for redundancy
  dynamic "target_dns_servers" {
    for_each = aws_route53_resolver_endpoint.inbound.ip_address
    content {
      ip_address = target_dns_servers.value.ip
      port       = 53
    }
  }
}

# Link the ruleset to the virtual network
resource "azurerm_private_dns_resolver_virtual_network_link" "aws" {
  name                      = "aws-vnet-link"
  dns_forwarding_ruleset_id = azurerm_private_dns_resolver_dns_forwarding_ruleset.aws.id
  virtual_network_id        = module.avm-res-network-virtualnetwork.resource_id
}

############################
##### AWS DNS RESOLVER #####
############################

# Security group for AWS DNS Resolver endpoints
resource "aws_security_group" "dns_resolver" {
  name        = "dns-resolver-sg"
  description = "Security group for Route 53 Resolver endpoints"
  vpc_id      = module.vpc.vpc_id

  ingress {
    description = "DNS UDP from Azure"
    from_port   = 53
    to_port     = 53
    protocol    = "udp"
    cidr_blocks = ["10.1.0.0/16"]  # Azure VNet CIDR
  }

  ingress {
    description = "DNS TCP from Azure"
    from_port   = 53
    to_port     = 53
    protocol    = "tcp"
    cidr_blocks = ["10.1.0.0/16"]  # Azure VNet CIDR
  }

  egress {
    description = "Allow all outbound"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "dns-resolver-sg"
  }
}

# AWS Route 53 Resolver Inbound Endpoint
resource "aws_route53_resolver_endpoint" "inbound" {
  name               = "inbound-endpoint"
  direction          = "INBOUND"
  security_group_ids = [aws_security_group.dns_resolver.id]

  ip_address {
    subnet_id = module.vpc.private_subnets[0]  # Using 10.0.2.0/24 subnet
  }
  ip_address {
    subnet_id = module.vpc.private_subnets[1]  # Using 10.0.2.0/24 subnet
  }
}


