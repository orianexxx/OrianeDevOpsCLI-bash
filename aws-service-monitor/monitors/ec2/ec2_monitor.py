#!/usr/bin/env python3
"""
EC2 Monitor - Comprehensive monitoring for EC2 instances across regions.

This monitor provides:
- List all EC2 instances across regions
- Get instance details: type, state, launch time
- Extract CPU, RAM, storage configurations
- Monitor CPU utilization, network I/O
- Check EBS volumes and attachments
- Include instance tags and metadata
"""

import sys
import os
from pathlib import Path
from typing import List, Dict, Any, Optional
from datetime import datetime, timedelta, timezone
import boto3
from botocore.exceptions import ClientError

# Add parent directory to path for imports
project_root = Path(__file__).parent.parent.parent
sys.path.insert(0, str(project_root))

try:
    from base_monitor import BaseMonitor
    from utils import (
        format_timestamp, 
        bytes_to_human_readable, 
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


class EC2Monitor(BaseMonitor):
    """
    Comprehensive EC2 monitoring across all AWS regions.
    """
    
    def __init__(self, regions: Optional[List[str]] = None, profile: Optional[str] = None):
        """
        Initialize EC2 monitor.
        
        Args:
            regions: List of AWS regions to monitor. If None, monitors all regions.
            profile: AWS profile name
        """
        super().__init__('ec2', region='us-east-1', profile=profile)  # Start with us-east-1 to get regions
        self.regions = regions or self._get_all_regions()
        self.cloudwatch_clients = {}
        
        # Initialize CloudWatch clients for metrics
        for region in self.regions:
            try:
                self.cloudwatch_clients[region] = self.session.client('cloudwatch', region_name=region)
            except Exception as e:
                self.logger.warning(f"Failed to initialize CloudWatch client for {region}: {str(e)}")
    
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
            instance_ids: Optional[List[str]] = None, 
            tag_filters: Optional[Dict[str, str]] = None,
            include_metrics: bool = True,
            include_volumes: bool = True) -> None:
        """
        Monitor EC2 instances across all specified regions.
        
        Args:
            instance_ids: Optional list of specific instance IDs to monitor
            tag_filters: Optional tag filters to apply
            include_metrics: Whether to include CloudWatch metrics
            include_volumes: Whether to include EBS volume information
        """
        try:
            self.logger.info("Starting comprehensive EC2 monitoring across regions")
            
            all_instances = []
            region_summaries = {}
            
            for region in self.regions:
                try:
                    self.logger.info(f"Monitoring EC2 instances in region: {region}")
                    
                    # Get instances for this region
                    region_instances = self._get_region_instances(
                        region, instance_ids, tag_filters, include_metrics, include_volumes
                    )
                    
                    all_instances.extend(region_instances)
                    
                    # Create region summary
                    region_summaries[region] = {
                        'total_instances': len(region_instances),
                        'running_instances': len([i for i in region_instances if i['state'] == 'running']),
                        'stopped_instances': len([i for i in region_instances if i['state'] == 'stopped']),
                        'instance_types': list(set([i['instance_type'] for i in region_instances])),
                        'availability_zones': list(set([i['availability_zone'] for i in region_instances if i['availability_zone']]))
                    }
                    
                except Exception as e:
                    error_info = self.log_error(e, f"monitor_region_{region}")
                    region_summaries[region] = {'error': error_info}
                    continue
            
            # Create comprehensive results
            results = {
                'timestamp': format_timestamp(),
                'service': 'EC2',
                'monitoring_scope': {
                    'regions_monitored': self.regions,
                    'instance_filters': {
                        'specific_instances': instance_ids,
                        'tag_filters': tag_filters
                    },
                    'include_metrics': include_metrics,
                    'include_volumes': include_volumes
                },
                'summary': {
                    'total_instances': len(all_instances),
                    'total_regions': len(self.regions),
                    'running_instances': len([i for i in all_instances if i['state'] == 'running']),
                    'stopped_instances': len([i for i in all_instances if i['state'] == 'stopped']),
                    'all_instance_types': list(set([i['instance_type'] for i in all_instances])),
                    'regions_with_instances': [r for r in region_summaries.keys() 
                                             if 'error' not in region_summaries[r] and region_summaries[r]['total_instances'] > 0]
                },
                'region_summaries': region_summaries,
                'instances': all_instances
            }
            
            # Output results
            self.output_result(results)
            
            self.logger.info(f"Successfully monitored {len(all_instances)} EC2 instances across {len(self.regions)} regions")
            
        except Exception as e:
            error_info = self.log_error(e, operation="monitor_ec2_comprehensive")
            self.output_result({'error': error_info})
    
    def _get_region_instances(self, 
                             region: str, 
                             instance_ids: Optional[List[str]] = None,
                             tag_filters: Optional[Dict[str, str]] = None,
                             include_metrics: bool = True,
                             include_volumes: bool = True) -> List[Dict[str, Any]]:
        """
        Get EC2 instances for a specific region.
        
        Args:
            region: AWS region name
            instance_ids: Optional list of instance IDs
            tag_filters: Optional tag filters
            include_metrics: Whether to include CloudWatch metrics
            include_volumes: Whether to include EBS volume information
            
        Returns:
            List of instance information dictionaries
        """
        try:
            # Create region-specific EC2 client
            regional_client = self.session.client('ec2', region_name=region)
            
            # Prepare describe_instances parameters
            params = {}
            if instance_ids:
                params['InstanceIds'] = instance_ids
            
            response = regional_client.describe_instances(**params)
            
            instances = []
            for reservation in response['Reservations']:
                for instance in reservation['Instances']:
                    instance_info = self._extract_instance_details(instance, region)
                    
                    # Add CloudWatch metrics if requested
                    if include_metrics:
                        instance_info['metrics'] = self._get_instance_metrics(
                            instance['InstanceId'], region
                        )
                    
                    # Add EBS volume information if requested
                    if include_volumes:
                        instance_info['ebs_volumes'] = self._get_instance_volumes(
                            instance, regional_client
                        )
                    
                    instances.append(instance_info)
            
            # Apply tag filters if specified
            if tag_filters:
                instances = filter_resources_by_tags(instances, tag_filters)
            
            return instances
            
        except Exception as e:
            raise Exception(f"Failed to get EC2 instances in region {region}: {str(e)}")
    
    def _extract_instance_details(self, instance: Dict[str, Any], region: str) -> Dict[str, Any]:
        """
        Extract detailed information from an EC2 instance.
        
        Args:
            instance: EC2 instance data from AWS API
            region: AWS region name
            
        Returns:
            Comprehensive instance information dictionary
        """
        # Basic instance information
        instance_info = {
            'instance_id': instance.get('InstanceId'),
            'region': region,
            'instance_type': instance.get('InstanceType'),
            'state': safe_get(instance, 'State.Name'),
            'state_code': safe_get(instance, 'State.Code'),
            'launch_time': format_timestamp(instance.get('LaunchTime')),
            'availability_zone': safe_get(instance, 'Placement.AvailabilityZone'),
            'subnet_id': instance.get('SubnetId'),
            'vpc_id': instance.get('VpcId'),
            'security_groups': [
                {
                    'group_id': sg.get('GroupId'),
                    'group_name': sg.get('GroupName')
                } for sg in instance.get('SecurityGroups', [])
            ]
        }
        
        # Network information
        instance_info['network'] = {
            'public_ip': instance.get('PublicIpAddress'),
            'private_ip': instance.get('PrivateIpAddress'),
            'public_dns': instance.get('PublicDnsName'),
            'private_dns': instance.get('PrivateDnsName'),
            'network_interfaces': [
                {
                    'interface_id': ni.get('NetworkInterfaceId'),
                    'private_ip': ni.get('PrivateIpAddress'),
                    'public_ip': ni.get('Association', {}).get('PublicIp'),
                    'subnet_id': ni.get('SubnetId'),
                    'vpc_id': ni.get('VpcId')
                } for ni in instance.get('NetworkInterfaces', [])
            ]
        }
        
        # Instance specifications and configuration
        instance_info['configuration'] = {
            'image_id': instance.get('ImageId'),
            'key_name': instance.get('KeyName'),
            'instance_lifecycle': instance.get('InstanceLifecycle'),  # spot, scheduled, etc.
            'hypervisor': instance.get('Hypervisor'),
            'virtualization_type': instance.get('VirtualizationType'),
            'architecture': instance.get('Architecture'),
            'platform': instance.get('Platform'),  # windows, etc.
            'root_device_type': instance.get('RootDeviceType'),
            'root_device_name': instance.get('RootDeviceName'),
            'ena_support': instance.get('EnaSupport'),
            'sriov_net_support': instance.get('SriovNetSupport')
        }
        
        # Get instance type specifications
        instance_info['specifications'] = self._get_instance_type_specs(instance.get('InstanceType'))
        
        # Monitoring and metadata
        instance_info['monitoring'] = {
            'monitoring_state': safe_get(instance, 'Monitoring.State'),
            'source_dest_check': instance.get('SourceDestCheck')
        }
        
        # IAM information
        if 'IamInstanceProfile' in instance:
            instance_info['iam_instance_profile'] = {
                'arn': safe_get(instance, 'IamInstanceProfile.Arn'),
                'id': safe_get(instance, 'IamInstanceProfile.Id')
            }
        
        # Tags
        instance_info['tags'] = {
            tag['Key']: tag['Value'] 
            for tag in instance.get('Tags', [])
        }
        
        # Add Name tag separately for convenience
        instance_info['name'] = instance_info['tags'].get('Name', instance_info['instance_id'])
        
        # Calculate uptime for running instances
        if instance_info['state'] == 'running' and instance.get('LaunchTime'):
            launch_time = instance['LaunchTime']
            if launch_time.tzinfo is None:
                launch_time = launch_time.replace(tzinfo=timezone.utc)
            
            uptime = datetime.now(timezone.utc) - launch_time
            instance_info['uptime'] = {
                'days': uptime.days,
                'hours': uptime.seconds // 3600,
                'minutes': (uptime.seconds % 3600) // 60,
                'total_seconds': int(uptime.total_seconds())
            }
        
        return instance_info
    
    def _get_instance_type_specs(self, instance_type: str) -> Dict[str, Any]:
        """
        Get instance type specifications (CPU, RAM, storage).
        
        Args:
            instance_type: EC2 instance type
            
        Returns:
            Instance specifications dictionary
        """
        try:
            response = self.client.describe_instance_types(InstanceTypes=[instance_type])
            
            if not response['InstanceTypes']:
                return {'error': 'Instance type not found'}
            
            spec = response['InstanceTypes'][0]
            
            return {
                'vcpu_count': safe_get(spec, 'VCpuInfo.DefaultVCpus'),
                'vcpu_cores': safe_get(spec, 'VCpuInfo.DefaultCores'),
                'vcpu_threads_per_core': safe_get(spec, 'VCpuInfo.DefaultThreadsPerCore'),
                'memory_mb': safe_get(spec, 'MemoryInfo.SizeInMiB'),
                'memory_gb': round(safe_get(spec, 'MemoryInfo.SizeInMiB', 0) / 1024, 2),
                'instance_storage': {
                    'supported': safe_get(spec, 'InstanceStorageInfo.SupportsInstanceStorage', False),
                    'size_gb': safe_get(spec, 'InstanceStorageInfo.TotalSizeInGB', 0),
                    'disks': safe_get(spec, 'InstanceStorageInfo.Disks', [])
                },
                'network_performance': safe_get(spec, 'NetworkInfo.NetworkPerformance'),
                'ebs_optimized': {
                    'supported': safe_get(spec, 'EbsInfo.EbsOptimizedSupport') == 'supported',
                    'default': safe_get(spec, 'EbsInfo.EbsOptimizedInfo.BaselineIops'),
                    'max_iops': safe_get(spec, 'EbsInfo.EbsOptimizedInfo.MaximumIops'),
                    'max_throughput_mbps': safe_get(spec, 'EbsInfo.EbsOptimizedInfo.MaximumThroughputInMBps')
                }
            }
            
        except Exception as e:
            self.logger.warning(f"Failed to get instance type specs for {instance_type}: {str(e)}")
            return {'error': f'Failed to retrieve specs: {str(e)}'}
    
    def _get_instance_metrics(self, instance_id: str, region: str) -> Dict[str, Any]:
        """
        Get CloudWatch metrics for an EC2 instance.
        
        Args:
            instance_id: EC2 instance ID
            region: AWS region name
            
        Returns:
            Dictionary containing CloudWatch metrics
        """
        if region not in self.cloudwatch_clients:
            return {'error': 'CloudWatch client not available for region'}
        
        try:
            cloudwatch = self.cloudwatch_clients[region]
            
            # Define time range (last 1 hour)
            end_time = datetime.now(timezone.utc)
            start_time = end_time - timedelta(hours=1)
            
            metrics = {}
            
            # CPU Utilization
            try:
                cpu_response = cloudwatch.get_metric_statistics(
                    Namespace='AWS/EC2',
                    MetricName='CPUUtilization',
                    Dimensions=[{'Name': 'InstanceId', 'Value': instance_id}],
                    StartTime=start_time,
                    EndTime=end_time,
                    Period=300,  # 5 minutes
                    Statistics=['Average', 'Maximum']
                )
                
                cpu_data = cpu_response.get('Datapoints', [])
                if cpu_data:
                    sorted_cpu = sorted(cpu_data, key=lambda x: x['Timestamp'])
                    metrics['cpu_utilization'] = {
                        'latest_average': round(sorted_cpu[-1]['Average'], 2) if sorted_cpu else 0,
                        'latest_maximum': round(sorted_cpu[-1]['Maximum'], 2) if sorted_cpu else 0,
                        'hour_average': round(sum(d['Average'] for d in sorted_cpu) / len(sorted_cpu), 2) if sorted_cpu else 0,
                        'hour_maximum': round(max(d['Maximum'] for d in sorted_cpu), 2) if sorted_cpu else 0,
                        'datapoints_count': len(sorted_cpu)
                    }
            except Exception as e:
                metrics['cpu_utilization'] = {'error': str(e)}
            
            # Network In/Out
            try:
                network_in_response = cloudwatch.get_metric_statistics(
                    Namespace='AWS/EC2',
                    MetricName='NetworkIn',
                    Dimensions=[{'Name': 'InstanceId', 'Value': instance_id}],
                    StartTime=start_time,
                    EndTime=end_time,
                    Period=300,
                    Statistics=['Sum']
                )
                
                network_out_response = cloudwatch.get_metric_statistics(
                    Namespace='AWS/EC2',
                    MetricName='NetworkOut',
                    Dimensions=[{'Name': 'InstanceId', 'Value': instance_id}],
                    StartTime=start_time,
                    EndTime=end_time,
                    Period=300,
                    Statistics=['Sum']
                )
                
                network_in_data = network_in_response.get('Datapoints', [])
                network_out_data = network_out_response.get('Datapoints', [])
                
                total_network_in = sum(d['Sum'] for d in network_in_data)
                total_network_out = sum(d['Sum'] for d in network_out_data)
                
                metrics['network_io'] = {
                    'network_in_bytes': int(total_network_in),
                    'network_out_bytes': int(total_network_out),
                    'network_in_human': bytes_to_human_readable(int(total_network_in)),
                    'network_out_human': bytes_to_human_readable(int(total_network_out)),
                    'total_network_bytes': int(total_network_in + total_network_out),
                    'total_network_human': bytes_to_human_readable(int(total_network_in + total_network_out))
                }
            except Exception as e:
                metrics['network_io'] = {'error': str(e)}
            
            # Disk Read/Write Operations
            try:
                disk_read_response = cloudwatch.get_metric_statistics(
                    Namespace='AWS/EC2',
                    MetricName='DiskReadBytes',
                    Dimensions=[{'Name': 'InstanceId', 'Value': instance_id}],
                    StartTime=start_time,
                    EndTime=end_time,
                    Period=300,
                    Statistics=['Sum']
                )
                
                disk_write_response = cloudwatch.get_metric_statistics(
                    Namespace='AWS/EC2',
                    MetricName='DiskWriteBytes',
                    Dimensions=[{'Name': 'InstanceId', 'Value': instance_id}],
                    StartTime=start_time,
                    EndTime=end_time,
                    Period=300,
                    Statistics=['Sum']
                )
                
                disk_read_data = disk_read_response.get('Datapoints', [])
                disk_write_data = disk_write_response.get('Datapoints', [])
                
                total_disk_read = sum(d['Sum'] for d in disk_read_data)
                total_disk_write = sum(d['Sum'] for d in disk_write_data)
                
                metrics['disk_io'] = {
                    'disk_read_bytes': int(total_disk_read),
                    'disk_write_bytes': int(total_disk_write),
                    'disk_read_human': bytes_to_human_readable(int(total_disk_read)),
                    'disk_write_human': bytes_to_human_readable(int(total_disk_write)),
                    'total_disk_bytes': int(total_disk_read + total_disk_write),
                    'total_disk_human': bytes_to_human_readable(int(total_disk_read + total_disk_write))
                }
            except Exception as e:
                metrics['disk_io'] = {'error': str(e)}
            
            metrics['metrics_period'] = {
                'start_time': format_timestamp(start_time),
                'end_time': format_timestamp(end_time),
                'duration_hours': 1
            }
            
            return metrics
            
        except Exception as e:
            self.logger.warning(f"Failed to get metrics for instance {instance_id}: {str(e)}")
            return {'error': f'Failed to retrieve metrics: {str(e)}'}
    
    def _get_instance_volumes(self, instance: Dict[str, Any], client) -> List[Dict[str, Any]]:
        """
        Get EBS volumes attached to an instance.
        
        Args:
            instance: EC2 instance data
            client: Regional EC2 client
            
        Returns:
            List of EBS volume information
        """
        try:
            volumes = []
            
            # Get volume IDs from block device mappings
            volume_ids = []
            for bdm in instance.get('BlockDeviceMappings', []):
                if 'Ebs' in bdm and 'VolumeId' in bdm['Ebs']:
                    volume_ids.append(bdm['Ebs']['VolumeId'])
            
            if not volume_ids:
                return volumes
            
            # Get detailed volume information
            response = client.describe_volumes(VolumeIds=volume_ids)
            
            for volume in response['Volumes']:
                # Find corresponding block device mapping
                device_name = None
                for bdm in instance.get('BlockDeviceMappings', []):
                    if bdm.get('Ebs', {}).get('VolumeId') == volume['VolumeId']:
                        device_name = bdm['DeviceName']
                        break
                
                volume_info = {
                    'volume_id': volume['VolumeId'],
                    'device_name': device_name,
                    'size_gb': volume['Size'],
                    'volume_type': volume['VolumeType'],
                    'state': volume['State'],
                    'encrypted': volume.get('Encrypted', False),
                    'iops': volume.get('Iops'),
                    'throughput': volume.get('Throughput'),
                    'snapshot_id': volume.get('SnapshotId'),
                    'availability_zone': volume['AvailabilityZone'],
                    'create_time': format_timestamp(volume['CreateTime']),
                    'tags': {tag['Key']: tag['Value'] for tag in volume.get('Tags', [])},
                    'attachments': [
                        {
                            'instance_id': att['InstanceId'],
                            'device': att['Device'],
                            'state': att['State'],
                            'attach_time': format_timestamp(att['AttachTime']),
                            'delete_on_termination': att.get('DeleteOnTermination', False)
                        } for att in volume.get('Attachments', [])
                    ]
                }
                
                # Add multi-attach support info if available
                if volume.get('MultiAttachEnabled'):
                    volume_info['multi_attach_enabled'] = True
                
                volumes.append(volume_info)
            
            return volumes
            
        except Exception as e:
            self.logger.warning(f"Failed to get volumes for instance {instance['InstanceId']}: {str(e)}")
            return [{'error': f'Failed to retrieve volumes: {str(e)}'}]
    
    def get_instance_by_id(self, instance_id: str, region: Optional[str] = None) -> Optional[Dict[str, Any]]:
        """
        Get a specific instance by ID.
        
        Args:
            instance_id: EC2 instance ID
            region: Optional specific region to search in
            
        Returns:
            Instance information or None if not found
        """
        search_regions = [region] if region else self.regions
        
        for search_region in search_regions:
            try:
                instances = self._get_region_instances(search_region, [instance_id])
                if instances:
                    return instances[0]
            except Exception:
                continue
        
        return None
    
    def get_instances_by_tag(self, tag_key: str, tag_value: str) -> List[Dict[str, Any]]:
        """
        Get instances filtered by a specific tag.
        
        Args:
            tag_key: Tag key to filter by
            tag_value: Tag value to filter by
            
        Returns:
            List of matching instances
        """
        tag_filters = {tag_key: tag_value}
        
        all_instances = []
        for region in self.regions:
            try:
                instances = self._get_region_instances(region, tag_filters=tag_filters)
                all_instances.extend(instances)
            except Exception as e:
                self.logger.warning(f"Failed to search region {region}: {str(e)}")
                continue
        
        return all_instances


def main():
    """
    Example usage of the EC2 monitor.
    """
    import argparse
    
    parser = argparse.ArgumentParser(description='EC2 Instance Monitor')
    parser.add_argument('--regions', nargs='+', help='AWS regions to monitor')
    parser.add_argument('--instance-ids', nargs='+', help='Specific instance IDs to monitor')
    parser.add_argument('--tag-key', help='Tag key for filtering')
    parser.add_argument('--tag-value', help='Tag value for filtering')
    parser.add_argument('--profile', help='AWS profile to use')
    parser.add_argument('--no-metrics', action='store_true', help='Skip CloudWatch metrics')
    parser.add_argument('--no-volumes', action='store_true', help='Skip EBS volume information')
    
    args = parser.parse_args()
    
    # Prepare tag filters
    tag_filters = None
    if args.tag_key and args.tag_value:
        tag_filters = {args.tag_key: args.tag_value}
    
    # Initialize and run monitor
    monitor = EC2Monitor(regions=args.regions, profile=args.profile)
    
    monitor.run(
        instance_ids=args.instance_ids,
        tag_filters=tag_filters,
        include_metrics=not args.no_metrics,
        include_volumes=not args.no_volumes
    )


if __name__ == "__main__":
    main()
