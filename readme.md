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
- Add AWS Public Subnet route table to point to TGW
- To use terraform code: https://learn.microsoft.com/en-us/azure/vpn-gateway/tutorial-site-to-site-portal

### Clean-up
```sh
terraformd destroy
```