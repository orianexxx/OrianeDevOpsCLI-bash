#!/usr/bin/env python3
"""
VPC Monitor - Comprehensive monitoring for AWS VPC infrastructure.

This monitor provides:
- List all VPCs across regions with configurations
- Monitor subnets, route tables, and network ACLs
- Check security groups and their rules
- Monitor NAT gateways, internet gateways, and VPC endpoints
- Include network configurations and connectivity details
"""

import sys
import os
from pathlib import Path
from typing import List, Dict, Any, Optional
from datetime import datetime, timezone
import boto3
from botocore.exceptions import ClientError

# Add parent directory to path for imports
project_root = Path(__file__).parent.parent.parent
sys.path.insert(0, str(project_root))

try:
    from base_monitor import BaseMonitor
    from utils import (
        format_timestamp, 
        safe_get, 
        handle_aws_error,
        retry_aws_operation,
        paginate_aws_response,
        filter_resources_by_tags
    )
except ImportError as e:
    print(f"Import error: {e}")
    print(f"Current working directory: {os.getcwd()}")
    print(f"Python path: {sys.path[:3]}...")
    raise


class VPCMonitor(BaseMonitor):
    """
    Comprehensive VPC infrastructure monitoring across all AWS regions.
    """
    
    def __init__(self, regions: Optional[List[str]] = None, profile: Optional[str] = None):
        """
        Initialize VPC monitor.
        
        Args:
            regions: List of AWS regions to monitor. If None, monitors all regions.
            profile: AWS profile name
        """
        super().__init__('ec2', region='us-east-1', profile=profile)  # EC2 service handles VPC
        self.regions = regions or self._get_all_regions()
        self.regional_clients = {}
        
        # Initialize regional EC2 clients
        for region in self.regions:
            try:
                self.regional_clients[region] = self.session.client('ec2', region_name=region)
            except Exception as e:
                self.logger.warning(f"Failed to initialize EC2 client for {region}: {str(e)}")
    
    def _get_all_regions(self) -> List[str]:
        """
        Get all available AWS regions.
        
        Returns:
            List of region names
        """
        try:
            response = self.client.describe_regions()
            regions = [region['RegionName'] for region in response['Regions']]
            self.logger.info(f"Found {len(regions)} AWS regions")
            return regions
        except Exception as e:
            self.logger.error(f"Failed to get regions: {str(e)}")
            return ['us-east-1', 'us-west-2', 'eu-west-1']  # Fallback to common regions
    
    def run(self, 
            vpc_ids: Optional[List[str]] = None, 
            tag_filters: Optional[Dict[str, str]] = None,
            include_subnets: bool = True,
            include_security_groups: bool = True,
            include_route_tables: bool = True,
            include_nacls: bool = True,
            include_gateways: bool = True,
            include_endpoints: bool = True) -> None:
        """
        Monitor VPC infrastructure across all specified regions.
        
        Args:
            vpc_ids: Optional list of specific VPC IDs to monitor
            tag_filters: Optional tag filters to apply
            include_subnets: Whether to include subnet information
            include_security_groups: Whether to include security group details
            include_route_tables: Whether to include route table information
            include_nacls: Whether to include Network ACL information
            include_gateways: Whether to include gateway information
            include_endpoints: Whether to include VPC endpoint information
        """
        try:
            self.logger.info("Starting comprehensive VPC infrastructure monitoring across regions")
            
            all_vpcs = []
            region_summaries = {}
            
            for region in self.regions:
                try:
                    self.logger.info(f"Monitoring VPC infrastructure in region: {region}")
                    
                    # Get VPCs for this region
                    region_vpcs = self._get_region_vpcs(
                        region, vpc_ids, tag_filters, include_subnets, include_security_groups,
                        include_route_tables, include_nacls, include_gateways, include_endpoints
                    )
                    
                    all_vpcs.extend(region_vpcs)
                    
                    # Create region summary
                    region_summaries[region] = {
                        'total_vpcs': len(region_vpcs),
                        'default_vpc_count': len([v for v in region_vpcs if v.get('is_default', False)]),
                        'custom_vpc_count': len([v for v in region_vpcs if not v.get('is_default', False)]),
                        'total_subnets': sum(len(v.get('subnets', [])) for v in region_vpcs),
                        'total_security_groups': sum(len(v.get('security_groups', [])) for v in region_vpcs),
                        'vpc_states': list(set([v['state'] for v in region_vpcs if 'state' in v])),
                        'cidr_blocks': list(set([v['cidr_block'] for v in region_vpcs if v.get('cidr_block')]))
                    }
                    
                except Exception as e:
                    error_info = self.log_error(e, f"monitor_region_{region}")
                    region_summaries[region] = {'error': error_info}
                    continue
            
            # Create comprehensive results
            results = {
                'timestamp': format_timestamp(),
                'service': 'VPC',
                'monitoring_scope': {
                    'regions_monitored': self.regions,
                    'vpc_filters': {
                        'specific_vpcs': vpc_ids,
                        'tag_filters': tag_filters
                    },
                    'include_details': {
                        'subnets': include_subnets,
                        'security_groups': include_security_groups,
                        'route_tables': include_route_tables,
                        'network_acls': include_nacls,
                        'gateways': include_gateways,
                        'endpoints': include_endpoints
                    }
                },
                'summary': {
                    'total_vpcs': len(all_vpcs),
                    'total_regions': len(self.regions),
                    'default_vpcs': len([v for v in all_vpcs if v.get('is_default', False)]),
                    'custom_vpcs': len([v for v in all_vpcs if not v.get('is_default', False)]),
                    'total_subnets': sum(len(v.get('subnets', [])) for v in all_vpcs),
                    'total_security_groups': sum(len(v.get('security_groups', [])) for v in all_vpcs),
                    'regions_with_vpcs': [r for r in region_summaries.keys() 
                                        if 'error' not in region_summaries[r] and region_summaries[r]['total_vpcs'] > 0]
                },
                'region_summaries': region_summaries,
                'vpcs': all_vpcs
            }
            
            # Output results
            self.output_result(results)
            
            self.logger.info(f"Successfully monitored {len(all_vpcs)} VPCs across {len(self.regions)} regions")
            
        except Exception as e:
            error_info = self.log_error(e, operation="monitor_vpc_comprehensive")
            self.output_result({'error': error_info})
    
    def _get_region_vpcs(self, 
                        region: str, 
                        vpc_ids: Optional[List[str]] = None,
                        tag_filters: Optional[Dict[str, str]] = None,
                        include_subnets: bool = True,
                        include_security_groups: bool = True,
                        include_route_tables: bool = True,
                        include_nacls: bool = True,
                        include_gateways: bool = True,
                        include_endpoints: bool = True) -> List[Dict[str, Any]]:
        """
        Get VPC information for a specific region.
        
        Args:
            region: AWS region name
            vpc_ids: Optional list of VPC IDs
            tag_filters: Optional tag filters
            include_subnets: Include subnet information
            include_security_groups: Include security group details
            include_route_tables: Include route table information
            include_nacls: Include Network ACL information
            include_gateways: Include gateway information
            include_endpoints: Include VPC endpoint information
            
        Returns:
            List of VPC information dictionaries
        """
        try:
            client = self.regional_clients.get(region)
            if not client:
                raise Exception(f"No client available for region {region}")
            
            # Prepare describe_vpcs parameters
            params = {}
            if vpc_ids:
                params['VpcIds'] = vpc_ids
            
            response = client.describe_vpcs(**params)
            
            vpcs = []
            for vpc in response['Vpcs']:
                vpc_info = self._extract_vpc_details(vpc, region)
                
                # Add detailed information if requested
                if include_subnets:
                    vpc_info['subnets'] = self._get_vpc_subnets(vpc['VpcId'], client)
                
                if include_security_groups:
                    vpc_info['security_groups'] = self._get_vpc_security_groups(vpc['VpcId'], client)
                
                if include_route_tables:
                    vpc_info['route_tables'] = self._get_vpc_route_tables(vpc['VpcId'], client)
                
                if include_nacls:
                    vpc_info['network_acls'] = self._get_vpc_network_acls(vpc['VpcId'], client)
                
                if include_gateways:
                    vpc_info['gateways'] = self._get_vpc_gateways(vpc['VpcId'], client)
                
                if include_endpoints:
                    vpc_info['endpoints'] = self._get_vpc_endpoints(vpc['VpcId'], client)
                
                vpcs.append(vpc_info)
            
            # Apply tag filters if specified
            if tag_filters:
                vpcs = filter_resources_by_tags(vpcs, tag_filters)
            
            return vpcs
            
        except Exception as e:
            raise Exception(f"Failed to get VPCs in region {region}: {str(e)}")
    
    def _extract_vpc_details(self, vpc: Dict[str, Any], region: str) -> Dict[str, Any]:
        """
        Extract detailed information from a VPC.
        
        Args:
            vpc: VPC data from AWS API
            region: AWS region name
            
        Returns:
            Comprehensive VPC information dictionary
        """
        # Basic VPC information
        vpc_info = {
            'vpc_id': vpc.get('VpcId'),
            'region': region,
            'cidr_block': vpc.get('CidrBlock'),
            'state': vpc.get('State'),
            'is_default': vpc.get('IsDefault', False),
            'dhcp_options_id': vpc.get('DhcpOptionsId'),
            'instance_tenancy': vpc.get('InstanceTenancy'),
            'owner_id': vpc.get('OwnerId')
        }
        
        # IPv6 CIDR blocks
        ipv6_cidrs = vpc.get('Ipv6CidrBlockAssociationSet', [])
        vpc_info['ipv6_cidr_blocks'] = [
            {
                'cidr_block': assoc.get('Ipv6CidrBlock'),
                'state': safe_get(assoc, 'Ipv6CidrBlockState.State'),
                'association_id': assoc.get('AssociationId')
            } for assoc in ipv6_cidrs
        ]
        
        # Additional CIDR blocks
        cidr_associations = vpc.get('CidrBlockAssociationSet', [])
        vpc_info['cidr_block_associations'] = [
            {
                'cidr_block': assoc.get('CidrBlock'),
                'state': safe_get(assoc, 'CidrBlockState.State'),
                'association_id': assoc.get('AssociationId')
            } for assoc in cidr_associations
        ]
        
        # Tags
        vpc_info['tags'] = {
            tag['Key']: tag['Value'] 
            for tag in vpc.get('Tags', [])
        }
        
        # Add Name tag separately for convenience
        vpc_info['name'] = vpc_info['tags'].get('Name', vpc_info['vpc_id'])
        
        return vpc_info
    
    def _get_vpc_subnets(self, vpc_id: str, client) -> List[Dict[str, Any]]:
        """
        Get subnets for a VPC.
        
        Args:
            vpc_id: VPC ID
            client: Regional EC2 client
            
        Returns:
            List of subnet information
        """
        try:
            response = client.describe_subnets(
                Filters=[{'Name': 'vpc-id', 'Values': [vpc_id]}]
            )
            
            subnets = []
            for subnet in response['Subnets']:
                subnet_info = {
                    'subnet_id': subnet.get('SubnetId'),
                    'cidr_block': subnet.get('CidrBlock'),
                    'availability_zone': subnet.get('AvailabilityZone'),
                    'availability_zone_id': subnet.get('AvailabilityZoneId'),
                    'available_ip_address_count': subnet.get('AvailableIpAddressCount'),
                    'state': subnet.get('State'),
                    'map_public_ip_on_launch': subnet.get('MapPublicIpOnLaunch', False),
                    'default_for_az': subnet.get('DefaultForAz', False),
                    'assign_ipv6_address_on_creation': subnet.get('AssignIpv6AddressOnCreation', False),
                    'outpost_arn': subnet.get('OutpostArn'),
                    'tags': {tag['Key']: tag['Value'] for tag in subnet.get('Tags', [])},
                    'name': {tag['Key']: tag['Value'] for tag in subnet.get('Tags', [])}.get('Name', subnet.get('SubnetId'))
                }
                
                # IPv6 CIDR blocks
                ipv6_cidrs = subnet.get('Ipv6CidrBlockAssociationSet', [])
                subnet_info['ipv6_cidr_blocks'] = [
                    {
                        'cidr_block': assoc.get('Ipv6CidrBlock'),
                        'state': safe_get(assoc, 'Ipv6CidrBlockState.State'),
                        'association_id': assoc.get('AssociationId')
                    } for assoc in ipv6_cidrs
                ]
                
                subnets.append(subnet_info)
            
            return subnets
            
        except Exception as e:
            self.logger.warning(f"Failed to get subnets for VPC {vpc_id}: {str(e)}")
            return [{'error': f'Failed to retrieve subnets: {str(e)}'}]
    
    def _get_vpc_security_groups(self, vpc_id: str, client) -> List[Dict[str, Any]]:
        """
        Get security groups for a VPC.
        
        Args:
            vpc_id: VPC ID
            client: Regional EC2 client
            
        Returns:
            List of security group information
        """
        try:
            response = client.describe_security_groups(
                Filters=[{'Name': 'vpc-id', 'Values': [vpc_id]}]
            )
            
            security_groups = []
            for sg in response['SecurityGroups']:
                sg_info = {
                    'group_id': sg.get('GroupId'),
                    'group_name': sg.get('GroupName'),
                    'description': sg.get('Description'),
                    'owner_id': sg.get('OwnerId'),
                    'tags': {tag['Key']: tag['Value'] for tag in sg.get('Tags', [])},
                    'name': {tag['Key']: tag['Value'] for tag in sg.get('Tags', [])}.get('Name', sg.get('GroupName'))
                }
                
                # Inbound rules
                sg_info['ingress_rules'] = []
                for rule in sg.get('IpPermissions', []):
                    rule_info = {
                        'protocol': rule.get('IpProtocol'),
                        'from_port': rule.get('FromPort'),
                        'to_port': rule.get('ToPort'),
                        'ip_ranges': [r.get('CidrIp') for r in rule.get('IpRanges', [])],
                        'ipv6_ranges': [r.get('CidrIpv6') for r in rule.get('Ipv6Ranges', [])],
                        'security_groups': [
                            {
                                'group_id': g.get('GroupId'),
                                'group_name': g.get('GroupName'),
                                'description': g.get('Description')
                            } for g in rule.get('UserIdGroupPairs', [])
                        ],
                        'prefix_list_ids': [p.get('PrefixListId') for p in rule.get('PrefixListIds', [])]
                    }
                    sg_info['ingress_rules'].append(rule_info)
                
                # Outbound rules
                sg_info['egress_rules'] = []
                for rule in sg.get('IpPermissionsEgress', []):
                    rule_info = {
                        'protocol': rule.get('IpProtocol'),
                        'from_port': rule.get('FromPort'),
                        'to_port': rule.get('ToPort'),
                        'ip_ranges': [r.get('CidrIp') for r in rule.get('IpRanges', [])],
                        'ipv6_ranges': [r.get('CidrIpv6') for r in rule.get('Ipv6Ranges', [])],
                        'security_groups': [
                            {
                                'group_id': g.get('GroupId'),
                                'group_name': g.get('GroupName'),
                                'description': g.get('Description')
                            } for g in rule.get('UserIdGroupPairs', [])
                        ],
                        'prefix_list_ids': [p.get('PrefixListId') for p in rule.get('PrefixListIds', [])]
                    }
                    sg_info['egress_rules'].append(rule_info)
                
                security_groups.append(sg_info)
            
            return security_groups
            
        except Exception as e:
            self.logger.warning(f"Failed to get security groups for VPC {vpc_id}: {str(e)}")
            return [{'error': f'Failed to retrieve security groups: {str(e)}'}]
    
    def _get_vpc_route_tables(self, vpc_id: str, client) -> List[Dict[str, Any]]:
        """
        Get route tables for a VPC.
        
        Args:
            vpc_id: VPC ID
            client: Regional EC2 client
            
        Returns:
            List of route table information
        """
        try:
            response = client.describe_route_tables(
                Filters=[{'Name': 'vpc-id', 'Values': [vpc_id]}]
            )
            
            route_tables = []
            for rt in response['RouteTables']:
                rt_info = {
                    'route_table_id': rt.get('RouteTableId'),
                    'owner_id': rt.get('OwnerId'),
                    'tags': {tag['Key']: tag['Value'] for tag in rt.get('Tags', [])},
                    'name': {tag['Key']: tag['Value'] for tag in rt.get('Tags', [])}.get('Name', rt.get('RouteTableId'))
                }
                
                # Routes
                rt_info['routes'] = []
                for route in rt.get('Routes', []):
                    route_info = {
                        'destination_cidr_block': route.get('DestinationCidrBlock'),
                        'destination_ipv6_cidr_block': route.get('DestinationIpv6CidrBlock'),
                        'destination_prefix_list_id': route.get('DestinationPrefixListId'),
                        'gateway_id': route.get('GatewayId'),
                        'instance_id': route.get('InstanceId'),
                        'instance_owner_id': route.get('InstanceOwnerId'),
                        'network_interface_id': route.get('NetworkInterfaceId'),
                        'vpc_peering_connection_id': route.get('VpcPeeringConnectionId'),
                        'nat_gateway_id': route.get('NatGatewayId'),
                        'transit_gateway_id': route.get('TransitGatewayId'),
                        'local_gateway_id': route.get('LocalGatewayId'),
                        'carrier_gateway_id': route.get('CarrierGatewayId'),
                        'network_interface_owner_id': route.get('NetworkInterfaceOwnerId'),
                        'origin': route.get('Origin'),
                        'state': route.get('State')
                    }
                    rt_info['routes'].append(route_info)
                
                # Associations
                rt_info['associations'] = []
                for assoc in rt.get('Associations', []):
                    assoc_info = {
                        'route_table_association_id': assoc.get('RouteTableAssociationId'),
                        'subnet_id': assoc.get('SubnetId'),
                        'gateway_id': assoc.get('GatewayId'),
                        'main': assoc.get('Main', False),
                        'association_state': safe_get(assoc, 'AssociationState.State')
                    }
                    rt_info['associations'].append(assoc_info)
                
                route_tables.append(rt_info)
            
            return route_tables
            
        except Exception as e:
            self.logger.warning(f"Failed to get route tables for VPC {vpc_id}: {str(e)}")
            return [{'error': f'Failed to retrieve route tables: {str(e)}'}]
    
    def _get_vpc_network_acls(self, vpc_id: str, client) -> List[Dict[str, Any]]:
        """
        Get Network ACLs for a VPC.
        
        Args:
            vpc_id: VPC ID
            client: Regional EC2 client
            
        Returns:
            List of Network ACL information
        """
        try:
            response = client.describe_network_acls(
                Filters=[{'Name': 'vpc-id', 'Values': [vpc_id]}]
            )
            
            network_acls = []
            for nacl in response['NetworkAcls']:
                nacl_info = {
                    'network_acl_id': nacl.get('NetworkAclId'),
                    'is_default': nacl.get('IsDefault', False),
                    'owner_id': nacl.get('OwnerId'),
                    'tags': {tag['Key']: tag['Value'] for tag in nacl.get('Tags', [])},
                    'name': {tag['Key']: tag['Value'] for tag in nacl.get('Tags', [])}.get('Name', nacl.get('NetworkAclId'))
                }
                
                # Entries (rules)
                nacl_info['entries'] = []
                for entry in nacl.get('Entries', []):
                    entry_info = {
                        'rule_number': entry.get('RuleNumber'),
                        'protocol': entry.get('Protocol'),
                        'rule_action': entry.get('RuleAction'),
                        'cidr_block': entry.get('CidrBlock'),
                        'ipv6_cidr_block': entry.get('Ipv6CidrBlock'),
                        'egress': entry.get('Egress', False)
                    }
                    
                    # Port range
                    if 'PortRange' in entry:
                        entry_info['port_range'] = {
                            'from': entry['PortRange'].get('From'),
                            'to': entry['PortRange'].get('To')
                        }
                    
                    # ICMP type/code
                    if 'IcmpTypeCode' in entry:
                        entry_info['icmp_type_code'] = {
                            'type': entry['IcmpTypeCode'].get('Type'),
                            'code': entry['IcmpTypeCode'].get('Code')
                        }
                    
                    nacl_info['entries'].append(entry_info)
                
                # Associations
                nacl_info['associations'] = []
                for assoc in nacl.get('Associations', []):
                    assoc_info = {
                        'network_acl_association_id': assoc.get('NetworkAclAssociationId'),
                        'subnet_id': assoc.get('SubnetId')
                    }
                    nacl_info['associations'].append(assoc_info)
                
                network_acls.append(nacl_info)
            
            return network_acls
            
        except Exception as e:
            self.logger.warning(f"Failed to get Network ACLs for VPC {vpc_id}: {str(e)}")
            return [{'error': f'Failed to retrieve Network ACLs: {str(e)}'}]
    
    def _get_vpc_gateways(self, vpc_id: str, client) -> Dict[str, Any]:
        """
        Get gateway information for a VPC.
        
        Args:
            vpc_id: VPC ID
            client: Regional EC2 client
            
        Returns:
            Dictionary containing gateway information
        """
        gateways = {
            'internet_gateways': [],
            'nat_gateways': [],
            'vpn_gateways': [],
            'customer_gateways': [],
            'transit_gateways': []
        }
        
        try:
            # Internet Gateways
            igw_response = client.describe_internet_gateways(
                Filters=[{'Name': 'attachment.vpc-id', 'Values': [vpc_id]}]
            )
            
            for igw in igw_response.get('InternetGateways', []):
                igw_info = {
                    'internet_gateway_id': igw.get('InternetGatewayId'),
                    'owner_id': igw.get('OwnerId'),
                    'tags': {tag['Key']: tag['Value'] for tag in igw.get('Tags', [])},
                    'name': {tag['Key']: tag['Value'] for tag in igw.get('Tags', [])}.get('Name', igw.get('InternetGatewayId')),
                    'attachments': [
                        {
                            'vpc_id': att.get('VpcId'),
                            'state': att.get('State')
                        } for att in igw.get('Attachments', [])
                    ]
                }
                gateways['internet_gateways'].append(igw_info)
            
        except Exception as e:
            self.logger.warning(f"Failed to get Internet Gateways for VPC {vpc_id}: {str(e)}")
        
        try:
            # NAT Gateways
            nat_response = client.describe_nat_gateways(
                Filters=[{'Name': 'vpc-id', 'Values': [vpc_id]}]
            )
            
            for nat in nat_response.get('NatGateways', []):
                nat_info = {
                    'nat_gateway_id': nat.get('NatGatewayId'),
                    'subnet_id': nat.get('SubnetId'),
                    'state': nat.get('State'),
                    'connectivity_type': nat.get('ConnectivityType'),
                    'create_time': format_timestamp(nat.get('CreateTime')),
                    'delete_time': format_timestamp(nat.get('DeleteTime')) if nat.get('DeleteTime') else None,
                    'failure_code': nat.get('FailureCode'),
                    'failure_message': nat.get('FailureMessage'),
                    'provisioned_bandwidth': safe_get(nat, 'ProvisionedBandwidth.Provisioned'),
                    'requested_bandwidth': safe_get(nat, 'ProvisionedBandwidth.Requested'),
                    'tags': {tag['Key']: tag['Value'] for tag in nat.get('Tags', [])},
                    'name': {tag['Key']: tag['Value'] for tag in nat.get('Tags', [])}.get('Name', nat.get('NatGatewayId'))
                }
                
                # NAT Gateway addresses
                nat_info['addresses'] = []
                for addr in nat.get('NatGatewayAddresses', []):
                    addr_info = {
                        'allocation_id': addr.get('AllocationId'),
                        'network_interface_id': addr.get('NetworkInterfaceId'),
                        'private_ip': addr.get('PrivateIp'),
                        'public_ip': addr.get('PublicIp')
                    }
                    nat_info['addresses'].append(addr_info)
                
                gateways['nat_gateways'].append(nat_info)
            
        except Exception as e:
            self.logger.warning(f"Failed to get NAT Gateways for VPC {vpc_id}: {str(e)}")
        
        try:
            # VPN Gateways
            vpn_response = client.describe_vpn_gateways(
                Filters=[{'Name': 'attachment.vpc-id', 'Values': [vpc_id]}]
            )
            
            for vpn in vpn_response.get('VpnGateways', []):
                vpn_info = {
                    'vpn_gateway_id': vpn.get('VpnGatewayId'),
                    'type': vpn.get('Type'),
                    'state': vpn.get('State'),
                    'availability_zone': vpn.get('AvailabilityZone'),
                    'amazon_side_asn': vpn.get('AmazonSideAsn'),
                    'tags': {tag['Key']: tag['Value'] for tag in vpn.get('Tags', [])},
                    'name': {tag['Key']: tag['Value'] for tag in vpn.get('Tags', [])}.get('Name', vpn.get('VpnGatewayId')),
                    'attachments': [
                        {
                            'vpc_id': att.get('VpcId'),
                            'state': att.get('State')
                        } for att in vpn.get('VpcAttachments', [])
                    ]
                }
                gateways['vpn_gateways'].append(vpn_info)
            
        except Exception as e:
            self.logger.warning(f"Failed to get VPN Gateways for VPC {vpc_id}: {str(e)}")
        
        return gateways
    
    def _get_vpc_endpoints(self, vpc_id: str, client) -> List[Dict[str, Any]]:
        """
        Get VPC endpoints for a VPC.
        
        Args:
            vpc_id: VPC ID
            client: Regional EC2 client
            
        Returns:
            List of VPC endpoint information
        """
        try:
            response = client.describe_vpc_endpoints(
                Filters=[{'Name': 'vpc-id', 'Values': [vpc_id]}]
            )
            
            endpoints = []
            for endpoint in response.get('VpcEndpoints', []):
                endpoint_info = {
                    'vpc_endpoint_id': endpoint.get('VpcEndpointId'),
                    'vpc_endpoint_type': endpoint.get('VpcEndpointType'),
                    'service_name': endpoint.get('ServiceName'),
                    'state': endpoint.get('State'),
                    'policy_document': endpoint.get('PolicyDocument'),
                    'route_table_ids': endpoint.get('RouteTableIds', []),
                    'subnet_ids': endpoint.get('SubnetIds', []),
                    'creation_timestamp': format_timestamp(endpoint.get('CreationTimestamp')),
                    'dns_entries': [
                        {
                            'dns_name': dns.get('DnsName'),
                            'hosted_zone_id': dns.get('HostedZoneId')
                        } for dns in endpoint.get('DnsEntries', [])
                    ],
                    'network_interface_ids': endpoint.get('NetworkInterfaceIds', []),
                    'private_dns_enabled': endpoint.get('PrivateDnsEnabled', False),
                    'requester_managed': endpoint.get('RequesterManaged', False),
                    'tags': {tag['Key']: tag['Value'] for tag in endpoint.get('Tags', [])},
                    'name': {tag['Key']: tag['Value'] for tag in endpoint.get('Tags', [])}.get('Name', endpoint.get('VpcEndpointId'))
                }
                
                # Security groups
                endpoint_info['security_group_ids'] = [
                    sg.get('GroupId') for sg in endpoint.get('Groups', [])
                ]
                
                endpoints.append(endpoint_info)
            
            return endpoints
            
        except Exception as e:
            self.logger.warning(f"Failed to get VPC endpoints for VPC {vpc_id}: {str(e)}")
            return [{'error': f'Failed to retrieve VPC endpoints: {str(e)}'}]
    
    def get_vpc_by_id(self, vpc_id: str, region: Optional[str] = None) -> Optional[Dict[str, Any]]:
        """
        Get a specific VPC by ID.
        
        Args:
            vpc_id: VPC ID
            region: Optional specific region to search in
            
        Returns:
            VPC information or None if not found
        """
        search_regions = [region] if region else self.regions
        
        for search_region in search_regions:
            try:
                vpcs = self._get_region_vpcs(search_region, [vpc_id])
                if vpcs:
                    return vpcs[0]
            except Exception:
                continue
        
        return None
    
    def get_default_vpc(self, region: str) -> Optional[Dict[str, Any]]:
        """
        Get the default VPC for a region.
        
        Args:
            region: AWS region name
            
        Returns:
            Default VPC information or None if not found
        """
        try:
            vpcs = self._get_region_vpcs(region)
            for vpc in vpcs:
                if vpc.get('is_default', False):
                    return vpc
            return None
        except Exception as e:
            self.logger.warning(f"Failed to get default VPC for region {region}: {str(e)}")
            return None


