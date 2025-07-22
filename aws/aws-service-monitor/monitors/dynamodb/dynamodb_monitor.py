#!/usr/bin/env python3
"""
DynamoDB Monitor - Comprehensive monitoring for DynamoDB tables.

This monitor provides:
- List all DynamoDB tables across regions
- Get table details: read/write capacity, billing mode, table class
- Extract GSI/LSI configurations and capacity
- Monitor table and index metrics
- Check table storage, consumed capacity, IOPS
- Include table tags and configurations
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


class DynamoDBMonitor(BaseMonitor):
    """
    Comprehensive DynamoDB monitoring across all AWS regions.
    """
    
    def __init__(self, regions: Optional[List[str]] = None, profile: Optional[str] = None):
        """
        Initialize DynamoDB monitor.
        
        Args:
            regions: List of AWS regions to monitor. If None, monitors all regions.
            profile: AWS profile name
        """
        super().__init__('dynamodb', region='us-east-1', profile=profile)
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
            table_names: Optional[List[str]] = None, 
            tag_filters: Optional[Dict[str, str]] = None,
            include_metrics: bool = True,
            include_indexes: bool = True,
            include_streams: bool = True) -> None:
        """
        Monitor DynamoDB tables across all specified regions.
        
        Args:
            table_names: Optional list of specific table names to monitor
            tag_filters: Optional tag filters to apply
            include_metrics: Whether to include CloudWatch metrics
            include_indexes: Whether to include GSI/LSI details
            include_streams: Whether to include DynamoDB Streams details
        """
        try:
            self.logger.info("Starting comprehensive DynamoDB monitoring across regions")
            
            all_tables = []
            region_summaries = {}
            
            for region in self.regions:
                try:
                    self.logger.info(f"Monitoring DynamoDB tables in region: {region}")
                    
                    # Get tables for this region
                    region_tables = self._get_region_tables(
                        region, table_names, tag_filters, include_metrics, include_indexes, include_streams
                    )
                    
                    all_tables.extend(region_tables)
                    
                    # Create region summary
                    region_summaries[region] = {
                        'total_tables': len(region_tables),
                        'active_tables': len([t for t in region_tables if t['table_status'] == 'ACTIVE']),
                        'creating_tables': len([t for t in region_tables if t['table_status'] == 'CREATING']),
                        'billing_modes': list(set([t['billing_mode'] for t in region_tables])),
                        'table_classes': list(set([t.get('table_class', 'STANDARD') for t in region_tables]))
                    }
                    
                except Exception as e:
                    error_info = self.log_error(e, f"monitor_region_{region}")
                    region_summaries[region] = {'error': error_info}
                    continue
            
            # Create comprehensive results
            results = {
                'timestamp': format_timestamp(),
                'service': 'DynamoDB',
                'monitoring_scope': {
                    'regions_monitored': self.regions,
                    'table_filters': {
                        'specific_tables': table_names,
                        'tag_filters': tag_filters
                    },
                    'include_metrics': include_metrics,
                    'include_indexes': include_indexes,
                    'include_streams': include_streams
                },
                'summary': {
                    'total_tables': len(all_tables),
                    'total_regions': len(self.regions),
                    'active_tables': len([t for t in all_tables if t['table_status'] == 'ACTIVE']),
                    'all_billing_modes': list(set([t['billing_mode'] for t in all_tables])),
                    'all_table_classes': list(set([t.get('table_class', 'STANDARD') for t in all_tables])),
                    'regions_with_tables': [r for r in region_summaries.keys() 
                                          if 'error' not in region_summaries[r] and region_summaries[r]['total_tables'] > 0]
                },
                'region_summaries': region_summaries,
                'tables': all_tables
            }
            
            # Output results
            self.output_result(results)
            
            self.logger.info(f"Successfully monitored {len(all_tables)} DynamoDB tables across {len(self.regions)} regions")
            
        except Exception as e:
            error_info = self.log_error(e, operation="monitor_dynamodb_comprehensive")
            self.output_result({'error': error_info})
    
    def _get_region_tables(self, 
                          region: str, 
                          table_names: Optional[List[str]] = None,
                          tag_filters: Optional[Dict[str, str]] = None,
                          include_metrics: bool = True,
                          include_indexes: bool = True,
                          include_streams: bool = True) -> List[Dict[str, Any]]:
        """
        Get DynamoDB tables for a specific region.
        
        Args:
            region: AWS region name
            table_names: Optional list of table names
            tag_filters: Optional tag filters
            include_metrics: Whether to include CloudWatch metrics
            include_indexes: Whether to include GSI/LSI details
            include_streams: Whether to include DynamoDB Streams details
            
        Returns:
            List of table information dictionaries
        """
        try:
            # Create region-specific DynamoDB client
            regional_client = self.session.client('dynamodb', region_name=region)
            
            # Get table names
            if table_names:
                # Use provided table names, but verify they exist
                available_tables = []
                for table_name in table_names:
                    try:
                        regional_client.describe_table(TableName=table_name)
                        available_tables.append(table_name)
                    except ClientError as e:
                        if e.response['Error']['Code'] == 'ResourceNotFoundException':
                            self.logger.warning(f"Table {table_name} not found in region {region}")
                        else:
                            raise
            else:
                # List all tables in the region
                response = regional_client.list_tables()
                available_tables = response['TableNames']
                
                # Handle pagination
                while 'LastEvaluatedTableName' in response:
                    response = regional_client.list_tables(
                        ExclusiveStartTableName=response['LastEvaluatedTableName']
                    )
                    available_tables.extend(response['TableNames'])
            
            tables = []
            for table_name in available_tables:
                try:
                    table_info = self._get_table_details(
                        table_name, regional_client, region,
                        include_metrics, include_indexes, include_streams
                    )
                    tables.append(table_info)
                except Exception as e:
                    self.logger.warning(f"Failed to get details for table {table_name}: {str(e)}")
                    tables.append({
                        'table_name': table_name,
                        'region': region,
                        'error': f'Failed to retrieve details: {str(e)}'
                    })
            
            # Apply tag filters if specified
            if tag_filters:
                tables = self._filter_tables_by_tags(tables, tag_filters, regional_client)
            
            return tables
            
        except Exception as e:
            raise Exception(f"Failed to get DynamoDB tables in region {region}: {str(e)}")
    
    def _get_table_details(self, 
                          table_name: str, 
                          client, 
                          region: str,
                          include_metrics: bool = True,
                          include_indexes: bool = True,
                          include_streams: bool = True) -> Dict[str, Any]:
        """
        Get detailed information for a DynamoDB table.
        
        Args:
            table_name: DynamoDB table name
            client: Regional DynamoDB client
            region: AWS region name
            include_metrics: Whether to include CloudWatch metrics
            include_indexes: Whether to include GSI/LSI details
            include_streams: Whether to include DynamoDB Streams details
            
        Returns:
            Comprehensive table information dictionary
        """
        try:
            # Get table description
            response = client.describe_table(TableName=table_name)
            table = response['Table']
            
            # Extract basic table information
            table_info = self._extract_table_details(table, region)
            
            # Add indexes information if requested
            if include_indexes:
                table_info['indexes'] = self._get_table_indexes(table)
            
            # Add DynamoDB Streams information if requested
            if include_streams:
                table_info['streams'] = self._get_table_streams(table)
            
            # Add CloudWatch metrics if requested
            if include_metrics:
                table_info['metrics'] = self._get_table_metrics(table_name, region)
            
            # Add tags
            try:
                tags_response = client.list_tags_of_resource(ResourceArn=table['TableArn'])
                table_info['tags'] = {tag['Key']: tag['Value'] for tag in tags_response.get('Tags', [])}
            except Exception as e:
                table_info['tags'] = {'error': f'Failed to retrieve tags: {str(e)}'}
            
            return table_info
            
        except Exception as e:
            raise Exception(f"Failed to get table details for {table_name}: {str(e)}")
    
    def _extract_table_details(self, table: Dict[str, Any], region: str) -> Dict[str, Any]:
        """
        Extract detailed information from a DynamoDB table.
        
        Args:
            table: DynamoDB table data from AWS API
            region: AWS region name
            
        Returns:
            Comprehensive table information dictionary
        """
        # Basic table information
        table_info = {
            'table_name': table.get('TableName'),
            'table_arn': table.get('TableArn'),
            'region': region,
            'table_status': table.get('TableStatus'),
            'creation_time': format_timestamp(table.get('CreationDateTime')),
            'table_id': table.get('TableId')
        }
        
        # Billing and capacity configuration
        billing_mode_summary = table.get('BillingModeSummary', {})
        table_info['billing_mode'] = billing_mode_summary.get('BillingMode', 'PROVISIONED')
        table_info['billing_mode_last_update'] = format_timestamp(billing_mode_summary.get('LastUpdateToPayPerRequestDateTime'))
        
        # Provisioned throughput (for PROVISIONED billing mode)
        provisioned_throughput = table.get('ProvisionedThroughput', {})
        table_info['provisioned_throughput'] = {
            'read_capacity_units': provisioned_throughput.get('ReadCapacityUnits', 0),
            'write_capacity_units': provisioned_throughput.get('WriteCapacityUnits', 0),
            'last_increase_time': format_timestamp(provisioned_throughput.get('LastIncreaseDateTime')),
            'last_decrease_time': format_timestamp(provisioned_throughput.get('LastDecreaseDateTime')),
            'number_of_decreases_today': provisioned_throughput.get('NumberOfDecreasesToday', 0)
        }
        
        # Table size and item count
        table_info['table_size'] = {
            'table_size_bytes': table.get('TableSizeBytes', 0),
            'table_size_human': bytes_to_human_readable(table.get('TableSizeBytes', 0)),
            'item_count': table.get('ItemCount', 0)
        }
        
        # Key schema
        table_info['key_schema'] = [
            {
                'attribute_name': key.get('AttributeName'),
                'key_type': key.get('KeyType')
            } for key in table.get('KeySchema', [])
        ]
        
        # Attribute definitions
        table_info['attribute_definitions'] = [
            {
                'attribute_name': attr.get('AttributeName'),
                'attribute_type': attr.get('AttributeType')
            } for attr in table.get('AttributeDefinitions', [])
        ]
        
        # Table class and configuration
        table_info['table_class'] = table.get('TableClassSummary', {}).get('TableClass', 'STANDARD')
        table_info['table_class_last_update'] = format_timestamp(
            table.get('TableClassSummary', {}).get('LastUpdateDateTime')
        )
        
        # Deletion protection
        table_info['deletion_protection_enabled'] = table.get('DeletionProtectionEnabled', False)
        
        # Archival summary (if table was restored from backup)
        archival_summary = table.get('ArchivalSummary', {})
        if archival_summary:
            table_info['archival_summary'] = {
                'archival_date_time': format_timestamp(archival_summary.get('ArchivalDateTime')),
                'archival_reason': archival_summary.get('ArchivalReason'),
                'archival_backup_arn': archival_summary.get('ArchivalBackupArn')
            }
        
        # Restore summary (if table was restored)
        restore_summary = table.get('RestoreSummary', {})
        if restore_summary:
            table_info['restore_summary'] = {
                'source_backup_arn': restore_summary.get('SourceBackupArn'),
                'source_table_arn': restore_summary.get('SourceTableArn'),
                'restore_date_time': format_timestamp(restore_summary.get('RestoreDateTime')),
                'restore_in_progress': restore_summary.get('RestoreInProgress', False)
            }
        
        # Replica information (for Global Tables)
        replicas = table.get('Replicas', [])
        if replicas:
            table_info['global_table_replicas'] = [
                {
                    'region_name': replica.get('RegionName'),
                    'replica_status': replica.get('ReplicaStatus'),
                    'replica_status_description': replica.get('ReplicaStatusDescription'),
                    'kms_master_key_id': replica.get('KMSMasterKeyId'),
                    'provisioned_throughput_override': replica.get('ProvisionedThroughputOverride'),
                    'global_secondary_indexes': replica.get('GlobalSecondaryIndexes', [])
                } for replica in replicas
            ]
        
        # SSE (Server-Side Encryption) configuration
        sse_description = table.get('SSEDescription', {})
        if sse_description:
            table_info['server_side_encryption'] = {
                'status': sse_description.get('Status'),
                'sse_type': sse_description.get('SSEType'),
                'kms_master_key_arn': sse_description.get('KMSMasterKeyArn'),
                'inaccessible_encryption_date_time': format_timestamp(
                    sse_description.get('InaccessibleEncryptionDateTime')
                )
            }
        
        return table_info
    
    def _get_table_indexes(self, table: Dict[str, Any]) -> Dict[str, Any]:
        """
        Get Global Secondary Indexes and Local Secondary Indexes information.
        
        Args:
            table: DynamoDB table data
            
        Returns:
            Dictionary containing indexes information
        """
        indexes_info = {
            'global_secondary_indexes': [],
            'local_secondary_indexes': []
        }
        
        # Global Secondary Indexes
        gsi_list = table.get('GlobalSecondaryIndexes', [])
        for gsi in gsi_list:
            gsi_info = {
                'index_name': gsi.get('IndexName'),
                'index_status': gsi.get('IndexStatus'),
                'index_arn': gsi.get('IndexArn'),
                'key_schema': [
                    {
                        'attribute_name': key.get('AttributeName'),
                        'key_type': key.get('KeyType')
                    } for key in gsi.get('KeySchema', [])
                ],
                'projection': {
                    'projection_type': safe_get(gsi, 'Projection.ProjectionType'),
                    'non_key_attributes': safe_get(gsi, 'Projection.NonKeyAttributes', [])
                },
                'index_size_bytes': gsi.get('IndexSizeBytes', 0),
                'index_size_human': bytes_to_human_readable(gsi.get('IndexSizeBytes', 0)),
                'item_count': gsi.get('ItemCount', 0),
                'backfilling': gsi.get('Backfilling', False)
            }
            
            # Provisioned throughput for GSI
            gsi_throughput = gsi.get('ProvisionedThroughput', {})
            if gsi_throughput:
                gsi_info['provisioned_throughput'] = {
                    'read_capacity_units': gsi_throughput.get('ReadCapacityUnits', 0),
                    'write_capacity_units': gsi_throughput.get('WriteCapacityUnits', 0),
                    'last_increase_time': format_timestamp(gsi_throughput.get('LastIncreaseDateTime')),
                    'last_decrease_time': format_timestamp(gsi_throughput.get('LastDecreaseDateTime')),
                    'number_of_decreases_today': gsi_throughput.get('NumberOfDecreasesToday', 0)
                }
            
            indexes_info['global_secondary_indexes'].append(gsi_info)
        
        # Local Secondary Indexes
        lsi_list = table.get('LocalSecondaryIndexes', [])
        for lsi in lsi_list:
            lsi_info = {
                'index_name': lsi.get('IndexName'),
                'index_arn': lsi.get('IndexArn'),
                'key_schema': [
                    {
                        'attribute_name': key.get('AttributeName'),
                        'key_type': key.get('KeyType')
                    } for key in lsi.get('KeySchema', [])
                ],
                'projection': {
                    'projection_type': safe_get(lsi, 'Projection.ProjectionType'),
                    'non_key_attributes': safe_get(lsi, 'Projection.NonKeyAttributes', [])
                },
                'index_size_bytes': lsi.get('IndexSizeBytes', 0),
                'index_size_human': bytes_to_human_readable(lsi.get('IndexSizeBytes', 0)),
                'item_count': lsi.get('ItemCount', 0)
            }
            
            indexes_info['local_secondary_indexes'].append(lsi_info)
        
        return indexes_info
    
    def _get_table_streams(self, table: Dict[str, Any]) -> Dict[str, Any]:
        """
        Get DynamoDB Streams information.
        
        Args:
            table: DynamoDB table data
            
        Returns:
            Dictionary containing streams information
        """
        streams_info = {
            'stream_enabled': False,
            'stream_specification': None,
            'latest_stream_arn': None,
            'latest_stream_label': None
        }
        
        # Stream specification
        stream_spec = table.get('StreamSpecification', {})
        if stream_spec:
            streams_info['stream_enabled'] = stream_spec.get('StreamEnabled', False)
            streams_info['stream_specification'] = {
                'stream_enabled': stream_spec.get('StreamEnabled', False),
                'stream_view_type': stream_spec.get('StreamViewType')
            }
        
        # Latest stream information
        streams_info['latest_stream_arn'] = table.get('LatestStreamArn')
        streams_info['latest_stream_label'] = table.get('LatestStreamLabel')
        
        return streams_info
    
    def _get_table_metrics(self, table_name: str, region: str) -> Dict[str, Any]:
        """
        Get CloudWatch metrics for a DynamoDB table.
        
        Args:
            table_name: DynamoDB table name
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
            
            # Consumed read/write capacity units
            try:
                read_capacity_response = cloudwatch.get_metric_statistics(
                    Namespace='AWS/DynamoDB',
                    MetricName='ConsumedReadCapacityUnits',
                    Dimensions=[{'Name': 'TableName', 'Value': table_name}],
                    StartTime=start_time,
                    EndTime=end_time,
                    Period=300,
                    Statistics=['Sum', 'Average']
                )
                
                write_capacity_response = cloudwatch.get_metric_statistics(
                    Namespace='AWS/DynamoDB',
                    MetricName='ConsumedWriteCapacityUnits',
                    Dimensions=[{'Name': 'TableName', 'Value': table_name}],
                    StartTime=start_time,
                    EndTime=end_time,
                    Period=300,
                    Statistics=['Sum', 'Average']
                )
                
                read_capacity_data = read_capacity_response.get('Datapoints', [])
                write_capacity_data = write_capacity_response.get('Datapoints', [])
                
                metrics['consumed_capacity'] = {
                    'read_capacity_units_sum': sum(d['Sum'] for d in read_capacity_data),
                    'write_capacity_units_sum': sum(d['Sum'] for d in write_capacity_data),
                    'read_capacity_units_average': round(sum(d['Average'] for d in read_capacity_data) / len(read_capacity_data), 2) if read_capacity_data else 0,
                    'write_capacity_units_average': round(sum(d['Average'] for d in write_capacity_data) / len(write_capacity_data), 2) if write_capacity_data else 0
                }
            except Exception as e:
                metrics['consumed_capacity'] = {'error': str(e)}
            
            # Throttled requests
            try:
                read_throttle_response = cloudwatch.get_metric_statistics(
                    Namespace='AWS/DynamoDB',
                    MetricName='ReadThrottleEvents',
                    Dimensions=[{'Name': 'TableName', 'Value': table_name}],
                    StartTime=start_time,
                    EndTime=end_time,
                    Period=300,
                    Statistics=['Sum']
                )
                
                write_throttle_response = cloudwatch.get_metric_statistics(
                    Namespace='AWS/DynamoDB',
                    MetricName='WriteThrottleEvents',
                    Dimensions=[{'Name': 'TableName', 'Value': table_name}],
                    StartTime=start_time,
                    EndTime=end_time,
                    Period=300,
                    Statistics=['Sum']
                )
                
                read_throttle_data = read_throttle_response.get('Datapoints', [])
                write_throttle_data = write_throttle_response.get('Datapoints', [])
                
                metrics['throttle_events'] = {
                    'read_throttle_events': sum(d['Sum'] for d in read_throttle_data),
                    'write_throttle_events': sum(d['Sum'] for d in write_throttle_data),
                    'total_throttle_events': sum(d['Sum'] for d in read_throttle_data) + sum(d['Sum'] for d in write_throttle_data)
                }
            except Exception as e:
                metrics['throttle_events'] = {'error': str(e)}
            
            # System and user errors
            try:
                system_errors_response = cloudwatch.get_metric_statistics(
                    Namespace='AWS/DynamoDB',
                    MetricName='SystemErrors',
                    Dimensions=[{'Name': 'TableName', 'Value': table_name}],
                    StartTime=start_time,
                    EndTime=end_time,
                    Period=300,
                    Statistics=['Sum']
                )
                
                user_errors_response = cloudwatch.get_metric_statistics(
                    Namespace='AWS/DynamoDB',
                    MetricName='UserErrors',
                    Dimensions=[{'Name': 'TableName', 'Value': table_name}],
                    StartTime=start_time,
                    EndTime=end_time,
                    Period=300,
                    Statistics=['Sum']
                )
                
                system_errors_data = system_errors_response.get('Datapoints', [])
                user_errors_data = user_errors_response.get('Datapoints', [])
                
                metrics['errors'] = {
                    'system_errors': sum(d['Sum'] for d in system_errors_data),
                    'user_errors': sum(d['Sum'] for d in user_errors_data),
                    'total_errors': sum(d['Sum'] for d in system_errors_data) + sum(d['Sum'] for d in user_errors_data)
                }
            except Exception as e:
                metrics['errors'] = {'error': str(e)}
            
            # Successful request latency
            try:
                success_latency_response = cloudwatch.get_metric_statistics(
                    Namespace='AWS/DynamoDB',
                    MetricName='SuccessfulRequestLatency',
                    Dimensions=[
                        {'Name': 'TableName', 'Value': table_name},
                        {'Name': 'Operation', 'Value': 'Query'}
                    ],
                    StartTime=start_time,
                    EndTime=end_time,
                    Period=300,
                    Statistics=['Average']
                )
                
                latency_data = success_latency_response.get('Datapoints', [])
                if latency_data:
                    metrics['request_latency'] = {
                        'query_average_ms': round(sum(d['Average'] for d in latency_data) / len(latency_data), 2)
                    }
            except Exception as e:
                metrics['request_latency'] = {'error': str(e)}
            
            metrics['metrics_period'] = {
                'start_time': format_timestamp(start_time),
                'end_time': format_timestamp(end_time),
                'duration_hours': 1
            }
            
            return metrics
            
        except Exception as e:
            self.logger.warning(f"Failed to get metrics for table {table_name}: {str(e)}")
            return {'error': f'Failed to retrieve metrics: {str(e)}'}
    
    def _filter_tables_by_tags(self, tables: List[Dict[str, Any]], tag_filters: Dict[str, str], client) -> List[Dict[str, Any]]:
        """
        Filter tables by tags.
        
        Args:
            tables: List of table information dictionaries
            tag_filters: Tag key-value pairs to filter by
            client: Regional DynamoDB client
            
        Returns:
            Filtered list of tables
        """
        if not tag_filters:
            return tables
        
        filtered_tables = []
        
        for table in tables:
            if 'error' in table:
                # Skip tables with errors
                continue
                
            try:
                tags = table.get('tags', {})
                
                # Skip if tags couldn't be retrieved
                if isinstance(tags, dict) and 'error' in tags:
                    continue
                
                # Check if all tag filters match
                matches = all(
                    tags.get(key) == value 
                    for key, value in tag_filters.items()
                )
                
                if matches:
                    filtered_tables.append(table)
                    
            except Exception as e:
                self.logger.warning(f"Failed to filter table {table.get('table_name', 'unknown')}: {str(e)}")
                continue
        
        return filtered_tables


