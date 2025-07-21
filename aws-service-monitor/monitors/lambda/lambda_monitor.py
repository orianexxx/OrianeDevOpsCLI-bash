#!/usr/bin/env python3
"""
AWS Lambda Monitor - Comprehensive monitoring for Lambda functions across regions.

This monitor provides:
- List all Lambda functions across regions
- Get function details: runtime, memory, timeout, triggers
- Monitor execution metrics, errors, throttles
- Track resource allocations and usage patterns
- Monitor cold starts and performance
- Check function configurations and environment variables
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


class LambdaMonitor(BaseMonitor):
    """
    Comprehensive Lambda monitoring across all AWS regions.
    """
    
    def __init__(self, regions: Optional[List[str]] = None, profile: Optional[str] = None):
        """
        Initialize Lambda monitor.
        
        Args:
            regions: List of AWS regions to monitor. If None, monitors all regions.
            profile: AWS profile name
        """
        super().__init__('lambda', region='us-east-1', profile=profile)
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
            function_names: Optional[List[str]] = None, 
            tag_filters: Optional[Dict[str, str]] = None,
            include_metrics: bool = True,
            include_configuration: bool = True,
            metrics_days: int = 7) -> None:
        """
        Monitor Lambda functions across all specified regions.
        
        Args:
            function_names: Optional list of specific function names to monitor
            tag_filters: Optional tag filters to apply
            include_metrics: Whether to include CloudWatch metrics
            include_configuration: Whether to include detailed configuration
            metrics_days: Number of days of metrics to retrieve
        """
        try:
            self.logger.info("Starting comprehensive Lambda monitoring across regions")
            
            all_functions = []
            region_summaries = {}
            
            for region in self.regions:
                try:
                    self.logger.info(f"Monitoring Lambda functions in region: {region}")
                    
                    # Get functions for this region
                    region_functions = self._get_region_functions(
                        region, function_names, tag_filters, include_metrics, 
                        include_configuration, metrics_days
                    )
                    
                    all_functions.extend(region_functions)
                    
                    # Create region summary
                    region_summaries[region] = {
                        'total_functions': len(region_functions),
                        'runtimes': list(set([f['runtime'] for f in region_functions if f.get('runtime')])),
                        'memory_allocations': list(set([f['memory_size'] for f in region_functions if f.get('memory_size')])),
                        'timeout_ranges': {
                            'min_timeout': min([f['timeout'] for f in region_functions if f.get('timeout')], default=0),
                            'max_timeout': max([f['timeout'] for f in region_functions if f.get('timeout')], default=0),
                            'avg_timeout': sum([f['timeout'] for f in region_functions if f.get('timeout')]) / max(len(region_functions), 1)
                        }
                    }
                    
                except Exception as e:
                    error_info = self.log_error(e, f"monitor_region_{region}")
                    region_summaries[region] = {'error': error_info}
                    continue
            
            # Create comprehensive results
            results = {
                'timestamp': format_timestamp(),
                'service': 'Lambda',
                'monitoring_scope': {
                    'regions_monitored': self.regions,
                    'function_filters': {
                        'specific_functions': function_names,
                        'tag_filters': tag_filters
                    },
                    'include_metrics': include_metrics,
                    'include_configuration': include_configuration,
                    'metrics_days': metrics_days
                },
                'summary': {
                    'total_functions': len(all_functions),
                    'total_regions': len(self.regions),
                    'unique_runtimes': list(set([f['runtime'] for f in all_functions if f.get('runtime')])),
                    'memory_statistics': self._calculate_memory_statistics(all_functions),
                    'timeout_statistics': self._calculate_timeout_statistics(all_functions),
                    'regions_with_functions': [r for r in region_summaries.keys() 
                                             if 'error' not in region_summaries[r] and region_summaries[r]['total_functions'] > 0]
                },
                'region_summaries': region_summaries,
                'functions': all_functions
            }
            
            # Output results
            self.output_result(results)
            
            self.logger.info(f"Successfully monitored {len(all_functions)} Lambda functions across {len(self.regions)} regions")
            
        except Exception as e:
            error_info = self.log_error(e, operation="monitor_lambda_comprehensive")
            self.output_result({'error': error_info})
    
    def _get_region_functions(self, 
                             region: str, 
                             function_names: Optional[List[str]] = None,
                             tag_filters: Optional[Dict[str, str]] = None,
                             include_metrics: bool = True,
                             include_configuration: bool = True,
                             metrics_days: int = 7) -> List[Dict[str, Any]]:
        """
        Get Lambda functions for a specific region.
        
        Args:
            region: AWS region name
            function_names: Optional list of function names
            tag_filters: Optional tag filters
            include_metrics: Whether to include CloudWatch metrics
            include_configuration: Whether to include detailed configuration
            metrics_days: Number of days of metrics to retrieve
            
        Returns:
            List of function information dictionaries
        """
        try:
            # Create region-specific Lambda client
            regional_client = self.session.client('lambda', region_name=region)
            
            functions = []
            
            if function_names:
                # Get specific functions
                for function_name in function_names:
                    try:
                        response = regional_client.get_function(FunctionName=function_name)
                        function_info = self._extract_function_details(
                            response, region, regional_client, include_configuration
                        )
                        
                        # Add metrics if requested
                        if include_metrics:
                            function_info['metrics'] = self._get_function_metrics(
                                function_name, region, metrics_days
                            )
                        
                        functions.append(function_info)
                    except ClientError as e:
                        if e.response['Error']['Code'] == 'ResourceNotFoundException':
                            self.logger.warning(f"Function {function_name} not found in region {region}")
                        else:
                            raise
            else:
                # Get all functions in the region
                paginator = regional_client.get_paginator('list_functions')
                
                for page in paginator.paginate():
                    for function_data in page['Functions']:
                        function_info = self._extract_function_details(
                            {'Configuration': function_data}, region, regional_client, include_configuration
                        )
                        
                        # Add metrics if requested
                        if include_metrics:
                            function_info['metrics'] = self._get_function_metrics(
                                function_data['FunctionName'], region, metrics_days
                            )
                        
                        functions.append(function_info)
            
            # Apply tag filters if specified
            if tag_filters:
                filtered_functions = []
                for function in functions:
                    if self._function_matches_tags(function, tag_filters, regional_client):
                        filtered_functions.append(function)
                functions = filtered_functions
            
            return functions
            
        except Exception as e:
            raise Exception(f"Failed to get Lambda functions in region {region}: {str(e)}")
    
    def _extract_function_details(self, 
                                 function_response: Dict[str, Any], 
                                 region: str, 
                                 client: Any,
                                 include_configuration: bool = True) -> Dict[str, Any]:
        """
        Extract detailed information from a Lambda function.
        
        Args:
            function_response: Lambda function data from AWS API
            region: AWS region name
            client: Regional Lambda client
            include_configuration: Whether to include detailed configuration
            
        Returns:
            Comprehensive function information dictionary
        """
        config = function_response['Configuration']
        
        # Basic function information
        function_info = {
            'function_name': config.get('FunctionName'),
            'function_arn': config.get('FunctionArn'),
            'region': region,
            'runtime': config.get('Runtime'),
            'role': config.get('Role'),
            'handler': config.get('Handler'),
            'code_size': config.get('CodeSize'),
            'code_size_human': bytes_to_human_readable(config.get('CodeSize', 0)),
            'description': config.get('Description'),
            'timeout': config.get('Timeout'),
            'memory_size': config.get('MemorySize'),
            'last_modified': config.get('LastModified'),
            'code_sha256': config.get('CodeSha256'),
            'version': config.get('Version'),
            'state': config.get('State'),
            'state_reason': config.get('StateReason'),
            'state_reason_code': config.get('StateReasonCode'),
            'last_update_status': config.get('LastUpdateStatus'),
            'last_update_status_reason': config.get('LastUpdateStatusReason'),
            'package_type': config.get('PackageType', 'Zip')
        }
        
        # VPC configuration
        if config.get('VpcConfig'):
            vpc_config = config['VpcConfig']
            function_info['vpc_config'] = {
                'subnet_ids': vpc_config.get('SubnetIds', []),
                'security_group_ids': vpc_config.get('SecurityGroupIds', []),
                'vpc_id': vpc_config.get('VpcId')
            }
        
        # Environment variables
        if config.get('Environment') and config['Environment'].get('Variables'):
            function_info['environment_variables_count'] = len(config['Environment']['Variables'])
            # Don't expose actual values for security
            function_info['environment_variable_keys'] = list(config['Environment']['Variables'].keys())
        
        # Layers
        if config.get('Layers'):
            function_info['layers'] = [
                {
                    'arn': layer.get('Arn'),
                    'code_size': layer.get('CodeSize'),
                    'signing_profile_version_arn': layer.get('SigningProfileVersionArn'),
                    'signing_job_arn': layer.get('SigningJobArn')
                } for layer in config['Layers']
            ]
            function_info['layers_count'] = len(config['Layers'])
        
        # Dead letter queue configuration
        if config.get('DeadLetterConfig'):
            function_info['dead_letter_config'] = {
                'target_arn': config['DeadLetterConfig'].get('TargetArn')
            }
        
        # Tracing configuration
        if config.get('TracingConfig'):
            function_info['tracing_mode'] = config['TracingConfig'].get('Mode')
        
        # Reserved concurrency
        function_info['reserved_concurrency_executions'] = config.get('ReservedConcurrencyExecutions')
        
        # Add detailed configuration if requested
        if include_configuration:
            try:
                # Get function configuration
                function_config = client.get_function_configuration(
                    FunctionName=config['FunctionName']
                )
                function_info['detailed_config'] = {
                    'master_arn': function_config.get('MasterArn'),
                    'revision_id': function_config.get('RevisionId'),
                    'kms_key_arn': function_config.get('KMSKeyArn'),
                    'signing_profile_version_arn': function_config.get('SigningProfileVersionArn'),
                    'signing_job_arn': function_config.get('SigningJobArn'),
                    'architectures': function_config.get('Architectures', []),
                    'ephemeral_storage': function_config.get('EphemeralStorage', {}).get('Size', 512),
                    'snap_start': function_config.get('SnapStart', {}).get('ApplyOn'),
                    'runtime_version_config': function_config.get('RuntimeVersionConfig', {})
                }
                
                # Get event source mappings
                try:
                    mappings = client.list_event_source_mappings(
                        FunctionName=config['FunctionName']
                    )
                    function_info['event_source_mappings'] = [
                        {
                            'uuid': mapping.get('UUID'),
                            'event_source_arn': mapping.get('EventSourceArn'),
                            'state': mapping.get('State'),
                            'batch_size': mapping.get('BatchSize'),
                            'starting_position': mapping.get('StartingPosition')
                        } for mapping in mappings.get('EventSourceMappings', [])
                    ]
                    function_info['event_source_mappings_count'] = len(mappings.get('EventSourceMappings', []))
                except Exception as e:
                    self.logger.debug(f"Could not get event source mappings for {config['FunctionName']}: {str(e)}")
                
            except Exception as e:
                self.logger.debug(f"Could not get detailed configuration for {config['FunctionName']}: {str(e)}")
        
        return function_info
    
    def _get_function_metrics(self, function_name: str, region: str, days: int = 7) -> Dict[str, Any]:
        """
        Get CloudWatch metrics for a Lambda function.
        
        Args:
            function_name: Lambda function name
            region: AWS region
            days: Number of days of metrics to retrieve
            
        Returns:
            Dictionary containing function metrics
        """
        try:
            cloudwatch = self.cloudwatch_clients.get(region)
            if not cloudwatch:
                return {'error': 'CloudWatch client not available for region'}
            
            end_time = datetime.now(timezone.utc)
            start_time = end_time - timedelta(days=days)
            
            metrics = {}
            
            # Define metrics to collect
            metric_queries = [
                {'metric_name': 'Invocations', 'statistic': 'Sum'},
                {'metric_name': 'Errors', 'statistic': 'Sum'},
                {'metric_name': 'Throttles', 'statistic': 'Sum'},
                {'metric_name': 'Duration', 'statistic': 'Average'},
                {'metric_name': 'Duration', 'statistic': 'Maximum'},
                {'metric_name': 'ConcurrentExecutions', 'statistic': 'Maximum'},
                {'metric_name': 'UnreservedConcurrentExecutions', 'statistic': 'Maximum'}
            ]
            
            for query in metric_queries:
                try:
                    response = cloudwatch.get_metric_statistics(
                        Namespace='AWS/Lambda',
                        MetricName=query['metric_name'],
                        Dimensions=[
                            {
                                'Name': 'FunctionName',
                                'Value': function_name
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
                        # Calculate total and average over the period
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
                    self.logger.debug(f"Could not get {query['metric_name']} metric for {function_name}: {str(e)}")
            
            # Calculate derived metrics
            if 'invocations_sum' in metrics and 'errors_sum' in metrics:
                invocations_total = metrics['invocations_sum']['total'] or 0
                errors_total = metrics['errors_sum']['total'] or 0
                metrics['error_rate'] = (errors_total / invocations_total * 100) if invocations_total > 0 else 0
            
            if 'invocations_sum' in metrics and 'throttles_sum' in metrics:
                invocations_total = metrics['invocations_sum']['total'] or 0
                throttles_total = metrics['throttles_sum']['total'] or 0
                metrics['throttle_rate'] = (throttles_total / invocations_total * 100) if invocations_total > 0 else 0
            
            metrics['period_days'] = days
            metrics['start_time'] = format_timestamp(start_time)
            metrics['end_time'] = format_timestamp(end_time)
            
            return metrics
            
        except Exception as e:
            return {'error': f"Failed to get metrics: {str(e)}"}
    
    def _function_matches_tags(self, function: Dict[str, Any], tag_filters: Dict[str, str], client: Any) -> bool:
        """
        Check if a function matches tag filters.
        
        Args:
            function: Function information dictionary
            tag_filters: Tag filters to check
            client: Lambda client
            
        Returns:
            True if function matches all tag filters
        """
        try:
            response = client.list_tags(Resource=function['function_arn'])
            tags = response.get('Tags', {})
            
            return all(tags.get(key) == value for key, value in tag_filters.items())
            
        except Exception as e:
            self.logger.debug(f"Could not get tags for {function['function_name']}: {str(e)}")
            return False
    
    def _calculate_memory_statistics(self, functions: List[Dict[str, Any]]) -> Dict[str, Any]:
        """Calculate memory allocation statistics across all functions."""
        memory_sizes = [f['memory_size'] for f in functions if f.get('memory_size')]
        
        if not memory_sizes:
            return {'error': 'No memory data available'}
        
        return {
            'min_memory_mb': min(memory_sizes),
            'max_memory_mb': max(memory_sizes),
            'avg_memory_mb': sum(memory_sizes) / len(memory_sizes),
            'total_allocated_mb': sum(memory_sizes),
            'unique_memory_configs': list(set(memory_sizes))
        }
    
    def _calculate_timeout_statistics(self, functions: List[Dict[str, Any]]) -> Dict[str, Any]:
        """Calculate timeout statistics across all functions."""
        timeouts = [f['timeout'] for f in functions if f.get('timeout')]
        
        if not timeouts:
            return {'error': 'No timeout data available'}
        
        return {
            'min_timeout_seconds': min(timeouts),
            'max_timeout_seconds': max(timeouts),
            'avg_timeout_seconds': sum(timeouts) / len(timeouts),
            'unique_timeout_configs': list(set(timeouts))
        }


def main():
    """Main function for CLI usage."""
    import argparse
    
    parser = argparse.ArgumentParser(description='Monitor AWS Lambda functions')
    parser.add_argument('--regions', nargs='+', help='AWS regions to monitor')
    parser.add_argument('--functions', nargs='+', help='Specific function names to monitor')
    parser.add_argument('--profile', help='AWS profile to use')
    parser.add_argument('--no-metrics', action='store_true', help='Skip CloudWatch metrics')
    parser.add_argument('--no-config', action='store_true', help='Skip detailed configuration')
    parser.add_argument('--metrics-days', type=int, default=7, help='Days of metrics to retrieve')
    
    args = parser.parse_args()
    
    monitor = LambdaMonitor(regions=args.regions, profile=args.profile)
    monitor.run(
        function_names=args.functions,
        include_metrics=not args.no_metrics,
        include_configuration=not args.no_config,
        metrics_days=args.metrics_days
    )


if __name__ == "__main__":
    main()
