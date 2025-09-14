output "tgw_id" {
  value = module.tgw.ec2_transit_gateway_id
  description = "The ID of the Transit Gateway"
}

# Output the IP addresses of the inbound endpoint
output "resolver_inbound_ips" {
  value = aws_route53_resolver_endpoint.inbound.ip_address[*].ip
}