def main():
    """
    Example usage of the DynamoDB monitor.
    """
    import argparse
    
    parser = argparse.ArgumentParser(description='DynamoDB Table Monitor')
    parser.add_argument('--regions', nargs='+', help='AWS regions to monitor')
    parser.add_argument('--table-names', nargs='+', help='Specific table names to monitor')
    parser.add_argument('--tag-key', help='Tag key for filtering')
    parser.add_argument('--tag-value', help='Tag value for filtering')
    parser.add_argument('--profile', help='AWS profile to use')
    parser.add_argument('--no-metrics', action='store_true', help='Skip CloudWatch metrics')
    parser.add_argument('--no-indexes', action='store_true', help='Skip GSI/LSI details')
    parser.add_argument('--no-streams', action='store_true', help='Skip DynamoDB Streams details')
    
    args = parser.parse_args()
    
    # Prepare tag filters
    tag_filters = None
    if args.tag_key and args.tag_value:
        tag_filters = {args.tag_key: args.tag_value}
    
    # Initialize and run monitor
    monitor = DynamoDBMonitor(regions=args.regions, profile=args.profile)
    
    monitor.run(
        table_names=args.table_names,
        tag_filters=tag_filters,
        include_metrics=not args.no_metrics,
        include_indexes=not args.no_indexes,
        include_streams=not args.no_streams
    )


if __name__ == "__main__":
    main()
