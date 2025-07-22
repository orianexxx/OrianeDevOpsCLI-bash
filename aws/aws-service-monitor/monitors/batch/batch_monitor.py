#!/usr/bin/env python3
"""
AWS Batch Monitor - Comprehensive monitoring for AWS Batch compute environments.

This monitor provides:
- List all Batch compute environments across regions
- Monitor job queues and their states
- Track job definitions and their versions
- Monitor running, pending, and completed jobs
- Track resource allocations and usage patterns
- Monitor scaling and capacity metrics
- Check compute environment health and status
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


class BatchMonitor(BaseMonitor):
    """
    Comprehensive AWS Batch monitoring across all AWS regions.
    """
    
    def __init__(self, regions: Optional[List[str]] = None, profile: Optional[str] = None):
        """
        Initialize Batch monitor.
        
        Args:
            regions: List of AWS regions to monitor. If None, monitors all regions.
            profile: AWS profile name
        """
        super().__init__('batch', region='us-east-1', profile=profile)
        self.regions = regions or self._get_all_regions()
        self.cloudwatch_clients = {}
        self.ec2_clients = {}
        
        # Initialize CloudWatch and EC2 clients for metrics and compute details
        for region in self.regions:
            try:
                self.cloudwatch_clients[region] = self.session.client('cloudwatch', region_name=region)
                self.ec2_clients[region] = self.session.client('ec2', region_name=region)
            except Exception as e:
                self.logger.warning(f"Failed to initialize clients for {region}: {str(e)}")
    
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
            compute_environment_names: Optional[List[str]] = None,
            job_queue_names: Optional[List[str]] = None,
            tag_filters: Optional[Dict[str, str]] = None,
            include_metrics: bool = True,
            include_jobs: bool = True,
            metrics_days: int = 7,
            max_jobs_per_queue: int = 100) -> None:
        """
        Monitor AWS Batch across all specified regions.
        
        Args:
            compute_environment_names: Optional list of specific compute environment names
            job_queue_names: Optional list of specific job queue names
            tag_filters: Optional tag filters to apply
            include_metrics: Whether to include CloudWatch metrics
            include_jobs: Whether to include job information
            metrics_days: Number of days of metrics to retrieve
            max_jobs_per_queue: Maximum number of jobs to retrieve per queue
        """
        try:
            self.logger.info("Starting comprehensive AWS Batch monitoring across regions")
            
            all_compute_environments = []
            all_job_queues = []
            all_job_definitions = []
            all_jobs = []
            region_summaries = {}
            
            for region in self.regions:
                try:
                    self.logger.info(f"Monitoring AWS Batch in region: {region}")
                    
                    # Get Batch resources for this region
                    region_data = self._get_region_batch_resources(
                        region, compute_environment_names, job_queue_names, tag_filters,
                        include_metrics, include_jobs, metrics_days, max_jobs_per_queue
                    )
                    
                    all_compute_environments.extend(region_data['compute_environments'])
                    all_job_queues.extend(region_data['job_queues'])
                    all_job_definitions.extend(region_data['job_definitions'])
                    all_jobs.extend(region_data['jobs'])
                    
                    # Create region summary
                    region_summaries[region] = {
                        'compute_environments': {
                            'total': len(region_data['compute_environments']),
                            'enabled': len([ce for ce in region_data['compute_environments'] if ce.get('state') == 'ENABLED']),
                            'disabled': len([ce for ce in region_data['compute_environments'] if ce.get('state') == 'DISABLED']),
                            'types': list(set([ce.get('type') for ce in region_data['compute_environments'] if ce.get('type')]))
                        },
                        'job_queues': {
                            'total': len(region_data['job_queues']),
                            'enabled': len([jq for jq in region_data['job_queues'] if jq.get('state') == 'ENABLED']),
                            'disabled': len([jq for jq in region_data['job_queues'] if jq.get('state') == 'DISABLED']),
                        },
                        'job_definitions': {
                            'total': len(region_data['job_definitions']),
                            'active': len([jd for jd in region_data['job_definitions'] if jd.get('status') == 'ACTIVE']),
                            'inactive': len([jd for jd in region_data['job_definitions'] if jd.get('status') == 'INACTIVE']),
                        },
                        'jobs': {
                            'total': len(region_data['jobs']),
                            'running': len([j for j in region_data['jobs'] if j.get('job_status') == 'RUNNING']),
                            'pending': len([j for j in region_data['jobs'] if j.get('job_status') == 'PENDING']),
                            'succeeded': len([j for j in region_data['jobs'] if j.get('job_status') == 'SUCCEEDED']),
                            'failed': len([j for j in region_data['jobs'] if j.get('job_status') == 'FAILED']),
                        }
                    }
                    
                except Exception as e:
                    error_info = self.log_error(e, f"monitor_region_{region}")
                    region_summaries[region] = {'error': error_info}
                    continue
            
            # Create comprehensive results
            results = {
                'timestamp': format_timestamp(),
                'service': 'Batch',
                'monitoring_scope': {
                    'regions_monitored': self.regions,
                    'filters': {
                        'compute_environment_names': compute_environment_names,
                        'job_queue_names': job_queue_names,
                        'tag_filters': tag_filters
                    },
                    'include_metrics': include_metrics,
                    'include_jobs': include_jobs,
                    'metrics_days': metrics_days,
                    'max_jobs_per_queue': max_jobs_per_queue
                },
                'summary': {
                    'total_compute_environments': len(all_compute_environments),
                    'total_job_queues': len(all_job_queues),
                    'total_job_definitions': len(all_job_definitions),
                    'total_jobs': len(all_jobs),
                    'compute_environment_statistics': self._calculate_compute_environment_statistics(all_compute_environments),
                    'job_statistics': self._calculate_job_statistics(all_jobs),
                    'regions_with_batch_resources': [r for r in region_summaries.keys() 
                                                   if 'error' not in region_summaries[r]]
                },
                'region_summaries': region_summaries,
                'compute_environments': all_compute_environments,
                'job_queues': all_job_queues,
                'job_definitions': all_job_definitions,
                'jobs': all_jobs[:1000]  # Limit job output to prevent excessive data
            }
            
            # Output results
            self.output_result(results)
            
            self.logger.info(f"Successfully monitored AWS Batch: {len(all_compute_environments)} compute environments, "
                           f"{len(all_job_queues)} job queues, {len(all_jobs)} jobs across {len(self.regions)} regions")
            
        except Exception as e:
            error_info = self.log_error(e, operation="monitor_batch_comprehensive")
            self.output_result({'error': error_info})
    
    def _get_region_batch_resources(self, 
                                   region: str,
                                   compute_environment_names: Optional[List[str]] = None,
                                   job_queue_names: Optional[List[str]] = None,
                                   tag_filters: Optional[Dict[str, str]] = None,
                                   include_metrics: bool = True,
                                   include_jobs: bool = True,
                                   metrics_days: int = 7,
                                   max_jobs_per_queue: int = 100) -> Dict[str, List[Dict[str, Any]]]:
        """
        Get AWS Batch resources for a specific region.
        
        Args:
            region: AWS region name
            compute_environment_names: Optional list of compute environment names
            job_queue_names: Optional list of job queue names
            tag_filters: Optional tag filters
            include_metrics: Whether to include CloudWatch metrics
            include_jobs: Whether to include job information
            metrics_days: Number of days of metrics to retrieve
            max_jobs_per_queue: Maximum number of jobs to retrieve per queue
            
        Returns:
            Dictionary containing lists of Batch resources
        """
        try:
            # Create region-specific Batch client
            regional_client = self.session.client('batch', region_name=region)
            
            # Get compute environments
            compute_environments = self._get_compute_environments(
                regional_client, region, compute_environment_names, include_metrics, metrics_days
            )
            
            # Get job queues
            job_queues = self._get_job_queues(
                regional_client, region, job_queue_names, include_metrics, metrics_days
            )
            
            # Get job definitions
            job_definitions = self._get_job_definitions(regional_client, region)
            
            # Get jobs if requested
            jobs = []
            if include_jobs:
                jobs = self._get_jobs(
                    regional_client, region, job_queues, max_jobs_per_queue
                )
            
            return {
                'compute_environments': compute_environments,
                'job_queues': job_queues,
                'job_definitions': job_definitions,
                'jobs': jobs
            }
            
        except Exception as e:
            raise Exception(f"Failed to get Batch resources in region {region}: {str(e)}")
    
    def _get_compute_environments(self, 
                                 client: Any, 
                                 region: str,
                                 environment_names: Optional[List[str]] = None,
                                 include_metrics: bool = True,
                                 metrics_days: int = 7) -> List[Dict[str, Any]]:
        """Get compute environments for a region."""
        try:
            params = {}
            if environment_names:
                params['computeEnvironments'] = environment_names
            
            response = client.describe_compute_environments(**params)
            
            environments = []
            for env in response.get('computeEnvironments', []):
                env_info = self._extract_compute_environment_details(env, region)
                
                # Add metrics if requested
                if include_metrics:
                    env_info['metrics'] = self._get_compute_environment_metrics(
                        env['computeEnvironmentName'], region, metrics_days
                    )
                
                environments.append(env_info)
            
            return environments
            
        except Exception as e:
            self.logger.error(f"Failed to get compute environments in {region}: {str(e)}")
            return []
    
    def _get_job_queues(self, 
                       client: Any, 
                       region: str,
                       queue_names: Optional[List[str]] = None,
                       include_metrics: bool = True,
                       metrics_days: int = 7) -> List[Dict[str, Any]]:
        """Get job queues for a region."""
        try:
            params = {}
            if queue_names:
                params['jobQueues'] = queue_names
            
            response = client.describe_job_queues(**params)
            
            queues = []
            for queue in response.get('jobQueues', []):
                queue_info = self._extract_job_queue_details(queue, region)
                
                # Add metrics if requested
                if include_metrics:
                    queue_info['metrics'] = self._get_job_queue_metrics(
                        queue['jobQueueName'], region, metrics_days
                    )
                
                queues.append(queue_info)
            
            return queues
            
        except Exception as e:
            self.logger.error(f"Failed to get job queues in {region}: {str(e)}")
            return []
    
    def _get_job_definitions(self, client: Any, region: str) -> List[Dict[str, Any]]:
        """Get job definitions for a region."""
        try:
            response = client.describe_job_definitions(status='ACTIVE')
            
            definitions = []
            for job_def in response.get('jobDefinitions', []):
                def_info = self._extract_job_definition_details(job_def, region)
                definitions.append(def_info)
            
            return definitions
            
        except Exception as e:
            self.logger.error(f"Failed to get job definitions in {region}: {str(e)}")
            return []
    
    def _get_jobs(self, 
                 client: Any, 
                 region: str,
                 job_queues: List[Dict[str, Any]],
                 max_jobs_per_queue: int = 100) -> List[Dict[str, Any]]:
        """Get jobs for all job queues in a region."""
        try:
            all_jobs = []
            
            for queue in job_queues:
                queue_name = queue['job_queue_name']
                
                # Get jobs in different states
                for job_status in ['RUNNING', 'PENDING', 'RUNNABLE', 'SUCCEEDED', 'FAILED']:
                    try:
                        response = client.list_jobs(
                            jobQueue=queue_name,
                            jobStatus=job_status,
                            maxResults=min(max_jobs_per_queue // 5, 100)  # Distribute across statuses
                        )
                        
                        for job in response.get('jobSummary', []):
                            job_info = self._extract_job_details(job, region, queue_name)
                            all_jobs.append(job_info)
                            
                    except Exception as e:
                        self.logger.debug(f"Could not get {job_status} jobs for queue {queue_name}: {str(e)}")
            
            return all_jobs
            
        except Exception as e:
            self.logger.error(f"Failed to get jobs in {region}: {str(e)}")
            return []
    
    def _extract_compute_environment_details(self, env: Dict[str, Any], region: str) -> Dict[str, Any]:
        """Extract detailed information from a compute environment."""
        env_info = {
            'compute_environment_name': env.get('computeEnvironmentName'),
            'compute_environment_arn': env.get('computeEnvironmentArn'),
            'region': region,
            'type': env.get('type'),
            'state': env.get('state'),
            'status': env.get('status'),
            'status_reason': env.get('statusReason'),
            'service_role': env.get('serviceRole'),
            'compute_environment_type': safe_get(env, 'computeResources.type'),
            'min_vcpus': safe_get(env, 'computeResources.minvCpus', 0),
            'max_vcpus': safe_get(env, 'computeResources.maxvCpus', 0),
            'desired_vcpus': safe_get(env, 'computeResources.desiredvCpus', 0),
            'instance_types': safe_get(env, 'computeResources.instanceTypes', []),
            'allocation_strategy': safe_get(env, 'computeResources.allocationStrategy'),
            'bidding_percentage': safe_get(env, 'computeResources.bidPercentage'),
            'subnets': safe_get(env, 'computeResources.subnets', []),
            'security_group_ids': safe_get(env, 'computeResources.securityGroupIds', []),
            'instance_role': safe_get(env, 'computeResources.instanceRole'),
            'ec2_key_pair': safe_get(env, 'computeResources.ec2KeyPair'),
            'tags': safe_get(env, 'computeResources.tags', {}),
            'placement_group': safe_get(env, 'computeResources.placementGroup')
        }
        
        # Add EKS configuration if present
        if env.get('eksConfiguration'):
            env_info['eks_configuration'] = {
                'eks_cluster_arn': env['eksConfiguration'].get('eksClusterArn'),
                'kubernetes_namespace': env['eksConfiguration'].get('kubernetesNamespace')
            }
        
        return env_info
    
    def _extract_job_queue_details(self, queue: Dict[str, Any], region: str) -> Dict[str, Any]:
        """Extract detailed information from a job queue."""
        return {
            'job_queue_name': queue.get('jobQueueName'),
            'job_queue_arn': queue.get('jobQueueArn'),
            'region': region,
            'state': queue.get('state'),
            'status': queue.get('status'),
            'status_reason': queue.get('statusReason'),
            'priority': queue.get('priority'),
            'compute_environment_order': [
                {
                    'order': ce.get('order'),
                    'compute_environment': ce.get('computeEnvironment')
                } for ce in queue.get('computeEnvironmentOrder', [])
            ],
            'scheduling_policy_arn': queue.get('schedulingPolicyArn'),
            'tags': queue.get('tags', {})
        }
    
    def _extract_job_definition_details(self, job_def: Dict[str, Any], region: str) -> Dict[str, Any]:
        """Extract detailed information from a job definition."""
        job_def_info = {
            'job_definition_name': job_def.get('jobDefinitionName'),
            'job_definition_arn': job_def.get('jobDefinitionArn'),
            'region': region,
            'revision': job_def.get('revision'),
            'status': job_def.get('status'),
            'type': job_def.get('type'),
            'scheduling_priority': job_def.get('schedulingPriority'),
            'parameters': job_def.get('parameters', {}),
            'retry_strategy': job_def.get('retryStrategy', {}),
            'propagate_tags': job_def.get('propagateTags'),
            'timeout': job_def.get('timeout', {}).get('attemptDurationSeconds'),
            'tags': job_def.get('tags', {}),
            'platform_capabilities': job_def.get('platformCapabilities', [])
        }
        
        # Add container properties if present
        if job_def.get('containerProperties'):
            container = job_def['containerProperties']
            job_def_info['container_properties'] = {
                'image': container.get('image'),
                'vcpus': container.get('vcpus'),
                'memory': container.get('memory'),
                'memory_human': bytes_to_human_readable((container.get('memory', 0)) * 1024 * 1024),
                'job_role_arn': container.get('jobRoleArn'),
                'execution_role_arn': container.get('executionRoleArn'),
                'privileged': container.get('privileged'),
                'readonly_root_filesystem': container.get('readonlyRootFilesystem'),
                'environment_variables_count': len(container.get('environment', [])),
                'mount_points_count': len(container.get('mountPoints', [])),
                'volumes_count': len(container.get('volumes', []))
            }
        
        return job_def_info
    
    def _extract_job_details(self, job: Dict[str, Any], region: str, queue_name: str) -> Dict[str, Any]:
        """Extract detailed information from a job."""
        return {
            'job_id': job.get('jobId'),
            'job_name': job.get('jobName'),
            'job_arn': job.get('jobArn'),
            'region': region,
            'job_queue': queue_name,
            'job_status': job.get('jobStatus'),
            'job_definition': job.get('jobDefinition'),
            'created_at': format_timestamp(job.get('createdAt')),
            'started_at': format_timestamp(job.get('startedAt')),
            'stopped_at': format_timestamp(job.get('stoppedAt')),
            'status_reason': job.get('statusReason'),
            'array_properties': job.get('arrayProperties', {}),
            'container': job.get('container', {}),
            'tags': job.get('tags', {})
        }
    
    def _get_compute_environment_metrics(self, env_name: str, region: str, days: int = 7) -> Dict[str, Any]:
        """Get CloudWatch metrics for a compute environment."""
        try:
            cloudwatch = self.cloudwatch_clients.get(region)
            if not cloudwatch:
                return {'error': 'CloudWatch client not available for region'}
            
            end_time = datetime.now(timezone.utc)
            start_time = end_time - timedelta(days=days)
            
            metrics = {}
            
            # Define metrics to collect (AWS Batch doesn't have many direct metrics)
            # We'll focus on EC2 metrics for the underlying instances
            metric_queries = [
                {'metric_name': 'RunningCapacity', 'statistic': 'Average'},
                {'metric_name': 'SubmittedJobs', 'statistic': 'Sum'},
                {'metric_name': 'RunnableJobs', 'statistic': 'Average'},
                {'metric_name': 'RunningJobs', 'statistic': 'Average'}
            ]
            
            for query in metric_queries:
                try:
                    response = cloudwatch.get_metric_statistics(
                        Namespace='AWS/Batch',
                        MetricName=query['metric_name'],
                        Dimensions=[
                            {
                                'Name': 'ComputeEnvironmentName',
                                'Value': env_name
                            }
                        ],
                        StartTime=start_time,
                        EndTime=end_time,
                        Period=86400,  # 1 day periods
                        Statistics=[query['statistic']]
                    )
                    
                    datapoints = response.get('Datapoints', [])
                    if datapoints:
                        metric_key = f"{query['metric_name'].lower()}_{query['statistic'].lower()}"
                        values = [dp[query['statistic']] for dp in datapoints]
                        metrics[metric_key] = {
                            'values': values,
                            'average': sum(values) / len(values),
                            'max': max(values),
                            'min': min(values),
                            'datapoint_count': len(datapoints)
                        }
                    
                except Exception as e:
                    self.logger.debug(f"Could not get {query['metric_name']} metric for {env_name}: {str(e)}")
            
            metrics['period_days'] = days
            metrics['start_time'] = format_timestamp(start_time)
            metrics['end_time'] = format_timestamp(end_time)
            
            return metrics
            
        except Exception as e:
            return {'error': f"Failed to get metrics: {str(e)}"}
    
    def _get_job_queue_metrics(self, queue_name: str, region: str, days: int = 7) -> Dict[str, Any]:
        """Get CloudWatch metrics for a job queue."""
        try:
            cloudwatch = self.cloudwatch_clients.get(region)
            if not cloudwatch:
                return {'error': 'CloudWatch client not available for region'}
            
            end_time = datetime.now(timezone.utc)
            start_time = end_time - timedelta(days=days)
            
            metrics = {}
            
            # Define metrics to collect
            metric_queries = [
                {'metric_name': 'SubmittedJobs', 'statistic': 'Sum'},
                {'metric_name': 'RunnableJobs', 'statistic': 'Average'},
                {'metric_name': 'RunningJobs', 'statistic': 'Average'},
                {'metric_name': 'CompletedJobs', 'statistic': 'Sum'},
                {'metric_name': 'FailedJobs', 'statistic': 'Sum'}
            ]
            
            for query in metric_queries:
                try:
                    response = cloudwatch.get_metric_statistics(
                        Namespace='AWS/Batch',
                        MetricName=query['metric_name'],
                        Dimensions=[
                            {
                                'Name': 'JobQueue',
                                'Value': queue_name
                            }
                        ],
                        StartTime=start_time,
                        EndTime=end_time,
                        Period=86400,  # 1 day periods
                        Statistics=[query['statistic']]
                    )
                    
                    datapoints = response.get('Datapoints', [])
                    if datapoints:
                        metric_key = f"{query['metric_name'].lower()}_{query['statistic'].lower()}"
                        values = [dp[query['statistic']] for dp in datapoints]
                        metrics[metric_key] = {
                            'values': values,
                            'total': sum(values) if query['statistic'] == 'Sum' else None,
                            'average': sum(values) / len(values),
                            'max': max(values),
                            'min': min(values),
                            'datapoint_count': len(datapoints)
                        }
                    
                except Exception as e:
                    self.logger.debug(f"Could not get {query['metric_name']} metric for {queue_name}: {str(e)}")
            
            metrics['period_days'] = days
            metrics['start_time'] = format_timestamp(start_time)
            metrics['end_time'] = format_timestamp(end_time)
            
            return metrics
            
        except Exception as e:
            return {'error': f"Failed to get metrics: {str(e)}"}
    
    def _calculate_compute_environment_statistics(self, environments: List[Dict[str, Any]]) -> Dict[str, Any]:
        """Calculate compute environment statistics."""
        if not environments:
            return {'error': 'No compute environment data available'}
        
        total_max_vcpus = sum([env.get('max_vcpus', 0) for env in environments])
        total_min_vcpus = sum([env.get('min_vcpus', 0) for env in environments])
        total_desired_vcpus = sum([env.get('desired_vcpus', 0) for env in environments])
        
        return {
            'total_environments': len(environments),
            'enabled_environments': len([env for env in environments if env.get('state') == 'ENABLED']),
            'disabled_environments': len([env for env in environments if env.get('state') == 'DISABLED']),
            'vcpu_capacity': {
                'total_max_vcpus': total_max_vcpus,
                'total_min_vcpus': total_min_vcpus,
                'total_desired_vcpus': total_desired_vcpus,
                'avg_max_vcpus': total_max_vcpus / len(environments),
                'avg_desired_vcpus': total_desired_vcpus / len(environments)
            },
            'instance_types_used': list(set([
                instance_type 
                for env in environments 
                for instance_type in env.get('instance_types', [])
            ])),
            'environment_types': list(set([env.get('type') for env in environments if env.get('type')]))
        }
    
    def _calculate_job_statistics(self, jobs: List[Dict[str, Any]]) -> Dict[str, Any]:
        """Calculate job statistics."""
        if not jobs:
            return {'error': 'No job data available'}
        
        status_counts = {}
        for job in jobs:
            status = job.get('job_status', 'UNKNOWN')
            status_counts[status] = status_counts.get(status, 0) + 1
        
        return {
            'total_jobs': len(jobs),
            'job_status_breakdown': status_counts,
            'unique_job_definitions': len(set([job.get('job_definition') for job in jobs if job.get('job_definition')])),
            'unique_job_queues': len(set([job.get('job_queue') for job in jobs if job.get('job_queue')]))
        }


def main():
    """Main function for CLI usage."""
    import argparse
    
    parser = argparse.ArgumentParser(description='Monitor AWS Batch')
    parser.add_argument('--regions', nargs='+', help='AWS regions to monitor')
    parser.add_argument('--compute-environments', nargs='+', help='Specific compute environment names to monitor')
    parser.add_argument('--job-queues', nargs='+', help='Specific job queue names to monitor')
    parser.add_argument('--profile', help='AWS profile to use')
    parser.add_argument('--no-metrics', action='store_true', help='Skip CloudWatch metrics')
    parser.add_argument('--no-jobs', action='store_true', help='Skip job information')
    parser.add_argument('--metrics-days', type=int, default=7, help='Days of metrics to retrieve')
    parser.add_argument('--max-jobs', type=int, default=100, help='Maximum jobs per queue')
    
    args = parser.parse_args()
    
    monitor = BatchMonitor(regions=args.regions, profile=args.profile)
    monitor.run(
        compute_environment_names=args.compute_environments,
        job_queue_names=args.job_queues,
        include_metrics=not args.no_metrics,
        include_jobs=not args.no_jobs,
        metrics_days=args.metrics_days,
        max_jobs_per_queue=args.max_jobs
    )


if __name__ == "__main__":
    main()
