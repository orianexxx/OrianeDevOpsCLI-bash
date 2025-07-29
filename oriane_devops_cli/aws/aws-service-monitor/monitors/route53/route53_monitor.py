#!/usr/bin/env python3
"""
Route53 Monitor - Comprehensive monitoring for AWS Route 53 hosted zones and records.

This monitor provides:
- List all hosted zones
- Count DNS records in each hosted zone
- Monitor changes to DNS records
- Include overall DNS configurations
"""

import sys
import os
from pathlib import Path
from typing import List, Dict, Any, Optional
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


class Route53Monitor(BaseMonitor):
    """
    Comprehensive Route 53 monitoring for hosted zones and records.
    """
    
    def __init__(self, profile: Optional[str] = None):
        """
        Initialize Route53 monitor.
        
        Args:
            profile: AWS profile name
        """
        super().__init__('route53', profile=profile)
    
    def run(self, include_records: bool = True) -> None:
        """
        Monitor Route 53 hosted zones and records.
        
        Args:
            include_records: Whether to include DNS record details
        """
        try:
            self.logger.info("Starting comprehensive Route 53 monitoring")
            
            hosted_zones = self._get_hosted_zones(include_records)
            
            # Create comprehensive results
            results = {
                'timestamp': format_timestamp(),
                'service': 'Route53',
                'summary': {
                    'total_hosted_zones': len(hosted_zones),
                    'total_records': sum(len(zone['records']) for zone in hosted_zones if 'records' in zone)
                },
                'hosted_zones': hosted_zones
            }
            
            # Output results
            self.output_result(results)
            
            self.logger.info(f"Successfully monitored {len(hosted_zones)} hosted zones")
            
        except Exception as e:
            error_info = self.log_error(e, operation="monitor_route53")
            self.output_result({'error': error_info})
    
    def _get_hosted_zones(self, include_records: bool) -> List[Dict[str, Any]]:
        """
        Get hosted zones and optionally their DNS records.
        
        Args:
            include_records: Whether to include DNS record details
            
        Returns:
            List of hosted zone information dictionaries
        """
        try:
            paginator = self.client.get_paginator('list_hosted_zones')
            page_iterator = paginator.paginate()
            
            hosted_zones = []
            for page in page_iterator:
                for zone in page['HostedZones']:
                    zone_info = {
                        'zone_id': zone.get('Id').split('/')[-1],
                        'name': zone.get('Name'),
                        'private_zone': zone.get('Config', {}).get('PrivateZone', False),
                        'resource_record_set_count': zone.get('ResourceRecordSetCount'),
                        'caller_reference': zone.get('CallerReference'),
                        'config': zone.get('Config'),
                        'linked_service': zone.get('LinkedService')
                    }

                    if include_records:
                        zone_info['records'] = self._get_dns_records(zone_info['zone_id'])
                    
                    hosted_zones.append(zone_info)
            
            return hosted_zones
            
        except Exception as e:
            self.logger.warning(f"Failed to get hosted zones: {str(e)}")
            return [{'error': f'Failed to retrieve hosted zones: {str(e)}'}]
    
    def _get_dns_records(self, zone_id: str) -> List[Dict[str, Any]]:
        """
        Get DNS records for a hosted zone.
        
        Args:
            zone_id: ID of the hosted zone
            
        Returns:
            List of DNS record information
        """
        try:
            paginator = self.client.get_paginator('list_resource_record_sets')
            page_iterator = paginator.paginate(HostedZoneId=zone_id)
            
            records = []
            for page in page_iterator:
                for record in page['ResourceRecordSets']:
                    record_info = {
                        'name': record.get('Name'),
                        'type': record.get('Type'),
                        'ttl': record.get('TTL'),
                        'resource_records': [
                            r.get('Value') for r in record.get('ResourceRecords', [])
                        ],
                        'alias_target': record.get('AliasTarget'),
                        'set_identifier': record.get('SetIdentifier'),
                        'weight': record.get('Weight'),
                        'region': record.get('Region'),
                        'failover': record.get('Failover'),
                    }
                    records.append(record_info)
            
            return records
            
        except Exception as e:
            self.logger.warning(f"Failed to get DNS records for zone {zone_id}: {str(e)}")
            return [{'error': f'Failed to retrieve DNS records: {str(e)}'}]

def main():
    """
    Example usage of the Route53 monitor.
    """
    import argparse
    
    parser = argparse.ArgumentParser(description='Route53 Monitor')
    parser.add_argument('--profile', help='AWS profile to use')
    parser.add_argument('--no-records', action='store_true', help='Skip DNS record details')
    
    args = parser.parse_args()
    
    # Initialize and run monitor
    monitor = Route53Monitor(profile=args.profile)
    
    monitor.run(include_records=not args.no_records)


if __name__ == "__main__":
    main()
