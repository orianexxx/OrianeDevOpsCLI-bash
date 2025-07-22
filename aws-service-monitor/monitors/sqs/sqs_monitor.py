#!/usr/bin/env python3
"""
AWS SQS Monitor - Comprehensive monitoring for SQS queues across regions.

This monitor provides:
- List all SQS queues across regions
- Monitor queue attributes and configurations
- Track message counts, throughput, and processing metrics
- Monitor dead letter queues and message retention
- Track resource allocations and usage patterns
- Monitor FIFO and standard queue performance
- Check queue redrive policies and visibility timeouts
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


class SQSMonitor(BaseMonitor):
    """
    Comprehensive SQS monitoring across all AWS regions.
    """
    
    def __init__(self, regions: Optional[List[str]] = None, profile: Optional[str] = None):
        """
        Initialize SQS monitor.
        
        Args:
            regions: List of AWS regions to monitor. If None, monitors all regions.
            profile: AWS profile name
        """
        super().__init__('sqs', region='us-east-1', profile=profile)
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
            queue_names: Optional[List[str]] = None,
            queue_name_prefix: Optional[str] = None, 
            tag_filters: Optional[Dict[str, str]] = None,
            include_metrics: bool = True,
            include_dlq_analysis: bool = True,
            metrics_days: int = 7,
            max_queues_per_region: int = 1000) -> None:
        """
        Monitor SQS queues across all specified regions.
        
        Args:
            queue_names: Optional list of specific queue names to monitor
            queue_name_prefix: Optional prefix to filter queue names
            tag_filters: Optional tag filters to apply
            include_metrics: Whether to include CloudWatch metrics
            include_dlq_analysis: Whether to analyze dead letter queues
            metrics_days: Number of days of metrics to retrieve
            max_queues_per_region: Maximum number of queues to process per region
        """
        try:
            self.logger.info("Starting comprehensive SQS monitoring across regions")
            
            all_queues = []
            region_summaries = {}
            
            for region in self.regions:
                try:
                    self.logger.info(f"Monitoring SQS queues in region: {region}")
                    
                    # Get queues for this region
                    region_queues = self._get_region_queues(
                        region, queue_names, queue_name_prefix, tag_filters, 
                        include_metrics, include_dlq_analysis, metrics_days, max_queues_per_region
                    )
                    
                    all_queues.extend(region_queues)
                    
                    # Create region summary
                    region_summaries[region] = {
                        'total_queues': len(region_queues),
                        'standard_queues': len([q for q in region_queues if not q.get('is_fifo', False)]),
                        'fifo_queues': len([q for q in region_queues if q.get('is_fifo', False)]),
                        'dead_letter_queues': len([q for q in region_queues if q.get('is_dead_letter_queue', False)]),
                        'queues_with_dlq': len([q for q in region_queues if q.get('dead_letter_queue_arn')]),
                        'total_messages': sum([q.get('approximate_number_of_messages', 0) for q in region_queues]),
                        'total_in_flight': sum([q.get('approximate_number_of_messages_not_visible', 0) for q in region_queues]),
                        'total_delayed': sum([q.get('approximate_number_of_messages_delayed', 0) for q in region_queues]),
                        'visibility_timeout_ranges': {
                            'min': min([q.get('visibility_timeout_seconds', 0) for q in region_queues], default=0),
                            'max': max([q.get('visibility_timeout_seconds', 0) for q in region_queues], default=0),
                            'avg': sum([q.get('visibility_timeout_seconds', 0) for q in region_queues]) / max(len(region_queues), 1)
                        }
                    }
                    
                except Exception as e:
                    error_info = self.log_error(e, f"monitor_region_{region}")
                    region_summaries[region] = {'error': error_info}
                    continue
            
            # Create comprehensive results
            results = {
                'timestamp': format_timestamp(),
                'service': 'SQS',
                'monitoring_scope': {
                    'regions_monitored': self.regions,
                    'queue_filters': {
                        'specific_queues': queue_names,
                        'queue_name_prefix': queue_name_prefix,
                        'tag_filters': tag_filters
                    },
                    'include_metrics': include_metrics,
                    'include_dlq_analysis': include_dlq_analysis,
                    'metrics_days': metrics_days,
                    'max_queues_per_region': max_queues_per_region
                },
                'summary': {
                    'total_queues': len(all_queues),
                    'total_regions': len(self.regions),
                    'queue_type_breakdown': self._calculate_queue_type_breakdown(all_queues),
                    'message_statistics': self._calculate_message_statistics(all_queues),
                    'configuration_statistics': self._calculate_configuration_statistics(all_queues),
                    'dead_letter_queue_analysis': self._analyze_dead_letter_queues(all_queues) if include_dlq_analysis else None,
                    'regions_with_queues': [r for r in region_summaries.keys() 
                                          if 'error' not in region_summaries[r] and region_summaries[r]['total_queues'] > 0]
                },
                'region_summaries': region_summaries,
                'queues': all_queues
            }
            
            # Output results
            self.output_result(results)
            
            self.logger.info(f"Successfully monitored {len(all_queues)} SQS queues across {len(self.regions)} regions")
            
        except Exception as e:
            error_info = self.log_error(e, operation="monitor_sqs_comprehensive")
            self.output_result({'error': error_info})
    
    def _get_region_queues(self, 
                          region: str,
                          queue_names: Optional[List[str]] = None,
                          queue_name_prefix: Optional[str] = None,
                          tag_filters: Optional[Dict[str, str]] = None,
                          include_metrics: bool = True,
                          include_dlq_analysis: bool = True,
                          metrics_days: int = 7,
                          max_queues_per_region: int = 1000) -> List[Dict[str, Any]]:
        """
        Get SQS queues for a specific region.
        
        Args:
            region: AWS region name
            queue_names: Optional list of specific queue names
            queue_name_prefix: Optional prefix for queue names
            tag_filters: Optional tag filters
            include_metrics: Whether to include CloudWatch metrics
            include_dlq_analysis: Whether to analyze dead letter queues
            metrics_days: Number of days of metrics to retrieve
            max_queues_per_region: Maximum number of queues to process
            
        Returns:
            List of queue information dictionaries
        """
        try:
            # Create region-specific SQS client
            regional_client = self.session.client('sqs', region_name=region)
            
            queues = []
            
            if queue_names:
                # Get specific queues by name
                for queue_name in queue_names:
                    try:
                        # Get queue URL
                        url_response = regional_client.get_queue_url(QueueName=queue_name)
                        queue_url = url_response['QueueUrl']
                        
                        queue_info = self._extract_queue_details(
                            regional_client, queue_url, region, include_metrics, 
                            include_dlq_analysis, metrics_days
                        )
                        queues.append(queue_info)
                        
                    except ClientError as e:
                        if e.response['Error']['Code'] == 'AWS.SimpleQueueService.NonExistentQueue':
                            self.logger.warning(f"Queue {queue_name} not found in region {region}")
                        else:
                            raise
            else:
                # List all queues or those matching prefix
                list_params = {}
                if queue_name_prefix:
                    list_params['QueueNamePrefix'] = queue_name_prefix
                if max_queues_per_region < 1000:
                    list_params['MaxResults'] = max_queues_per_region
                
                response = regional_client.list_queues(**list_params)
                queue_urls = response.get('QueueUrls', [])
                
                # Process each queue
                for queue_url in queue_urls:
                    try:
                        queue_info = self._extract_queue_details(
                            regional_client, queue_url, region, include_metrics,
                            include_dlq_analysis, metrics_days
                        )
                        queues.append(queue_info)
                        
                        # Limit processing if too many queues
                        if len(queues) >= max_queues_per_region:
                            self.logger.warning(f"Limiting processing to {max_queues_per_region} queues in {region}")
                            break
                            
                    except Exception as e:
                        self.logger.warning(f"Failed to process queue {queue_url}: {str(e)}")
                        continue
            
            # Apply tag filters if specified
            if tag_filters:
                filtered_queues = []
                for queue in queues:
                    if self._queue_matches_tags(queue, tag_filters, regional_client):
                        filtered_queues.append(queue)
                queues = filtered_queues
            
            return queues
            
        except Exception as e:
            raise Exception(f"Failed to get SQS queues in region {region}: {str(e)}")
    
    def _extract_queue_details(self, 
                              client: Any, 
                              queue_url: str, 
                              region: str,
                              include_metrics: bool = True,
                              include_dlq_analysis: bool = True,
                              metrics_days: int = 7) -> Dict[str, Any]:
        """
        Extract detailed information from an SQS queue.
        
        Args:
            client: Regional SQS client
            queue_url: SQS queue URL
            region: AWS region name
            include_metrics: Whether to include CloudWatch metrics
            include_dlq_analysis: Whether to analyze dead letter queue
            metrics_days: Number of days of metrics to retrieve
            
        Returns:
            Comprehensive queue information dictionary
        """
        try:
            # Get queue attributes
            attributes_response = client.get_queue_attributes(
                QueueUrl=queue_url,
                AttributeNames=['All']
            )
            attributes = attributes_response.get('Attributes', {})
            
            # Extract queue name from URL
            queue_name = queue_url.split('/')[-1]
            
            # Basic queue information
            queue_info = {
                'queue_name': queue_name,
                'queue_url': queue_url,
                'queue_arn': attributes.get('QueueArn'),
                'region': region,
                'is_fifo': queue_name.endswith('.fifo'),
                'created_timestamp': attributes.get('CreatedTimestamp'),
                'created_date': format_timestamp(
                    datetime.fromtimestamp(float(attributes.get('CreatedTimestamp', 0)), tz=timezone.utc)
                ) if attributes.get('CreatedTimestamp') else None,
                'last_modified_timestamp': attributes.get('LastModifiedTimestamp'),
                'last_modified_date': format_timestamp(
                    datetime.fromtimestamp(float(attributes.get('LastModifiedTimestamp', 0)), tz=timezone.utc)
                ) if attributes.get('LastModifiedTimestamp') else None
            }
            
            # Message counts and queue state
            queue_info.update({
                'approximate_number_of_messages': int(attributes.get('ApproximateNumberOfMessages', 0)),
                'approximate_number_of_messages_not_visible': int(attributes.get('ApproximateNumberOfMessagesNotVisible', 0)),
                'approximate_number_of_messages_delayed': int(attributes.get('ApproximateNumberOfMessagesDelayed', 0)),
                'message_retention_period_seconds': int(attributes.get('MessageRetentionPeriod', 0)),
                'message_retention_period_days': round(int(attributes.get('MessageRetentionPeriod', 0)) / 86400, 1),
                'visibility_timeout_seconds': int(attributes.get('VisibilityTimeout', 0)),
                'max_message_size_bytes': int(attributes.get('MaxMessageSize', 0)),
                'max_message_size_human': bytes_to_human_readable(int(attributes.get('MaxMessageSize', 0))),
                'delay_seconds': int(attributes.get('DelaySeconds', 0)),
                'receive_message_wait_time_seconds': int(attributes.get('ReceiveMessageWaitTimeSeconds', 0))
            })
            
            # Dead letter queue configuration
            redrive_policy = attributes.get('RedrivePolicy')
            if redrive_policy:
                import json
                try:
                    policy = json.loads(redrive_policy)
                    queue_info['dead_letter_queue_arn'] = policy.get('deadLetterTargetArn')
                    queue_info['max_receive_count'] = policy.get('maxReceiveCount')
                    queue_info['has_dead_letter_queue'] = True
                except json.JSONDecodeError:
                    self.logger.warning(f"Failed to parse redrive policy for queue {queue_name}")
            else:
                queue_info['has_dead_letter_queue'] = False
            
            # Check if this queue is a dead letter queue
            queue_info['is_dead_letter_queue'] = self._is_dead_letter_queue(queue_info['queue_arn'], client, region)
            
            # FIFO-specific attributes
            if queue_info['is_fifo']:
                queue_info['fifo_throughput_limit'] = attributes.get('FifoThroughputLimit', 'perQueue')
                queue_info['deduplication_scope'] = attributes.get('DeduplicationScope', 'queue')
                queue_info['content_based_deduplication'] = attributes.get('ContentBasedDeduplication', 'false') == 'true'
            
            # KMS encryption
            kms_master_key_id = attributes.get('KmsMasterKeyId')
            if kms_master_key_id:
                queue_info['kms_master_key_id'] = kms_master_key_id
                queue_info['kms_data_key_reuse_period_seconds'] = int(attributes.get('KmsDataKeyReusePeriodSeconds', 0))
                queue_info['is_encrypted'] = True
            else:
                queue_info['is_encrypted'] = False
            
            # Get queue tags
            try:
                tags_response = client.list_queue_tags(QueueUrl=queue_url)
                queue_info['tags'] = tags_response.get('Tags', {})
            except Exception as e:
                self.logger.debug(f"Could not get tags for queue {queue_name}: {str(e)}")
                queue_info['tags'] = {}
            
            # Add CloudWatch metrics if requested
            if include_metrics:
                queue_info['metrics'] = self._get_queue_metrics(queue_name, region, metrics_days)
            
            # Add dead letter queue analysis if requested
            if include_dlq_analysis and queue_info.get('dead_letter_queue_arn'):
                queue_info['dlq_analysis'] = self._analyze_dead_letter_queue(
                    queue_info['dead_letter_queue_arn'], client, region
                )
            
            return queue_info
            
        except Exception as e:
            self.logger.error(f"Failed to extract details for queue {queue_url}: {str(e)}")
            return {
                'queue_url': queue_url,
                'queue_name': queue_url.split('/')[-1] if queue_url else 'unknown',
                'region': region,
                'error': str(e)
            }
    
    def _is_dead_letter_queue(self, queue_arn: str, client: Any, region: str) -> bool:
        """
        Check if a queue is used as a dead letter queue by other queues.
        
        Args:
            queue_arn: ARN of the queue to check
            client: SQS client
            region: AWS region
            
        Returns:
            True if this queue is used as a DLQ
        """
        try:
            # This is a simplified check - in reality, we'd need to check all queues
            # to see if they reference this queue as their DLQ
            # For now, we use naming conventions
            queue_name = queue_arn.split(':')[-1]
            return 'dlq' in queue_name.lower() or 'deadletter' in queue_name.lower() or queue_name.endswith('-dl')
        except Exception:
            return False
    
    def _analyze_dead_letter_queue(self, dlq_arn: str, client: Any, region: str) -> Dict[str, Any]:
        """
        Analyze a dead letter queue.
        
        Args:
            dlq_arn: Dead letter queue ARN
            client: SQS client
            region: AWS region
            
        Returns:
            DLQ analysis information
        """
        try:
            # Extract queue name from ARN
            dlq_name = dlq_arn.split(':')[-1]
            
            # Get queue URL
            try:
                url_response = client.get_queue_url(QueueName=dlq_name)
                dlq_url = url_response['QueueUrl']
            except ClientError:
                return {'error': 'Dead letter queue not found'}
            
            # Get DLQ attributes
            attributes_response = client.get_queue_attributes(
                QueueUrl=dlq_url,
                AttributeNames=['All']
            )
            attributes = attributes_response.get('Attributes', {})
            
            return {
                'dlq_name': dlq_name,
                'dlq_url': dlq_url,
                'dlq_arn': dlq_arn,
                'messages_in_dlq': int(attributes.get('ApproximateNumberOfMessages', 0)),
                'messages_not_visible_in_dlq': int(attributes.get('ApproximateNumberOfMessagesNotVisible', 0)),
                'dlq_created_timestamp': attributes.get('CreatedTimestamp'),
                'dlq_last_modified_timestamp': attributes.get('LastModifiedTimestamp'),
                'dlq_retention_period_seconds': int(attributes.get('MessageRetentionPeriod', 0)),
                'dlq_retention_period_days': round(int(attributes.get('MessageRetentionPeriod', 0)) / 86400, 1)
            }
            
        except Exception as e:
            return {'error': f"Failed to analyze DLQ: {str(e)}"}
    
    def _get_queue_metrics(self, queue_name: str, region: str, days: int = 7) -> Dict[str, Any]:
        """
        Get CloudWatch metrics for an SQS queue.
        
        Args:
            queue_name: SQS queue name
            region: AWS region
            days: Number of days of metrics to retrieve
            
        Returns:
            Dictionary containing queue metrics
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
                {'metric_name': 'NumberOfMessagesSent', 'statistic': 'Sum'},
                {'metric_name': 'NumberOfMessagesReceived', 'statistic': 'Sum'},
                {'metric_name': 'NumberOfMessagesDeleted', 'statistic': 'Sum'},
                {'metric_name': 'ApproximateNumberOfMessagesVisible', 'statistic': 'Average'},
                {'metric_name': 'ApproximateNumberOfMessagesNotVisible', 'statistic': 'Average'},
                {'metric_name': 'ApproximateNumberOfMessagesDelayed', 'statistic': 'Average'},
                {'metric_name': 'NumberOfEmptyReceives', 'statistic': 'Sum'},
                {'metric_name': 'ApproximateAgeOfOldestMessage', 'statistic': 'Maximum'},
                {'metric_name': 'SentMessageSize', 'statistic': 'Average'},
                {'metric_name': 'SentMessageSize', 'statistic': 'Maximum'}
            ]
            
            for query in metric_queries:
                try:
                    response = cloudwatch.get_metric_statistics(
                        Namespace='AWS/SQS',
                        MetricName=query['metric_name'],
                        Dimensions=[
                            {
                                'Name': 'QueueName',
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
            
            # Calculate derived metrics
            if 'numberofssmessagessent_sum' in metrics and 'numberofmessagesreceived_sum' in metrics:
                sent_total = metrics['numberofmessagessent_sum']['total'] or 0
                received_total = metrics['numberofmessagesreceived_sum']['total'] or 0
                if sent_total > 0:
                    metrics['message_processing_rate'] = (received_total / sent_total) * 100
            
            if 'numberofmessagesreceived_sum' in metrics and 'numberofemptyreceives_sum' in metrics:
                received_total = metrics['numberofmessagesreceived_sum']['total'] or 0
                empty_receives_total = metrics['numberofemptyreceives_sum']['total'] or 0
                total_receives = received_total + empty_receives_total
                if total_receives > 0:
                    metrics['receive_efficiency'] = (received_total / total_receives) * 100
            
            metrics['period_days'] = days
            metrics['start_time'] = format_timestamp(start_time)
            metrics['end_time'] = format_timestamp(end_time)
            
            return metrics
            
        except Exception as e:
            return {'error': f"Failed to get metrics: {str(e)}"}
    
    def _queue_matches_tags(self, queue: Dict[str, Any], tag_filters: Dict[str, str], client: Any) -> bool:
        """
        Check if a queue matches tag filters.
        
        Args:
            queue: Queue information dictionary
            tag_filters: Tag filters to check
            client: SQS client
            
        Returns:
            True if queue matches all tag filters
        """
        try:
            queue_tags = queue.get('tags', {})
            return all(queue_tags.get(key) == value for key, value in tag_filters.items())
        except Exception as e:
            self.logger.debug(f"Could not check tags for {queue.get('queue_name', 'unknown')}: {str(e)}")
            return False
    
    def _calculate_queue_type_breakdown(self, queues: List[Dict[str, Any]]) -> Dict[str, Any]:
        """Calculate queue type breakdown statistics."""
        if not queues:
            return {'error': 'No queue data available'}
        
        return {
            'total_queues': len(queues),
            'standard_queues': len([q for q in queues if not q.get('is_fifo', False)]),
            'fifo_queues': len([q for q in queues if q.get('is_fifo', False)]),
            'encrypted_queues': len([q for q in queues if q.get('is_encrypted', False)]),
            'queues_with_dlq': len([q for q in queues if q.get('has_dead_letter_queue', False)]),
            'dead_letter_queues': len([q for q in queues if q.get('is_dead_letter_queue', False)])
        }
    
    def _calculate_message_statistics(self, queues: List[Dict[str, Any]]) -> Dict[str, Any]:
        """Calculate message statistics across all queues."""
        if not queues:
            return {'error': 'No queue data available'}
        
        total_messages = sum([q.get('approximate_number_of_messages', 0) for q in queues])
        total_in_flight = sum([q.get('approximate_number_of_messages_not_visible', 0) for q in queues])
        total_delayed = sum([q.get('approximate_number_of_messages_delayed', 0) for q in queues])
        
        # Message retention analysis
        retention_periods = [q.get('message_retention_period_seconds', 0) for q in queues if q.get('message_retention_period_seconds')]
        
        return {
            'total_visible_messages': total_messages,
            'total_in_flight_messages': total_in_flight,
            'total_delayed_messages': total_delayed,
            'total_all_messages': total_messages + total_in_flight + total_delayed,
            'queues_with_messages': len([q for q in queues if q.get('approximate_number_of_messages', 0) > 0]),
            'queues_with_in_flight_messages': len([q for q in queues if q.get('approximate_number_of_messages_not_visible', 0) > 0]),
            'queues_with_delayed_messages': len([q for q in queues if q.get('approximate_number_of_messages_delayed', 0) > 0]),
            'message_retention_statistics': {
                'min_retention_seconds': min(retention_periods) if retention_periods else 0,
                'max_retention_seconds': max(retention_periods) if retention_periods else 0,
                'avg_retention_seconds': sum(retention_periods) / len(retention_periods) if retention_periods else 0,
                'min_retention_days': round(min(retention_periods) / 86400, 1) if retention_periods else 0,
                'max_retention_days': round(max(retention_periods) / 86400, 1) if retention_periods else 0,
                'avg_retention_days': round(sum(retention_periods) / len(retention_periods) / 86400, 1) if retention_periods else 0
            }
        }
    
    def _calculate_configuration_statistics(self, queues: List[Dict[str, Any]]) -> Dict[str, Any]:
        """Calculate configuration statistics across all queues."""
        if not queues:
            return {'error': 'No queue data available'}
        
        # Visibility timeout analysis
        visibility_timeouts = [q.get('visibility_timeout_seconds', 0) for q in queues if q.get('visibility_timeout_seconds')]
        
        # Max message size analysis
        max_message_sizes = [q.get('max_message_size_bytes', 0) for q in queues if q.get('max_message_size_bytes')]
        
        # Delay seconds analysis
        delay_seconds = [q.get('delay_seconds', 0) for q in queues if q.get('delay_seconds') is not None]
        
        return {
            'visibility_timeout_statistics': {
                'min_visibility_timeout': min(visibility_timeouts) if visibility_timeouts else 0,
                'max_visibility_timeout': max(visibility_timeouts) if visibility_timeouts else 0,
                'avg_visibility_timeout': sum(visibility_timeouts) / len(visibility_timeouts) if visibility_timeouts else 0,
                'unique_visibility_timeouts': list(set(visibility_timeouts)) if visibility_timeouts else []
            },
            'max_message_size_statistics': {
                'min_max_message_size': min(max_message_sizes) if max_message_sizes else 0,
                'max_max_message_size': max(max_message_sizes) if max_message_sizes else 0,
                'avg_max_message_size': sum(max_message_sizes) / len(max_message_sizes) if max_message_sizes else 0,
                'unique_max_message_sizes': list(set(max_message_sizes)) if max_message_sizes else []
            },
            'delay_statistics': {
                'queues_with_delay': len([q for q in queues if q.get('delay_seconds', 0) > 0]),
                'min_delay_seconds': min(delay_seconds) if delay_seconds else 0,
                'max_delay_seconds': max(delay_seconds) if delay_seconds else 0,
                'avg_delay_seconds': sum(delay_seconds) / len(delay_seconds) if delay_seconds else 0
            },
            'polling_statistics': {
                'long_polling_queues': len([q for q in queues if q.get('receive_message_wait_time_seconds', 0) > 0]),
                'short_polling_queues': len([q for q in queues if q.get('receive_message_wait_time_seconds', 0) == 0])
            }
        }
    
    def _analyze_dead_letter_queues(self, queues: List[Dict[str, Any]]) -> Dict[str, Any]:
        """Analyze dead letter queue usage across all queues."""
        if not queues:
            return {'error': 'No queue data available'}
        
        dlq_queues = [q for q in queues if q.get('is_dead_letter_queue', False)]
        queues_with_dlq = [q for q in queues if q.get('has_dead_letter_queue', False)]
        
        # Max receive count analysis for queues with DLQ
        max_receive_counts = [q.get('max_receive_count', 0) for q in queues_with_dlq if q.get('max_receive_count')]
        
        return {
            'total_dead_letter_queues': len(dlq_queues),
            'queues_with_dlq_configured': len(queues_with_dlq),
            'queues_without_dlq': len(queues) - len(queues_with_dlq) - len(dlq_queues),
            'dlq_usage_percentage': (len(queues_with_dlq) / len(queues) * 100) if queues else 0,
            'messages_in_dead_letter_queues': sum([q.get('approximate_number_of_messages', 0) for q in dlq_queues]),
            'max_receive_count_statistics': {
                'min_max_receive_count': min(max_receive_counts) if max_receive_counts else 0,
                'max_max_receive_count': max(max_receive_counts) if max_receive_counts else 0,
                'avg_max_receive_count': sum(max_receive_counts) / len(max_receive_counts) if max_receive_counts else 0,
                'unique_max_receive_counts': list(set(max_receive_counts)) if max_receive_counts else []
            },
            'problematic_dlqs': [
                {
                    'queue_name': q['queue_name'],
                    'messages_in_dlq': q.get('approximate_number_of_messages', 0),
                    'region': q['region']
                }
                for q in dlq_queues 
                if q.get('approximate_number_of_messages', 0) > 0
            ]
        }


def main():
    """Main function for CLI usage."""
    import argparse
    
    parser = argparse.ArgumentParser(description='Monitor AWS SQS queues')
    parser.add_argument('--regions', nargs='+', help='AWS regions to monitor')
    parser.add_argument('--queues', nargs='+', help='Specific queue names to monitor')
    parser.add_argument('--prefix', help='Queue name prefix filter')
    parser.add_argument('--profile', help='AWS profile to use')
    parser.add_argument('--no-metrics', action='store_true', help='Skip CloudWatch metrics')
    parser.add_argument('--no-dlq-analysis', action='store_true', help='Skip dead letter queue analysis')
    parser.add_argument('--metrics-days', type=int, default=7, help='Days of metrics to retrieve')
    parser.add_argument('--max-queues', type=int, default=1000, help='Maximum queues per region')
    
    args = parser.parse_args()
    
    monitor = SQSMonitor(regions=args.regions, profile=args.profile)
    monitor.run(
        queue_names=args.queues,
        queue_name_prefix=args.prefix,
        include_metrics=not args.no_metrics,
        include_dlq_analysis=not args.no_dlq_analysis,
        metrics_days=args.metrics_days,
        max_queues_per_region=args.max_queues
    )


if __name__ == "__main__":
    main()
