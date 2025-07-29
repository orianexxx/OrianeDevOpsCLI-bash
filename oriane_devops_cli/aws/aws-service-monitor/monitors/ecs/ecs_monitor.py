#!/usr/bin/env python3
"""
ECS Monitor - Comprehensive monitoring for Amazon ECS clusters, services, and tasks.

This monitor provides:
- List all ECS clusters across regions
- Monitor services, tasks, and container instances
- Extract CPU and memory allocations and utilization
- Check service deployment status and health
- Monitor task definitions and container configurations
- Include CloudWatch metrics for services and tasks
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


class ECSMonitor(BaseMonitor):
    """
    Comprehensive ECS monitoring across all AWS regions.
    """
    
    def __init__(self, regions: Optional[List[str]] = None, profile: Optional[str] = None):
        """
        Initialize ECS monitor.
        
        Args:
            regions: List of AWS regions to monitor. If None, monitors all regions.
            profile: AWS profile name
        """
        super().__init__('ecs', region='us-east-1', profile=profile)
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
            ec2_client = self.session.client('ec2', region_name='us-east-1')
            response = ec2_client.describe_regions()
            regions = [region['RegionName'] for region in response['Regions']]
            self.logger.info(f"Found {len(regions)} AWS regions")
            return regions
        except Exception as e:
            self.logger.error(f"Failed to get regions: {str(e)}")
            return ['us-east-1', 'us-west-2', 'eu-west-1']  # Fallback to common regions
    
    def run(self, 
            cluster_names: Optional[List[str]] = None, 
            service_names: Optional[List[str]] = None,
            include_metrics: bool = True,
            include_task_details: bool = True) -> None:
        """
        Monitor ECS resources across all specified regions.
        
        Args:
            cluster_names: Optional list of specific cluster names to monitor
            service_names: Optional list of specific service names to monitor
            include_metrics: Whether to include CloudWatch metrics
            include_task_details: Whether to include detailed task information
        """
        try:
            self.logger.info("Starting comprehensive ECS monitoring across regions")
            
            all_clusters = []
            region_summaries = {}
            
            for region in self.regions:
                try:
                    self.logger.info(f"Monitoring ECS resources in region: {region}")
                    
                    # Get ECS resources for this region
                    region_data = self._get_region_ecs_data(
                        region, cluster_names, service_names, include_metrics, include_task_details
                    )
                    
                    all_clusters.extend(region_data['clusters'])
                    
                    # Create region summary
                    region_summaries[region] = {
                        'clusters_count': len(region_data['clusters']),
                        'services_count': sum(len(cluster.get('services', [])) for cluster in region_data['clusters']),
                        'tasks_count': sum(len(cluster.get('tasks', [])) for cluster in region_data['clusters']),
                        'running_services': sum(
                            len([s for s in cluster.get('services', []) if s.get('status') == 'ACTIVE'])
                            for cluster in region_data['clusters']
                        ),
                        'running_tasks': sum(
                            len([t for t in cluster.get('tasks', []) if t.get('last_status') == 'RUNNING'])
                            for cluster in region_data['clusters']
                        )
                    }
                    
                except Exception as e:
                    error_info = self.log_error(e, f"monitor_region_{region}")
                    region_summaries[region] = {'error': error_info}
                    continue
            
            # Create comprehensive results
            total_services = sum(len(cluster.get('services', [])) for cluster in all_clusters)
            total_tasks = sum(len(cluster.get('tasks', [])) for cluster in all_clusters)
            
            results = {
                'timestamp': format_timestamp(),
                'service': 'ECS',
                'monitoring_scope': {
                    'regions_monitored': self.regions,
                    'cluster_filters': cluster_names,
                    'service_filters': service_names,
                    'include_metrics': include_metrics,
                    'include_task_details': include_task_details
                },
                'summary': {
                    'total_clusters': len(all_clusters),
                    'total_services': total_services,
                    'total_tasks': total_tasks,
                    'total_regions': len(self.regions),
                    'regions_with_clusters': [r for r in region_summaries.keys() 
                                             if 'error' not in region_summaries[r] and region_summaries[r]['clusters_count'] > 0]
                },
                'region_summaries': region_summaries,
                'clusters': all_clusters
            }
            
            # Output results
            self.output_result(results)
            
            self.logger.info(f"Successfully monitored {len(all_clusters)} ECS clusters across {len(self.regions)} regions")
            
        except Exception as e:
            error_info = self.log_error(e, operation="monitor_ecs_comprehensive")
            self.output_result({'error': error_info})
    
    def _get_region_ecs_data(self, 
                             region: str, 
                             cluster_names: Optional[List[str]] = None,
                             service_names: Optional[List[str]] = None,
                             include_metrics: bool = True,
                             include_task_details: bool = True) -> Dict[str, Any]:
        """
        Get ECS data for a specific region.
        
        Args:
            region: AWS region name
            cluster_names: Optional list of cluster names
            service_names: Optional list of service names
            include_metrics: Whether to include CloudWatch metrics
            include_task_details: Whether to include detailed task information
            
        Returns:
            Dictionary containing ECS data for the region
        """
        try:
            # Create region-specific ECS client
            regional_client = self.session.client('ecs', region_name=region)
            
            # Get clusters
            clusters_data = self._get_clusters(regional_client, cluster_names, region)
            
            # For each cluster, get services and tasks
            for cluster in clusters_data:
                cluster_arn = cluster['cluster_arn']
                
                # Get services
                services = self._get_cluster_services(
                    regional_client, cluster_arn, service_names, region, include_metrics
                )
                cluster['services'] = services
                
                # Get tasks if requested
                if include_task_details:
                    tasks = self._get_cluster_tasks(regional_client, cluster_arn, region, include_metrics)
                    cluster['tasks'] = tasks
                
                # Get container instances
                container_instances = self._get_container_instances(regional_client, cluster_arn, region)
                cluster['container_instances'] = container_instances
            
            return {'clusters': clusters_data}
            
        except Exception as e:
            raise Exception(f"Failed to get ECS data in region {region}: {str(e)}")
    
    def _get_clusters(self, client, cluster_names: Optional[List[str]], region: str) -> List[Dict[str, Any]]:
        """
        Get ECS clusters information.
        """
        try:
            # List clusters
            if cluster_names:
                response = client.describe_clusters(clusters=cluster_names, include=['STATISTICS', 'CONFIGURATIONS', 'ATTACHMENTS'])
            else:
                cluster_arns_response = client.list_clusters()
                cluster_arns = cluster_arns_response['clusterArns']
                
                if not cluster_arns:
                    return []
                
                response = client.describe_clusters(clusters=cluster_arns, include=['STATISTICS', 'CONFIGURATIONS', 'ATTACHMENTS'])
            
            clusters = []
            for cluster in response['clusters']:
                cluster_info = {
                    'cluster_name': cluster['clusterName'],
                    'cluster_arn': cluster['clusterArn'],
                    'region': region,
                    'status': cluster['status'],
                    'running_tasks_count': cluster.get('runningTasksCount', 0),
                    'pending_tasks_count': cluster.get('pendingTasksCount', 0),
                    'active_services_count': cluster.get('activeServicesCount', 0),
                    'statistics': {
                        'running_tasks': cluster.get('runningTasksCount', 0),
                        'pending_tasks': cluster.get('pendingTasksCount', 0),
                        'active_services': cluster.get('activeServicesCount', 0),
                        'registered_container_instances': cluster.get('registeredContainerInstancesCount', 0)
                    },
                    'capacity_providers': cluster.get('capacityProviders', []),
                    'default_capacity_provider_strategy': cluster.get('defaultCapacityProviderStrategy', []),
                    'tags': {tag['key']: tag['value'] for tag in cluster.get('tags', [])}
                }
                
                # Add configuration if available
                if 'configuration' in cluster:
                    config = cluster['configuration']
                    cluster_info['configuration'] = {
                        'execute_command_config': config.get('executeCommandConfiguration', {})
                    }
                
                clusters.append(cluster_info)
            
            return clusters
            
        except Exception as e:
            self.logger.error(f"Failed to get clusters in region {region}: {str(e)}")
            return []
    
    def _get_cluster_services(self, client, cluster_arn: str, service_names: Optional[List[str]], 
                             region: str, include_metrics: bool) -> List[Dict[str, Any]]:
        """
        Get services for a specific cluster.
        """
        try:
            # List services
            if service_names:
                service_arns = [f"{cluster_arn.split('/')[0]}/service/{name}" for name in service_names]
            else:
                services_response = client.list_services(cluster=cluster_arn)
                service_arns = services_response['serviceArns']
            
            if not service_arns:
                return []
            
            # Describe services
            response = client.describe_services(cluster=cluster_arn, services=service_arns)
            
            services = []
            for service in response['services']:
                service_info = {
                    'service_name': service['serviceName'],
                    'service_arn': service['serviceArn'],
                    'cluster_arn': service['clusterArn'],
                    'task_definition': service['taskDefinition'],
                    'desired_count': service['desiredCount'],
                    'running_count': service['runningCount'],
                    'pending_count': service['pendingCount'],
                    'status': service['status'],
                    'launch_type': service.get('launchType'),
                    'platform_version': service.get('platformVersion'),
                    'health_check_grace_period': service.get('healthCheckGracePeriodSeconds'),
                    'scheduling_strategy': service.get('schedulingStrategy'),
                    'created_at': format_timestamp(service.get('createdAt')),
                    'updated_at': format_timestamp(service.get('updatedAt')),
                    'tags': {tag['key']: tag['value'] for tag in service.get('tags', [])}
                }
                
                # Add capacity provider strategy
                if 'capacityProviderStrategy' in service:
                    service_info['capacity_provider_strategy'] = service['capacityProviderStrategy']
                
                # Add deployment configuration
                if 'deploymentConfiguration' in service:
                    deploy_config = service['deploymentConfiguration']
                    service_info['deployment_configuration'] = {
                        'maximum_percent': deploy_config.get('maximumPercent'),
                        'minimum_healthy_percent': deploy_config.get('minimumHealthyPercent'),
                        'deployment_circuit_breaker': deploy_config.get('deploymentCircuitBreaker')
                    }
                
                # Add load balancers
                service_info['load_balancers'] = service.get('loadBalancers', [])
                
                # Get task definition details
                task_def_details = self._get_task_definition_details(client, service['taskDefinition'])
                service_info['task_definition_details'] = task_def_details
                
                # Add CloudWatch metrics if requested
                if include_metrics:
                    metrics = self._get_service_metrics(service['serviceName'], cluster_arn, region)
                    service_info['metrics'] = metrics
                
                services.append(service_info)
            
            return services
            
        except Exception as e:
            self.logger.error(f"Failed to get services for cluster {cluster_arn}: {str(e)}")
            return []
    
    def _get_task_definition_details(self, client, task_definition_arn: str) -> Dict[str, Any]:
        """
        Get task definition details including CPU and memory allocations.
        """
        try:
            response = client.describe_task_definition(taskDefinition=task_definition_arn)
            task_def = response['taskDefinition']
            
            # Extract container definitions with CPU and memory
            containers = []
            total_cpu = 0
            total_memory = 0
            
            for container in task_def['containerDefinitions']:
                cpu_units = container.get('cpu', 0)
                memory_mb = container.get('memory', 0)
                memory_reservation_mb = container.get('memoryReservation', 0)
                
                total_cpu += cpu_units
                total_memory += memory_mb or memory_reservation_mb
                
                container_info = {
                    'name': container['name'],
                    'image': container['image'],
                    'cpu': cpu_units,
                    'memory': memory_mb,
                    'memory_reservation': memory_reservation_mb,
                    'essential': container.get('essential', True),
                    'port_mappings': container.get('portMappings', []),
                    'environment': container.get('environment', []),
                    'mount_points': container.get('mountPoints', []),
                    'volumes_from': container.get('volumesFrom', [])
                }
                containers.append(container_info)
            
            return {
                'family': task_def['family'],
                'revision': task_def['revision'],
                'status': task_def['status'],
                'task_role_arn': task_def.get('taskRoleArn'),
                'execution_role_arn': task_def.get('executionRoleArn'),
                'network_mode': task_def.get('networkMode'),
                'cpu': task_def.get('cpu'),  # Task-level CPU
                'memory': task_def.get('memory'),  # Task-level memory
                'requires_compatibilities': task_def.get('requiresCompatibilities', []),
                'container_definitions': containers,
                'total_allocated_cpu': total_cpu,
                'total_allocated_memory_mb': total_memory,
                'total_allocated_memory_gb': round(total_memory / 1024, 2) if total_memory > 0 else 0,
                'volumes': task_def.get('volumes', [])
            }
            
        except Exception as e:
            self.logger.error(f"Failed to get task definition details for {task_definition_arn}: {str(e)}")
            return {'error': str(e)}
    
    def _get_cluster_tasks(self, client, cluster_arn: str, region: str, include_metrics: bool) -> List[Dict[str, Any]]:
        """
        Get tasks for a specific cluster.
        """
        try:
            # List tasks
            tasks_response = client.list_tasks(cluster=cluster_arn)
            task_arns = tasks_response['taskArns']
            
            if not task_arns:
                return []
            
            # Describe tasks
            response = client.describe_tasks(cluster=cluster_arn, tasks=task_arns)
            
            tasks = []
            for task in response['tasks']:
                task_info = {
                    'task_arn': task['taskArn'],
                    'task_definition_arn': task['taskDefinitionArn'],
                    'cluster_arn': task['clusterArn'],
                    'last_status': task.get('lastStatus'),
                    'desired_status': task.get('desiredStatus'),
                    'health_status': task.get('healthStatus'),
                    'launch_type': task.get('launchType'),
                    'platform_version': task.get('platformVersion'),
                    'cpu': task.get('cpu'),
                    'memory': task.get('memory'),
                    'created_at': format_timestamp(task.get('createdAt')),
                    'started_at': format_timestamp(task.get('startedAt')),
                    'stopped_at': format_timestamp(task.get('stoppedAt')),
                    'stopped_reason': task.get('stoppedReason'),
                    'connectivity': task.get('connectivity'),
                    'connectivity_at': format_timestamp(task.get('connectivityAt')),
                    'group': task.get('group'),
                    'started_by': task.get('startedBy'),
                    'stop_code': task.get('stopCode'),
                    'tags': {tag['key']: tag['value'] for tag in task.get('tags', [])}
                }
                
                # Add container information
                containers = []
                for container in task.get('containers', []):
                    container_info = {
                        'name': container['name'],
                        'last_status': container.get('lastStatus'),
                        'exit_code': container.get('exitCode'),
                        'reason': container.get('reason'),
                        'health_status': container.get('healthStatus'),
                        'cpu': container.get('cpu'),
                        'memory': container.get('memory'),
                        'memory_reservation': container.get('memoryReservation'),
                        'network_bindings': container.get('networkBindings', [])
                    }
                    containers.append(container_info)
                
                task_info['containers'] = containers
                
                # Calculate uptime for running tasks
                if task.get('startedAt') and task_info['last_status'] == 'RUNNING':
                    started_at = task['startedAt']
                    if started_at.tzinfo is None:
                        started_at = started_at.replace(tzinfo=timezone.utc)
                    
                    uptime = datetime.now(timezone.utc) - started_at
                    task_info['uptime'] = {
                        'days': uptime.days,
                        'hours': uptime.seconds // 3600,
                        'minutes': (uptime.seconds % 3600) // 60,
                        'total_seconds': int(uptime.total_seconds())
                    }
                
                tasks.append(task_info)
            
            return tasks
            
        except Exception as e:
            self.logger.error(f"Failed to get tasks for cluster {cluster_arn}: {str(e)}")
            return []
    
    def _get_container_instances(self, client, cluster_arn: str, region: str) -> List[Dict[str, Any]]:
        """
        Get container instances for a cluster.
        """
        try:
            # List container instances
            instances_response = client.list_container_instances(cluster=cluster_arn)
            instance_arns = instances_response['containerInstanceArns']
            
            if not instance_arns:
                return []
            
            # Describe container instances
            response = client.describe_container_instances(cluster=cluster_arn, containerInstances=instance_arns)
            
            instances = []
            for instance in response['containerInstances']:
                # Get resource information
                resources = {}
                for resource in instance.get('registeredResources', []):
                    resources[resource['name']] = resource.get('integerValue', resource.get('stringSetValue'))
                
                remaining_resources = {}
                for resource in instance.get('remainingResources', []):
                    remaining_resources[resource['name']] = resource.get('integerValue', resource.get('stringSetValue'))
                
                instance_info = {
                    'container_instance_arn': instance['containerInstanceArn'],
                    'ec2_instance_id': instance.get('ec2InstanceId'),
                    'version': instance.get('version'),
                    'version_info': instance.get('versionInfo', {}),
                    'status': instance['status'],
                    'running_tasks_count': instance.get('runningTasksCount', 0),
                    'pending_tasks_count': instance.get('pendingTasksCount', 0),
                    'agent_connected': instance.get('agentConnected', False),
                    'capacity_provider_name': instance.get('capacityProviderName'),
                    'registered_at': format_timestamp(instance.get('registeredAt')),
                    'registered_resources': resources,
                    'remaining_resources': remaining_resources,
                    'tags': {tag['key']: tag['value'] for tag in instance.get('tags', [])}
                }
                
                # Calculate resource utilization
                if 'CPU' in resources and 'CPU' in remaining_resources:
                    total_cpu = resources['CPU']
                    remaining_cpu = remaining_resources['CPU']
                    used_cpu = total_cpu - remaining_cpu
                    instance_info['cpu_utilization'] = {
                        'total': total_cpu,
                        'used': used_cpu,
                        'remaining': remaining_cpu,
                        'utilization_percent': round((used_cpu / total_cpu) * 100, 2) if total_cpu > 0 else 0
                    }
                
                if 'MEMORY' in resources and 'MEMORY' in remaining_resources:
                    total_memory = resources['MEMORY']
                    remaining_memory = remaining_resources['MEMORY']
                    used_memory = total_memory - remaining_memory
                    instance_info['memory_utilization'] = {
                        'total_mb': total_memory,
                        'used_mb': used_memory,
                        'remaining_mb': remaining_memory,
                        'total_gb': round(total_memory / 1024, 2),
                        'used_gb': round(used_memory / 1024, 2),
                        'remaining_gb': round(remaining_memory / 1024, 2),
                        'utilization_percent': round((used_memory / total_memory) * 100, 2) if total_memory > 0 else 0
                    }
                
                instances.append(instance_info)
            
            return instances
            
        except Exception as e:
            self.logger.error(f"Failed to get container instances for cluster {cluster_arn}: {str(e)}")
            return []
    
    def _get_service_metrics(self, service_name: str, cluster_arn: str, region: str) -> Dict[str, Any]:
        """
        Get CloudWatch metrics for an ECS service.
        """
        if region not in self.cloudwatch_clients:
            return {'error': 'CloudWatch client not available for region'}
        
        try:
            cloudwatch = self.cloudwatch_clients[region]
            cluster_name = cluster_arn.split('/')[-1]
            
            # Define time range (last 1 hour)
            end_time = datetime.now(timezone.utc)
            start_time = end_time - timedelta(hours=1)
            
            metrics = {}
            
            # CPU Utilization
            try:
                cpu_response = cloudwatch.get_metric_statistics(
                    Namespace='AWS/ECS',
                    MetricName='CPUUtilization',
                    Dimensions=[
                        {'Name': 'ServiceName', 'Value': service_name},
                        {'Name': 'ClusterName', 'Value': cluster_name}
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
                    Namespace='AWS/ECS',
                    MetricName='MemoryUtilization',
                    Dimensions=[
                        {'Name': 'ServiceName', 'Value': service_name},
                        {'Name': 'ClusterName', 'Value': cluster_name}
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
    Example usage of the ECS monitor.
    """
    import argparse
    
    parser = argparse.ArgumentParser(description='ECS Monitor')
    parser.add_argument('--regions', nargs='+', help='AWS regions to monitor')
    parser.add_argument('--clusters', nargs='+', help='Specific cluster names to monitor')
    parser.add_argument('--services', nargs='+', help='Specific service names to monitor')
    parser.add_argument('--profile', help='AWS profile to use')
    parser.add_argument('--no-metrics', action='store_true', help='Skip CloudWatch metrics')
    parser.add_argument('--no-task-details', action='store_true', help='Skip detailed task information')
    
    args = parser.parse_args()
    
    # Initialize and run monitor
    monitor = ECSMonitor(regions=args.regions, profile=args.profile)
    
    monitor.run(
        cluster_names=args.clusters,
        service_names=args.services,
        include_metrics=not args.no_metrics,
        include_task_details=not args.no_task_details
    )


if __name__ == "__main__":
    main()
