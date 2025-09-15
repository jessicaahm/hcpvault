### Architecture Diagram
<img src= "./img/architecture.png">

### Use Case
This repository show connecting to HCP Vault in a multi-cloud environment as followed:

1. HCP Vault is connected to AWS through transit gateway
2. Azure instance is able to access HCP Vault

#### To test the connectivity

Login
```sh
# SSH into Azure
ssh -i ~/.ssh/boundary_key azureuser@${AzureInstanceIP}

# Ping EC2 Instance IP Address
ping ${EC2InstanceIP}

# Access HashiCorp Vault
curl ${HCPVaultPrivateURL}
```

### To do list
Use HCP Provider instead of manually adding the connection: https://registry.terraform.io/providers/hashicorp/hcp/latest/docs/resources/aws_network_peering?product_intent=hcp

### Clean-up
```sh
terraform destroy
```

### References:
[Integrating AWS Transit Gateway with AWS PrivateLink and Amazon Route 53 Resolver](https://aws.amazon.com/blogs/networking-and-content-delivery/integrating-aws-transit-gateway-with-aws-privatelink-and-amazon-route-53-resolver/)
[Install Vault CLI](https://developer.hashicorp.com/vault/install)
[Create Azure VPN Gateway](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/virtual_network_gateway.html)
[Site to Site in Azure](https://learn.microsoft.com/en-us/azure/vpn-gateway/tutorial-site-to-site-portal)
[Understand how to configure BGP - Azure](https://learn.microsoft.com/en-us/azure/vpn-gateway/vpn-gateway-howto-aws-bgp)
[Understand how to configure BGP - AWS](https://repost.aws/knowledge-center/vpn-azure-aws-bgp)
[Troubleshoot connection failure](https://repost.aws/knowledge-center/vpn-ike-connection-failures)
[Azure DNS Private Rsolver endpoints and rulesets](https://learn.microsoft.com/en-us/azure/dns/private-resolver-endpoints-rulesets)