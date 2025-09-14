Install Vault CLI (Temp):https://developer.hashicorp.com/vault/install

Create Azure VPN Gateway: https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/virtual_network_gateway.html

Understand How S2S work: 
- https://learn.microsoft.com/en-us/azure/vpn-gateway/tutorial-site-to-site-portal

Understand how to configure BGP:
- https://learn.microsoft.com/en-us/azure/vpn-gateway/vpn-gateway-howto-aws-bgp
- https://repost.aws/knowledge-center/vpn-azure-aws-bgp

Troubleshoot connection failure:
- https://repost.aws/knowledge-center/vpn-ike-connection-failures

Azure DNS Private Rsolver endpoints and rulesets:
- https://learn.microsoft.com/en-us/azure/dns/private-resolver-endpoints-rulesets

Login
```sh
ssh -i ~/.ssh/boundary_key azureuser@20.83.50.199

# Test Connectivity 
ping 
```

### Use Case

- AWS VPC
- Azure VPC

### To do list
- Add AWS Public Subnet route table to point to TGW
- To use terraform code: https://learn.microsoft.com/en-us/azure/vpn-gateway/tutorial-site-to-site-portal
- Add Route 53 Resolver

### Clean-up
DNS Resolver
S2S