#!/usr/bin/env python3
"""
Aurora SQL Monitor - Comprehensive monitoring for Aurora MySQL/PostgreSQL clusters.

This monitor provides:
- List all Aurora clusters across regions
- Get cluster details: instance classes, storage, IOPS
- Extract engine versions, backup configurations
- Monitor cluster and instance metrics
- Check cluster endpoints and security groups
- Include cluster and instance tags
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


class AuroraSQLMonitor(BaseMonitor):
    """
    Comprehensive Aurora SQL (MySQL/PostgreSQL) monitoring across all AWS regions.
    """
    
    def __init__(self, regions: Optional[List[str]] = None, profile: Optional[str] = None):
        """
        Initialize Aurora SQL monitor.
        
        Args:
            regions: List of AWS regions to monitor. If None, monitors all regions.
            profile: AWS profile name
        """
        super().__init__('rds', region='us-east-1', profile=profile)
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
            cluster_ids: Optional[List[str]] = None, 
            tag_filters: Optional[Dict[str, str]] = None,
            include_metrics: bool = True,
            include_instances: bool = True) -> None:
        """
        Monitor Aurora SQL clusters across all specified regions.
        
        Args:
            cluster_ids: Optional list of specific cluster IDs to monitor
            tag_filters: Optional tag filters to apply
            include_metrics: Whether to include CloudWatch metrics
            include_instances: Whether to include cluster instances details
        """
        try:
            self.logger.info("Starting comprehensive Aurora SQL monitoring across regions")
            
            all_clusters = []
            region_summaries = {}
            
            for region in self.regions:
                try:
                    self.logger.info(f"Monitoring Aurora SQL clusters in region: {region}")
                    
                    # Get clusters for this region
                    region_clusters = self._get_region_clusters(
                        region, cluster_ids, tag_filters, include_metrics, include_instances
                    )
                    
                    all_clusters.extend(region_clusters)
                    
                    # Create region summary
                    region_summaries[region] = {
                        'total_clusters': len(region_clusters),
                        'available_clusters': len([c for c in region_clusters if c['status'] == 'available']),
                        'creating_clusters': len([c for c in region_clusters if c['status'] == 'creating']),
                        'engine_types': list(set([c['engine'] for c in region_clusters])),
                        'engine_versions': list(set([c['engine_version'] for c in region_clusters])),
                        'instance_classes': list(set([i['instance_class'] for c in region_clusters for i in c.get('instances', [])]))
                    }
                    
                except Exception as e:
                    error_info = self.log_error(e, f"monitor_region_{region}")
                    region_summaries[region] = {'error': error_info}
                    continue
            
            # Create comprehensive results
            results = {
                'timestamp': format_timestamp(),
                'service': 'Aurora SQL',
                'monitoring_scope': {
                    'regions_monitored': self.regions,
                    'cluster_filters': {
                        'specific_clusters': cluster_ids,
                        'tag_filters': tag_filters
                    },
                    'include_metrics': include_metrics,
                    'include_instances': include_instances
                },
                'summary': {
                    'total_clusters': len(all_clusters),
                    'total_regions': len(self.regions),
                    'available_clusters': len([c for c in all_clusters if c['status'] == 'available']),
                    'all_engines': list(set([c['engine'] for c in all_clusters])),
                    'all_engine_versions': list(set([c['engine_version'] for c in all_clusters])),
                    'regions_with_clusters': [r for r in region_summaries.keys() 
                                            if 'error' not in region_summaries[r] and region_summaries[r]['total_clusters'] > 0]
                },
                'region_summaries': region_summaries,
                'clusters': all_clusters
            }
            
            # Output results
            self.output_result(results)
            
            self.logger.info(f"Successfully monitored {len(all_clusters)} Aurora SQL clusters across {len(self.regions)} regions")
            
        except Exception as e:
            error_info = self.log_error(e, operation="monitor_aurora_sql_comprehensive")
            self.output_result({'error': error_info})
    
    def _get_region_clusters(self, 
                            region: str, 
                            cluster_ids: Optional[List[str]] = None,
                            tag_filters: Optional[Dict[str, str]] = None,
                            include_metrics: bool = True,
                            include_instances: bool = True) -> List[Dict[str, Any]]:
        """
        Get Aurora SQL clusters for a specific region.
        
        Args:
            region: AWS region name
            cluster_ids: Optional list of cluster IDs
            tag_filters: Optional tag filters
            include_metrics: Whether to include CloudWatch metrics
            include_instances: Whether to include cluster instances details
            
        Returns:
            List of cluster information dictionaries
        """
        try:
            # Create region-specific RDS client
            regional_client = self.session.client('rds', region_name=region)
            
            # Get Aurora clusters only
            response = regional_client.describe_db_clusters()
            
            clusters = []
            for cluster_data in response['DBClusters']:
                # Filter Aurora SQL clusters (MySQL, PostgreSQL)
                engine = cluster_data.get('Engine', '')
                if engine not in ['aurora-mysql', 'aurora-postgresql']:
                    continue
                
                # Filter by cluster IDs if specified
                if cluster_ids and cluster_data['DBClusterIdentifier'] not in cluster_ids:
                    continue
                
                cluster_info = self._extract_cluster_details(cluster_data, region)
                
                # Add cluster instances information if requested
                if include_instances:
                    cluster_info['instances'] = self._get_cluster_instances(
                        cluster_data, regional_client
                    )
                
                # Add CloudWatch metrics if requested
                if include_metrics:
                    cluster_info['metrics'] = self._get_cluster_metrics(
                        cluster_data['DBClusterIdentifier'], region
                    )
                
                clusters.append(cluster_info)
            
            # Apply tag filters if specified
            if tag_filters:
                clusters = self._filter_clusters_by_tags(clusters, tag_filters, regional_client)
            
            return clusters
            
        except Exception as e:
            raise Exception(f"Failed to get Aurora SQL clusters in region {region}: {str(e)}")
    
    def _extract_cluster_details(self, cluster: Dict[str, Any], region: str) -> Dict[str, Any]:
        """
        Extract detailed information from an Aurora cluster.
        
        Args:
            cluster: Aurora cluster data from AWS API
            region: AWS region name
            
        Returns:
            Comprehensive cluster information dictionary
        """
        # Basic cluster information
        cluster_info = {
            'cluster_id': cluster.get('DBClusterIdentifier'),
            'cluster_arn': cluster.get('DBClusterArn'),
            'region': region,
            'engine': cluster.get('Engine'),
            'engine_version': cluster.get('EngineVersion'),
            'status': cluster.get('Status'),
            'database_name': cluster.get('DatabaseName'),
            'port': cluster.get('Port'),
            'master_username': cluster.get('MasterUsername'),
            'creation_time': format_timestamp(cluster.get('ClusterCreateTime'))
        }
        
        # Storage configuration
        cluster_info['storage'] = {
            'allocated_storage': cluster.get('AllocatedStorage', 0),
            'storage_type': cluster.get('StorageType'),
            'storage_encrypted': cluster.get('StorageEncrypted', False),
            'kms_key_id': cluster.get('KmsKeyId'),
            'iops': cluster.get('Iops'),
            'backup_retention_period': cluster.get('BackupRetentionPeriod'),
            'preferred_backup_window': cluster.get('PreferredBackupWindow'),
            'preferred_maintenance_window': cluster.get('PreferredMaintenanceWindow')
        }
        
        # Network configuration
        cluster_info['network'] = {
            'vpc_security_groups': [
                {
                    'group_id': sg.get('VpcSecurityGroupId'),
                    'status': sg.get('Status')
                } for sg in cluster.get('VpcSecurityGroups', [])
            ],
            'db_subnet_group': cluster.get('DBSubnetGroup'),
            'availability_zones': cluster.get('AvailabilityZones', []),
            'endpoint': cluster.get('Endpoint'),
            'reader_endpoint': cluster.get('ReaderEndpoint'),
            'port': cluster.get('Port'),
            'publicly_accessible': cluster.get('PubliclyAccessible', False)
        }
        
        # Performance and scaling configuration
        cluster_info['performance'] = {
            'engine_mode': cluster.get('EngineMode'),
            'scaling_configuration': cluster.get('ScalingConfiguration'),
            'serverless_v2_scaling_configuration': cluster.get('ServerlessV2ScalingConfiguration'),
            'performance_insights_enabled': cluster.get('PerformanceInsightsEnabled', False),
            'performance_insights_kms_key_id': cluster.get('PerformanceInsightsKMSKeyId'),
            'performance_insights_retention_period': cluster.get('PerformanceInsightsRetentionPeriod')
        }
        
        # Backup and maintenance
        cluster_info['backup'] = {
            'backup_retention_period': cluster.get('BackupRetentionPeriod'),
            'preferred_backup_window': cluster.get('PreferredBackupWindow'),
            'preferred_maintenance_window': cluster.get('PreferredMaintenanceWindow'),
            'latest_restorable_time': format_timestamp(cluster.get('LatestRestorableTime')),
            'copy_tags_to_snapshot': cluster.get('CopyTagsToSnapshot', False),
            'backtrack_window': cluster.get('BacktrackWindow'),
            'backtrack_consumed_change_records': cluster.get('BacktrackConsumedChangeRecords')
        }
        
        # Security and monitoring
        cluster_info['security'] = {
            'storage_encrypted': cluster.get('StorageEncrypted', False),
            'kms_key_id': cluster.get('KmsKeyId'),
            'iam_database_authentication_enabled': cluster.get('IAMDatabaseAuthenticationEnabled', False),
            'deletion_protection': cluster.get('DeletionProtection', False),
            'cloudwatch_logs_configuration': cluster.get('EnabledCloudwatchLogsExports', [])
        }
        
        # Multi-AZ and cross-region
        cluster_info['availability'] = {
            'multi_az': cluster.get('MultiAZ', False),
            'cross_account_clone': cluster.get('CrossAccountClone', False),
            'global_write_forwarding_status': cluster.get('GlobalWriteForwardingStatus'),
            'global_write_forwarding_requested': cluster.get('GlobalWriteForwardingRequested', False)
        }
        
        # Associated resources
        cluster_info['associated_resources'] = {
            'read_replica_identifiers': cluster.get('ReadReplicaIdentifiers', []),
            'replication_source_identifier': cluster.get('ReplicationSourceIdentifier'),
            'custom_endpoints': cluster.get('CustomEndpoints', []),
            'hosted_zone_id': cluster.get('HostedZoneId')
        }
        
        return cluster_info
    
    def _get_cluster_instances(self, cluster: Dict[str, Any], client) -> List[Dict[str, Any]]:
        """
        Get instances belonging to an Aurora cluster.
        
        Args:
            cluster: Aurora cluster data
            client: Regional RDS client
            
        Returns:
            List of cluster instance information
        """
        try:
            instances = []
            
            # Get cluster members
            cluster_members = cluster.get('DBClusterMembers', [])
            
            if not cluster_members:
                return instances
            
            # Get detailed instance information
            for member in cluster_members:
                instance_id = member.get('DBInstanceIdentifier')
                if not instance_id:
                    continue
                
                try:
                    response = client.describe_db_instances(DBInstanceIdentifier=instance_id)
                    if response['DBInstances']:
                        instance_data = response['DBInstances'][0]
                        
                        instance_info = {
                            'instance_id': instance_data.get('DBInstanceIdentifier'),
                            'instance_class': instance_data.get('DBInstanceClass'),
                            'engine': instance_data.get('Engine'),
                            'engine_version': instance_data.get('EngineVersion'),
                            'status': instance_data.get('DBInstanceStatus'),
                            'availability_zone': instance_data.get('AvailabilityZone'),
                            'is_cluster_writer': member.get('IsClusterWriter', False),
                            'promotion_tier': member.get('PromotionTier'),
                            'creation_time': format_timestamp(instance_data.get('InstanceCreateTime')),
                            
                            # Performance specifications
                            'specifications': {
                                'allocated_storage': instance_data.get('AllocatedStorage', 0),
                                'storage_type': instance_data.get('StorageType'),
                                'storage_encrypted': instance_data.get('StorageEncrypted', False),
                                'iops': instance_data.get('Iops'),
                                'storage_throughput': instance_data.get('StorageThroughput'),
                                'performance_insights_enabled': instance_data.get('PerformanceInsightsEnabled', False)
                            },
                            
                            # Network configuration
                            'network': {
                                'endpoint': safe_get(instance_data, 'Endpoint.Address'),
                                'port': safe_get(instance_data, 'Endpoint.Port'),
                                'publicly_accessible': instance_data.get('PubliclyAccessible', False),
                                'vpc_security_groups': [
                                    {
                                        'group_id': sg.get('VpcSecurityGroupId'),
                                        'status': sg.get('Status')
                                    } for sg in instance_data.get('VpcSecurityGroups', [])
                                ]
                            },
                            
                            # Maintenance and backup
                            'maintenance': {
                                'preferred_backup_window': instance_data.get('PreferredBackupWindow'),
                                'preferred_maintenance_window': instance_data.get('PreferredMaintenanceWindow'),
                                'latest_restorable_time': format_timestamp(instance_data.get('LatestRestorableTime')),
                                'auto_minor_version_upgrade': instance_data.get('AutoMinorVersionUpgrade', False)
                            }
                        }
                        
                        instances.append(instance_info)
                
                except Exception as e:
                    self.logger.warning(f"Failed to get details for instance {instance_id}: {str(e)}")
                    instances.append({
                        'instance_id': instance_id,
                        'error': f'Failed to retrieve details: {str(e)}'
                    })
            
            return instances
            
        except Exception as e:
            self.logger.warning(f"Failed to get cluster instances: {str(e)}")
            return [{'error': f'Failed to retrieve instances: {str(e)}'}]
    
    def _get_cluster_metrics(self, cluster_id: str, region: str) -> Dict[str, Any]:
        """
        Get CloudWatch metrics for an Aurora cluster.
        
        Args:
            cluster_id: Aurora cluster identifier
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
                    Namespace='AWS/RDS',
                    MetricName='CPUUtilization',
                    Dimensions=[{'Name': 'DBClusterIdentifier', 'Value': cluster_id}],
                    StartTime=start_time,
                    EndTime=end_time,
                    Period=300,
                    Statistics=['Average', 'Maximum']
                )
                
                cpu_data = cpu_response.get('Datapoints', [])
                if cpu_data:
                    sorted_cpu = sorted(cpu_data, key=lambda x: x['Timestamp'])
                    metrics['cpu_utilization'] = {
                        'latest_average': round(sorted_cpu[-1]['Average'], 2) if sorted_cpu else 0,
                        'latest_maximum': round(sorted_cpu[-1]['Maximum'], 2) if sorted_cpu else 0,
                        'hour_average': round(sum(d['Average'] for d in sorted_cpu) / len(sorted_cpu), 2) if sorted_cpu else 0,
                        'hour_maximum': round(max(d['Maximum'] for d in sorted_cpu), 2) if sorted_cpu else 0
                    }
            except Exception as e:
                metrics['cpu_utilization'] = {'error': str(e)}
            
            # Database connections
            try:
                conn_response = cloudwatch.get_metric_statistics(
                    Namespace='AWS/RDS',
                    MetricName='DatabaseConnections',
                    Dimensions=[{'Name': 'DBClusterIdentifier', 'Value': cluster_id}],
                    StartTime=start_time,
                    EndTime=end_time,
                    Period=300,
                    Statistics=['Average', 'Maximum']
                )
                
                conn_data = conn_response.get('Datapoints', [])
                if conn_data:
                    sorted_conn = sorted(conn_data, key=lambda x: x['Timestamp'])
                    metrics['database_connections'] = {
                        'latest_average': round(sorted_conn[-1]['Average'], 2) if sorted_conn else 0,
                        'latest_maximum': round(sorted_conn[-1]['Maximum'], 2) if sorted_conn else 0,
                        'hour_average': round(sum(d['Average'] for d in sorted_conn) / len(sorted_conn), 2) if sorted_conn else 0,
                        'hour_maximum': round(max(d['Maximum'] for d in sorted_conn), 2) if sorted_conn else 0
                    }
            except Exception as e:
                metrics['database_connections'] = {'error': str(e)}
            
            # Read/Write IOPS
            try:
                read_iops_response = cloudwatch.get_metric_statistics(
                    Namespace='AWS/RDS',
                    MetricName='ReadIOPS',
                    Dimensions=[{'Name': 'DBClusterIdentifier', 'Value': cluster_id}],
                    StartTime=start_time,
                    EndTime=end_time,
                    Period=300,
                    Statistics=['Average']
                )
                
                write_iops_response = cloudwatch.get_metric_statistics(
                    Namespace='AWS/RDS',
                    MetricName='WriteIOPS',
                    Dimensions=[{'Name': 'DBClusterIdentifier', 'Value': cluster_id}],
                    StartTime=start_time,
                    EndTime=end_time,
                    Period=300,
                    Statistics=['Average']
                )
                
                read_iops_data = read_iops_response.get('Datapoints', [])
                write_iops_data = write_iops_response.get('Datapoints', [])
                
                metrics['iops'] = {
                    'read_iops_average': round(sum(d['Average'] for d in read_iops_data) / len(read_iops_data), 2) if read_iops_data else 0,
                    'write_iops_average': round(sum(d['Average'] for d in write_iops_data) / len(write_iops_data), 2) if write_iops_data else 0
                }
            except Exception as e:
                metrics['iops'] = {'error': str(e)}
            
            # Aurora-specific metrics
            try:
                # Aurora Replica Lag
                replica_lag_response = cloudwatch.get_metric_statistics(
                    Namespace='AWS/RDS',
                    MetricName='AuroraReplicaLag',
                    Dimensions=[{'Name': 'DBClusterIdentifier', 'Value': cluster_id}],
                    StartTime=start_time,
                    EndTime=end_time,
                    Period=300,
                    Statistics=['Average', 'Maximum']
                )
                
                replica_lag_data = replica_lag_response.get('Datapoints', [])
                if replica_lag_data:
                    metrics['aurora_replica_lag'] = {
                        'average_ms': round(sum(d['Average'] for d in replica_lag_data) / len(replica_lag_data), 2) if replica_lag_data else 0,
                        'maximum_ms': round(max(d['Maximum'] for d in replica_lag_data), 2) if replica_lag_data else 0
                    }
                
                # Aurora Volume Read IOPS
                volume_read_response = cloudwatch.get_metric_statistics(
                    Namespace='AWS/RDS',
                    MetricName='VolumeReadIOPs',
                    Dimensions=[{'Name': 'DBClusterIdentifier', 'Value': cluster_id}],
                    StartTime=start_time,
                    EndTime=end_time,
                    Period=300,
                    Statistics=['Average']
                )
                
                volume_read_data = volume_read_response.get('Datapoints', [])
                if volume_read_data:
                    metrics['aurora_volume_read_iops'] = {
                        'average': round(sum(d['Average'] for d in volume_read_data) / len(volume_read_data), 2)
                    }
                
            except Exception as e:
                metrics['aurora_specific'] = {'error': str(e)}
            
            metrics['metrics_period'] = {
                'start_time': format_timestamp(start_time),
                'end_time': format_timestamp(end_time),
                'duration_hours': 1
            }
            
            return metrics
            
        except Exception as e:
            self.logger.warning(f"Failed to get metrics for cluster {cluster_id}: {str(e)}")
            return {'error': f'Failed to retrieve metrics: {str(e)}'}
    
    def _filter_clusters_by_tags(self, clusters: List[Dict[str, Any]], tag_filters: Dict[str, str], client) -> List[Dict[str, Any]]:
        """
        Filter clusters by tags.
        
        Args:
            clusters: List of cluster information dictionaries
            tag_filters: Tag key-value pairs to filter by
            client: Regional RDS client
            
        Returns:
            Filtered list of clusters
        """
        if not tag_filters:
            return clusters
        
        filtered_clusters = []
        
        for cluster in clusters:
            try:
                # Get tags for the cluster
                response = client.list_tags_for_resource(ResourceName=cluster['cluster_arn'])
                tags = {tag['Key']: tag['Value'] for tag in response.get('TagList', [])}
                
                # Check if all tag filters match
                matches = all(
                    tags.get(key) == value 
                    for key, value in tag_filters.items()
                )
                
                if matches:
                    cluster['tags'] = tags
                    filtered_clusters.append(cluster)
                    
            except Exception as e:
                self.logger.warning(f"Failed to get tags for cluster {cluster['cluster_id']}: {str(e)}")
                # Include cluster anyway but note the error
                cluster['tags'] = {'error': f'Failed to retrieve tags: {str(e)}'}
                filtered_clusters.append(cluster)
        
        return filtered_clusters


def main():
    """
    Example usage of the Aurora SQL monitor.
    """
    import argparse
    
    parser = argparse.ArgumentParser(description='Aurora SQL Cluster Monitor')
    parser.add_argument('--regions', nargs='+', help='AWS regions to monitor')
    parser.add_argument('--cluster-ids', nargs='+', help='Specific cluster IDs to monitor')
    parser.add_argument('--tag-key', help='Tag key for filtering')
    parser.add_argument('--tag-value', help='Tag value for filtering')
    parser.add_argument('--profile', help='AWS profile to use')
    parser.add_argument('--no-metrics', action='store_true', help='Skip CloudWatch metrics')
    parser.add_argument('--no-instances', action='store_true', help='Skip cluster instances details')
    
    args = parser.parse_args()
    
    # Prepare tag filters
    tag_filters = None
    if args.tag_key and args.tag_value:
        tag_filters = {args.tag_key: args.tag_value}
    
    # Initialize and run monitor
    monitor = AuroraSQLMonitor(regions=args.regions, profile=args.profile)
    
    monitor.run(
        cluster_ids=args.cluster_ids,
        tag_filters=tag_filters,
        include_metrics=not args.no_metrics,
        include_instances=not args.no_instances
    )


if __name__ == "__main__":
    main()