def main():
    """
    Example usage of the VPC monitor.
    """
    import argparse
    
    parser = argparse.ArgumentParser(description='VPC Infrastructure Monitor')
    parser.add_argument('--regions', nargs='+', help='AWS regions to monitor')
    parser.add_argument('--vpc-ids', nargs='+', help='Specific VPC IDs to monitor')
    parser.add_argument('--tag-key', help='Tag key for filtering')
    parser.add_argument('--tag-value', help='Tag value for filtering')
    parser.add_argument('--profile', help='AWS profile to use')
    parser.add_argument('--no-subnets', action='store_true', help='Skip subnet information')
    parser.add_argument('--no-security-groups', action='store_true', help='Skip security group information')
    parser.add_argument('--no-route-tables', action='store_true', help='Skip route table information')
    parser.add_argument('--no-nacls', action='store_true', help='Skip Network ACL information')
    parser.add_argument('--no-gateways', action='store_true', help='Skip gateway information')
    parser.add_argument('--no-endpoints', action='store_true', help='Skip VPC endpoint information')
    
    args = parser.parse_args()
    
    # Prepare tag filters
    tag_filters = None
    if args.tag_key and args.tag_value:
        tag_filters = {args.tag_key: args.tag_value}
    
    # Initialize and run monitor
    monitor = VPCMonitor(regions=args.regions, profile=args.profile)
    
    monitor.run(
        vpc_ids=args.vpc_ids,
        tag_filters=tag_filters,
        include_subnets=not args.no_subnets,
        include_security_groups=not args.no_security_groups,
        include_route_tables=not args.no_route_tables,
        include_nacls=not args.no_nacls,
        include_gateways=not args.no_gateways,
        include_endpoints=not args.no_endpoints
    )


if __name__ == "__main__":
    main()
