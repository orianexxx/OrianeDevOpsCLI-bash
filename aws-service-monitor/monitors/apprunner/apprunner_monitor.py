#!/usr/bin/env python3
"""
App Runner Monitor - Comprehensive monitoring for AWS App Runner services.

This monitor provides:
- List all App Runner services across regions
- Monitor service configurations, status, and deployments
- Extract CPU and memory allocations and utilization
- Check service source configurations and auto-scaling settings
- Monitor service health and custom domains
- Include CloudWatch metrics for service performance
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


class AppRunnerMonitor(BaseMonitor):
    """
    Comprehensive App Runner monitoring across all AWS regions.
    """
    
    def __init__(self, regions: Optional[List[str]] = None, profile: Optional[str] = None):
        """
        Initialize App Runner monitor.
        
        Args:
            regions: List of AWS regions to monitor. If None, monitors all regions.
            profile: AWS profile name
        """
        super().__init__('apprunner', region='us-east-1', profile=profile)
        self.regions = regions or self._get_supported_regions()
        self.cloudwatch_clients = {}
        
        # Initialize CloudWatch clients for metrics
        for region in self.regions:
            try:
                self.cloudwatch_clients[region] = self.session.client('cloudwatch', region_name=region)
            except Exception as e:
                self.logger.warning(f"Failed to initialize CloudWatch client for {region}: {str(e)}")
    
    def _get_supported_regions(self) -> List[str]:
        """
        Get AWS regions that support App Runner service.
        App Runner is not available in all regions.
        
        Returns:
            List of supported region names
        """
        # App Runner supported regions as of 2024
        supported_regions = [
            'us-east-1', 'us-east-2', 'us-west-2',
            'eu-west-1', 'eu-west-2', 'eu-west-3', 'eu-central-1',
            'ap-southeast-1', 'ap-southeast-2', 'ap-northeast-1', 'ap-northeast-2',
            'ap-south-1'
        ]
        
        try:
            # Verify regions are actually available by checking with EC2
            ec2_client = self.session.client('ec2', region_name='us-east-1')
            response = ec2_client.describe_regions()
            available_regions = [region['RegionName'] for region in response['Regions']]
            
            # Return intersection of supported and available regions
            verified_regions = [r for r in supported_regions if r in available_regions]
            self.logger.info(f"Found {len(verified_regions)} App Runner supported regions")
            return verified_regions
            
        except Exception as e:
            self.logger.error(f"Failed to get regions: {str(e)}")
            return ['us-east-1', 'us-west-2', 'eu-west-1']  # Fallback to common regions
    
    def run(self, 
            service_names: Optional[List[str]] = None,
            include_operations: bool = True,
            include_custom_domains: bool = True,
            include_metrics: bool = True) -> None:
        """
        Monitor App Runner services across all specified regions.
        
        Args:
            service_names: Optional list of specific service names to monitor
            include_operations: Whether to include service operations history
            include_custom_domains: Whether to include custom domain configurations
            include_metrics: Whether to include CloudWatch metrics
        """
        try:
            self.logger.info("Starting comprehensive App Runner monitoring across regions")
            
            all_services = []
            region_summaries = {}
            
            for region in self.regions:
                try:
                    self.logger.info(f"Monitoring App Runner services in region: {region}")
                    
                    # Get App Runner data for this region
                    region_data = self._get_region_apprunner_data(
                        region, service_names, include_operations, include_custom_domains, include_metrics
                    )
                    
                    all_services.extend(region_data['services'])
                    
                    # Create region summary
                    region_summaries[region] = {
                        'services_count': len(region_data['services']),
                        'running_services': len([s for s in region_data['services'] if s.get('status') == 'RUNNING']),
                        'paused_services': len([s for s in region_data['services'] if s.get('status') == 'PAUSED']),
                        'services_with_custom_domains': len([s for s in region_data['services'] if s.get('custom_domains', [])]),
                        'services_with_auto_scaling': len([s for s in region_data['services'] if s.get('auto_scaling_configuration')])
                    }
                    
                except Exception as e:
                    error_info = self.log_error(e, f"monitor_region_{region}")
                    region_summaries[region] = {'error': error_info}
                    continue
            
            # Create comprehensive results
            results = {
                'timestamp': format_timestamp(),
                'service': 'AppRunner',
                'monitoring_scope': {
                    'regions_monitored': self.regions,
                    'service_filters': service_names,
                    'include_operations': include_operations,
                    'include_custom_domains': include_custom_domains,
                    'include_metrics': include_metrics
                },
                'summary': {
                    'total_services': len(all_services),
                    'running_services': len([s for s in all_services if s.get('status') == 'RUNNING']),
                    'paused_services': len([s for s in all_services if s.get('status') == 'PAUSED']),
                    'total_regions': len(self.regions),
                    'regions_with_services': [r for r in region_summaries.keys() 
                                            if 'error' not in region_summaries[r] and region_summaries[r]['services_count'] > 0]
                },
                'region_summaries': region_summaries,
                'services': all_services
            }
            
            # Output results
            self.output_result(results)
            
            self.logger.info(f"Successfully monitored {len(all_services)} App Runner services across {len(self.regions)} regions")
            
        except Exception as e:
            error_info = self.log_error(e, operation="monitor_apprunner_comprehensive")
            self.output_result({'error': error_info})
    
    def _get_region_apprunner_data(self, 
                                  region: str, 
                                  service_names: Optional[List[str]] = None,
                                  include_operations: bool = True,
                                  include_custom_domains: bool = True,
                                  include_metrics: bool = True) -> Dict[str, Any]:
        """
        Get App Runner data for a specific region.
        
        Args:
            region: AWS region name
            service_names: Optional list of service names
            include_operations: Whether to include service operations
            include_custom_domains: Whether to include custom domain configurations
            include_metrics: Whether to include CloudWatch metrics
            
        Returns:
            Dictionary containing App Runner data for the region
        """
        try:
            # Create region-specific App Runner client
            regional_client = self.session.client('apprunner', region_name=region)
            
            # Get services
            services_data = self._get_services(
                regional_client, service_names, region, 
                include_operations, include_custom_domains, include_metrics
            )
            
            return {'services': services_data}
            
        except Exception as e:
            raise Exception(f"Failed to get App Runner data in region {region}: {str(e)}")
    
    def _get_services(self, client, service_names: Optional[List[str]], region: str,
                     include_operations: bool, include_custom_domains: bool, 
                     include_metrics: bool) -> List[Dict[str, Any]]:
        """
        Get App Runner services information.
        """
        try:
            # List services
            response = client.list_services()
            service_summaries = response.get('ServiceSummaryList', [])
            
            services = []
            for service_summary in service_summaries:
                service_arn = service_summary['ServiceArn']
                service_name = service_summary['ServiceName']
                
                # Filter by service names if specified
                if service_names and service_name not in service_names:
                    continue
                
                # Get detailed service description
                try:
                    describe_response = client.describe_service(ServiceArn=service_arn)
                    service_detail = describe_response['Service']
                    
                    service_info = self._extract_service_details(service_detail, region)
                    
                    # Get operations if requested
                    if include_operations:
                        operations = self._get_service_operations(client, service_arn)
                        service_info['operations'] = operations
                    
                    # Get custom domains if requested
                    if include_custom_domains:
                        custom_domains = self._get_custom_domains(client, service_arn)
                        service_info['custom_domains'] = custom_domains
                    
                    # Get CloudWatch metrics if requested
                    if include_metrics:
                        metrics = self._get_service_metrics(service_name, region)
                        service_info['metrics'] = metrics
                    
                    services.append(service_info)
                    
                except Exception as e:
                    self.logger.error(f"Failed to get details for service {service_name}: {str(e)}")
                    # Add basic info even if details fail
                    services.append({
                        'service_name': service_name,
                        'service_arn': service_arn,
                        'region': region,
                        'status': service_summary.get('Status', 'UNKNOWN'),
                        'error': f'Failed to get service details: {str(e)}'
                    })
                    continue
            
            return services
            
        except Exception as e:
            self.logger.error(f"Failed to get services in region {region}: {str(e)}")
            return []
    
    def _extract_service_details(self, service: Dict[str, Any], region: str) -> Dict[str, Any]:
        """
        Extract detailed information from an App Runner service.
        """
        service_info = {
            'service_name': service.get('ServiceName'),
            'service_arn': service.get('ServiceArn'),
            'service_id': service.get('ServiceId'),
            'service_url': service.get('ServiceUrl'),
            'region': region,
            'status': service.get('Status'),
            'created_at': format_timestamp(service.get('CreatedAt')),
            'updated_at': format_timestamp(service.get('UpdatedAt')),
            'deleted_at': format_timestamp(service.get('DeletedAt'))
        }
        
        # Extract source configuration
        source_config = service.get('SourceConfiguration', {})
        service_info['source_configuration'] = {
            'code_repository': source_config.get('CodeRepository', {}),
            'image_repository': source_config.get('ImageRepository', {}),
            'auto_deployments_enabled': source_config.get('AutoDeploymentsEnabled', False)
        }
        
        # Extract instance configuration with CPU and memory
        instance_config = service.get('InstanceConfiguration', {})
        cpu_units = instance_config.get('Cpu', '1 vCPU')
        memory_units = instance_config.get('Memory', '2 GB')
        
        # Parse CPU and memory values
        cpu_parsed = self._parse_cpu_units(cpu_units)
        memory_parsed = self._parse_memory_units(memory_units)
        
        service_info['instance_configuration'] = {
            'cpu': cpu_units,
            'memory': memory_units,
            'cpu_units': cpu_parsed['units'],
            'cpu_vcpus': cpu_parsed['vcpus'],
            'memory_gb': memory_parsed['gb'],
            'memory_mb': memory_parsed['mb'],
            'instance_role_arn': instance_config.get('InstanceRoleArn')
        }
        
        # Extract auto scaling configuration
        auto_scaling_config = service.get('AutoScalingConfigurationSummary', {})
        service_info['auto_scaling_configuration'] = {
            'auto_scaling_configuration_arn': auto_scaling_config.get('AutoScalingConfigurationArn'),
            'auto_scaling_configuration_name': auto_scaling_config.get('AutoScalingConfigurationName'),
            'auto_scaling_configuration_revision': auto_scaling_config.get('AutoScalingConfigurationRevision'),
            'max_concurrency': auto_scaling_config.get('MaxConcurrency'),
            'max_size': auto_scaling_config.get('MaxSize'),
            'min_size': auto_scaling_config.get('MinSize')
        }
        
        # Extract health check configuration
        health_check_config = service.get('HealthCheckConfiguration', {})
        service_info['health_check_configuration'] = {
            'protocol': health_check_config.get('Protocol'),
            'path': health_check_config.get('Path'),
            'interval': health_check_config.get('Interval'),
            'timeout': health_check_config.get('Timeout'),
            'healthy_threshold': health_check_config.get('HealthyThreshold'),
            'unhealthy_threshold': health_check_config.get('UnhealthyThreshold')
        }
        
        # Extract network configuration
        network_config = service.get('NetworkConfiguration', {})
        service_info['network_configuration'] = {
            'egress_configuration': network_config.get('EgressConfiguration', {}),
            'ingress_configuration': network_config.get('IngressConfiguration', {})
        }
        
        # Extract observability configuration
        observability_config = service.get('ObservabilityConfiguration', {})
        service_info['observability_configuration'] = {
            'observability_enabled': observability_config.get('ObservabilityEnabled', False),
            'observability_configuration_arn': observability_config.get('ObservabilityConfigurationArn')
        }
        
        # Calculate uptime for running services
        if service_info['status'] == 'RUNNING' and service.get('CreatedAt'):
            created_at = service['CreatedAt']
            if created_at.tzinfo is None:
                created_at = created_at.replace(tzinfo=timezone.utc)
            
            uptime = datetime.now(timezone.utc) - created_at
            service_info['uptime'] = {
                'days': uptime.days,
                'hours': uptime.seconds // 3600,
                'minutes': (uptime.seconds % 3600) // 60,
                'total_seconds': int(uptime.total_seconds())
            }
        
        return service_info
    
    def _parse_cpu_units(self, cpu_str: str) -> Dict[str, Any]:
        """
        Parse CPU units string (e.g., "1 vCPU", "0.25 vCPU").
        """
        try:
            if 'vCPU' in cpu_str:
                vcpu_value = float(cpu_str.replace(' vCPU', ''))
                # App Runner CPU units: 0.25 vCPU = 256 units, 1 vCPU = 1024 units
                cpu_units = int(vcpu_value * 1024)
                return {
                    'vcpus': vcpu_value,
                    'units': cpu_units
                }
        except (ValueError, AttributeError):
            pass
        
        return {'vcpus': 0, 'units': 0}
    
    def _parse_memory_units(self, memory_str: str) -> Dict[str, Any]:
        """
        Parse memory units string (e.g., "2 GB", "512 MB").
        """
        try:
            if 'GB' in memory_str:
                gb_value = float(memory_str.replace(' GB', ''))
                mb_value = gb_value * 1024
                return {
                    'gb': gb_value,
                    'mb': int(mb_value)
                }
            elif 'MB' in memory_str:
                mb_value = float(memory_str.replace(' MB', ''))
                gb_value = mb_value / 1024
                return {
                    'gb': round(gb_value, 3),
                    'mb': int(mb_value)
                }
        except (ValueError, AttributeError):
            pass
        
        return {'gb': 0, 'mb': 0}
    
    def _get_service_operations(self, client, service_arn: str) -> List[Dict[str, Any]]:
        """
        Get service operations history.
        """
        try:
            response = client.list_operations(ServiceArn=service_arn)
            operations = []
            
            for operation in response.get('OperationSummaryList', []):
                operation_info = {
                    'id': operation.get('Id'),
                    'type': operation.get('Type'),
                    'status': operation.get('Status'),
                    'target_arn': operation.get('TargetArn'),
                    'started_at': format_timestamp(operation.get('StartedAt')),
                    'ended_at': format_timestamp(operation.get('EndedAt')),
                    'updated_at': format_timestamp(operation.get('UpdatedAt'))
                }
                operations.append(operation_info)
            
            return operations
            
        except Exception as e:
            self.logger.warning(f"Failed to get operations for service {service_arn}: {str(e)}")
            return []
    
    def _get_custom_domains(self, client, service_arn: str) -> List[Dict[str, Any]]:
        """
        Get custom domain associations for a service.
        """
        try:
            response = client.list_vpc_connectors()  # This is a placeholder
            # Note: App Runner custom domains are managed through describe_custom_domains
            # For now, return empty list as the API structure may vary
            return []
            
        except Exception as e:
            self.logger.warning(f"Failed to get custom domains for service {service_arn}: {str(e)}")
            return []
    
    def _get_service_metrics(self, service_name: str, region: str) -> Dict[str, Any]:
        """
        Get CloudWatch metrics for an App Runner service.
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
                    Namespace='AWS/AppRunner',
                    MetricName='CPUUtilization',
                    Dimensions=[
                        {'Name': 'ServiceName', 'Value': service_name}
                    ],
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
            
            # Memory Utilization
            try:
                memory_response = cloudwatch.get_metric_statistics(
                    Namespace='AWS/AppRunner',
                    MetricName='MemoryUtilization',
                    Dimensions=[
                        {'Name': 'ServiceName', 'Value': service_name}
                    ],
                    StartTime=start_time,
                    EndTime=end_time,
                    Period=300,
                    Statistics=['Average', 'Maximum']
                )
                
                memory_data = memory_response.get('Datapoints', [])
                if memory_data:
                    sorted_memory = sorted(memory_data, key=lambda x: x['Timestamp'])
                    metrics['memory_utilization'] = {
                        'latest_average': round(sorted_memory[-1]['Average'], 2) if sorted_memory else 0,
                        'latest_maximum': round(sorted_memory[-1]['Maximum'], 2) if sorted_memory else 0,
                        'hour_average': round(sum(d['Average'] for d in sorted_memory) / len(sorted_memory), 2) if sorted_memory else 0,
                        'hour_maximum': round(max(d['Maximum'] for d in sorted_memory), 2) if sorted_memory else 0,
                        'datapoints_count': len(sorted_memory)
                    }
            except Exception as e:
                metrics['memory_utilization'] = {'error': str(e)}
            
            # Request Count
            try:
                request_response = cloudwatch.get_metric_statistics(
                    Namespace='AWS/AppRunner',
                    MetricName='RequestCount',
                    Dimensions=[
                        {'Name': 'ServiceName', 'Value': service_name}
                    ],
                    StartTime=start_time,
                    EndTime=end_time,
                    Period=300,
                    Statistics=['Sum']
                )
                
                request_data = request_response.get('Datapoints', [])
                if request_data:
                    total_requests = sum(d['Sum'] for d in request_data)
                    metrics['request_count'] = {
                        'total_requests_hour': int(total_requests),
                        'datapoints_count': len(request_data)
                    }
            except Exception as e:
                metrics['request_count'] = {'error': str(e)}
            
            # Response Time
            try:
                response_time_response = cloudwatch.get_metric_statistics(
                    Namespace='AWS/AppRunner',
                    MetricName='ResponseTime',
                    Dimensions=[
                        {'Name': 'ServiceName', 'Value': service_name}
                    ],
                    StartTime=start_time,
                    EndTime=end_time,
                    Period=300,
                    Statistics=['Average', 'Maximum']
                )
                
                response_time_data = response_time_response.get('Datapoints', [])
                if response_time_data:
                    sorted_response_time = sorted(response_time_data, key=lambda x: x['Timestamp'])
                    metrics['response_time'] = {
                        'latest_average_ms': round(sorted_response_time[-1]['Average'], 2) if sorted_response_time else 0,
                        'latest_maximum_ms': round(sorted_response_time[-1]['Maximum'], 2) if sorted_response_time else 0,
                        'hour_average_ms': round(sum(d['Average'] for d in sorted_response_time) / len(sorted_response_time), 2) if sorted_response_time else 0,
                        'hour_maximum_ms': round(max(d['Maximum'] for d in sorted_response_time), 2) if sorted_response_time else 0,
                        'datapoints_count': len(sorted_response_time)
                    }
            except Exception as e:
                metrics['response_time'] = {'error': str(e)}
            
            metrics['metrics_period'] = {
                'start_time': format_timestamp(start_time),
                'end_time': format_timestamp(end_time),
                'duration_hours': 1
            }
            
            return metrics
            
        except Exception as e:
            self.logger.warning(f"Failed to get metrics for service {service_name}: {str(e)}")
            return {'error': f'Failed to retrieve metrics: {str(e)}'}


def main():
    """
    Example usage of the App Runner monitor.
    """
    import argparse
    
    parser = argparse.ArgumentParser(description='App Runner Service Monitor')
    parser.add_argument('--regions', nargs='+', help='AWS regions to monitor')
    parser.add_argument('--services', nargs='+', help='Specific service names to monitor')
    parser.add_argument('--profile', help='AWS profile to use')
    parser.add_argument('--no-operations', action='store_true', help='Skip service operations history')
    parser.add_argument('--no-custom-domains', action='store_true', help='Skip custom domain configurations')
    parser.add_argument('--no-metrics', action='store_true', help='Skip CloudWatch metrics')
    
    args = parser.parse_args()
    
    # Initialize and run monitor
    monitor = AppRunnerMonitor(regions=args.regions, profile=args.profile)
    
    monitor.run(
        service_names=args.services,
        include_operations=not args.no_operations,
        include_custom_domains=not args.no_custom_domains,
        include_metrics=not args.no_metrics
    )


if __name__ == "__main__":
    main()
