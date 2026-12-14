output "vpc_id" {
  description = "ID da VPC criada para a plataforma EKS"
  value       = aws_vpc.this.id
}

output "vpc_cidr_block" {
  description = "Bloco CIDR principal da VPC"
  value       = aws_vpc.this.cidr_block
}

output "public_subnet_ids" {
  description = "Lista ordenada de IDs das subnets públicas nas Availability Zones"
  value       = [for az in var.vpc.availability_zones : aws_subnet.public[az].id]
}

output "private_subnet_ids" {
  description = "Lista ordenada de IDs das subnets privadas nas Availability Zones"
  value       = [for az in var.vpc.availability_zones : aws_subnet.private[az].id]
}

output "nat_gateway_public_ips" {
  description = "Lista de endereços IP públicos (EIPs) associados aos NAT Gateways"
  value       = [for az in sort(keys(aws_eip.nat)) : aws_eip.nat[az].public_ip]
}
