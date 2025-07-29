#!/usr/bin/env python3
"""
Example implementation showing how to use the BaseMonitor class.
This demonstrates monitoring EC2 instances as an example.
"""

from typing import List, Dict, Any
from base_monitor import BaseMonitor
from utils import format_timestamp


class ExampleEC2Monitor(BaseMonitor):
    """
    Example monitor implementation for EC2 instances.
    Demonstrates how to extend BaseMonitor for specific AWS services.
    """
    
    def __init__(self, region: str = None, profile: str = None):
        """
        Initialize EC2 monitor.
        
        Args:
            region: AWS region name
            profile: AWS profile name
        """
        super().__init__('ec2', region=region, profile=profile)
    
    def run(self, instance_ids: List[str] = None) -> None:
        """
        Monitor EC2 instances.
        
        Args:
            instance_ids: Optional list of specific instance IDs to monitor
        """
        try:
            self.logger.info("Starting EC2 instances monitoring")
            
            # Get instance information
            instances_data = self._get_instances_info(instance_ids)
            
            # Format results
            results = {
                'timestamp': format_timestamp(),
                'service': 'EC2',
                'region': self.session.region_name,
                'total_instances': len(instances_data),
                'instances': instances_data
            }
            
            # Output results
            self.output_result(results)
            
            self.logger.info(f"Successfully monitored {len(instances_data)} EC2 instances")
            
        except Exception as e:
            error_info = self.log_error(e, operation="monitor_ec2_instances")
            self.output_result({'error': error_info})
    
    def _get_instances_info(self, instance_ids: List[str] = None) -> List[Dict[str, Any]]:
        """
        Get EC2 instances information.
        
        Args:
            instance_ids: Optional list of instance IDs
            
        Returns:
            List of instance information dictionaries
        """
        try:
            # Prepare describe_instances parameters
            params = {}
            if instance_ids:
                params['InstanceIds'] = instance_ids
            
            response = self.client.describe_instances(**params)
            
            instances = []
            for reservation in response['Reservations']:
                for instance in reservation['Instances']:
                    instance_info = {
                        'instance_id': instance.get('InstanceId'),
                        'instance_type': instance.get('InstanceType'),
                        'state': instance.get('State', {}).get('Name'),
                        'launch_time': instance.get('LaunchTime'),
                        'availability_zone': instance.get('Placement', {}).get('AvailabilityZone'),
                        'public_ip': instance.get('PublicIpAddress'),
                        'private_ip': instance.get('PrivateIpAddress'),
                        'tags': {tag['Key']: tag['Value'] for tag in instance.get('Tags', [])}
                    }
                    instances.append(instance_info)
            
            return instances
            
        except Exception as e:
            raise Exception(f"Failed to get EC2 instances: {str(e)}")


def main():
    """
    Example usage of the EC2 monitor.
    """
    # Initialize monitor
    monitor = ExampleEC2Monitor()
    
    # Run monitoring (will monitor all instances)
    monitor.run()


if __name__ == "__main__":
    main()
