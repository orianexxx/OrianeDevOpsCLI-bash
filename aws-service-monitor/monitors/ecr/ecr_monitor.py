#!/usr/bin/env python3
"""
ECR Monitor - Comprehensive monitoring for Amazon ECR repositories and container images.

This monitor provides:
- List all ECR repositories across regions
- Monitor image sizes, tags, and vulnerability scanning
- Extract storage utilization and repository configurations
- Check image lifecycle policies and repository policies
- Monitor image push/pull activity through CloudWatch metrics
- Include detailed image manifest and configuration data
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


class ECRMonitor(BaseMonitor):
    """
    Comprehensive ECR monitoring across all AWS regions.
    """
    
    def __init__(self, regions: Optional[List[str]] = None, profile: Optional[str] = None):
        """
        Initialize ECR monitor.
        
        Args:
            regions: List of AWS regions to monitor. If None, monitors all regions.
            profile: AWS profile name
        """
        super().__init__('ecr', region='us-east-1', profile=profile)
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
            repository_names: Optional[List[str]] = None,
            include_images: bool = True,
            include_vulnerabilities: bool = True,
            include_metrics: bool = True) -> None:
        """
        Monitor ECR repositories across all specified regions.
        
        Args:
            repository_names: Optional list of specific repository names to monitor
            include_images: Whether to include detailed image information
            include_vulnerabilities: Whether to include vulnerability scan results
            include_metrics: Whether to include CloudWatch metrics
        """
        try:
            self.logger.info("Starting comprehensive ECR monitoring across regions")
            
            all_repositories = []
            region_summaries = {}
            
            for region in self.regions:
                try:
                    self.logger.info(f"Monitoring ECR repositories in region: {region}")
                    
                    # Get ECR data for this region
                    region_data = self._get_region_ecr_data(
                        region, repository_names, include_images, include_vulnerabilities, include_metrics
                    )
                    
                    all_repositories.extend(region_data['repositories'])
                    
                    # Create region summary
                    total_images = sum(repo.get('image_count', 0) for repo in region_data['repositories'])
                    total_size_bytes = sum(repo.get('repository_size_bytes', 0) for repo in region_data['repositories'])
                    
                    region_summaries[region] = {
                        'repositories_count': len(region_data['repositories']),
                        'total_images': total_images,
                        'total_size_bytes': total_size_bytes,
                        'total_size_human': bytes_to_human_readable(total_size_bytes),
                        'repositories_with_policies': len([r for r in region_data['repositories'] if r.get('repository_policy')]),
                        'repositories_with_lifecycle_policies': len([r for r in region_data['repositories'] if r.get('lifecycle_policy')])
                    }
                    
                except Exception as e:
                    error_info = self.log_error(e, f"monitor_region_{region}")
                    region_summaries[region] = {'error': error_info}
                    continue
            
            # Create comprehensive results
            total_images = sum(repo.get('image_count', 0) for repo in all_repositories)
            total_size_bytes = sum(repo.get('repository_size_bytes', 0) for repo in all_repositories)
            
            results = {
                'timestamp': format_timestamp(),
                'service': 'ECR',
                'monitoring_scope': {
                    'regions_monitored': self.regions,
                    'repository_filters': repository_names,
                    'include_images': include_images,
                    'include_vulnerabilities': include_vulnerabilities,
                    'include_metrics': include_metrics
                },
                'summary': {
                    'total_repositories': len(all_repositories),
                    'total_images': total_images,
                    'total_size_bytes': total_size_bytes,
                    'total_size_human': bytes_to_human_readable(total_size_bytes),
                    'total_regions': len(self.regions),
                    'regions_with_repositories': [r for r in region_summaries.keys() 
                                                if 'error' not in region_summaries[r] and region_summaries[r]['repositories_count'] > 0]
                },
                'region_summaries': region_summaries,
                'repositories': all_repositories
            }
            
            # Output results
            self.output_result(results)
            
            self.logger.info(f"Successfully monitored {len(all_repositories)} ECR repositories across {len(self.regions)} regions")
            
        except Exception as e:
            error_info = self.log_error(e, operation="monitor_ecr_comprehensive")
            self.output_result({'error': error_info})
    
    def _get_region_ecr_data(self, 
                             region: str, 
                             repository_names: Optional[List[str]] = None,
                             include_images: bool = True,
                             include_vulnerabilities: bool = True,
                             include_metrics: bool = True) -> Dict[str, Any]:
        """
        Get ECR data for a specific region.
        
        Args:
            region: AWS region name
            repository_names: Optional list of repository names
            include_images: Whether to include detailed image information
            include_vulnerabilities: Whether to include vulnerability scan results
            include_metrics: Whether to include CloudWatch metrics
            
        Returns:
            Dictionary containing ECR data for the region
        """
        try:
            # Create region-specific ECR client
            regional_client = self.session.client('ecr', region_name=region)
            
            # Get repositories
            repositories_data = self._get_repositories(
                regional_client, repository_names, region, 
                include_images, include_vulnerabilities, include_metrics
            )
            
            return {'repositories': repositories_data}
            
        except Exception as e:
            raise Exception(f"Failed to get ECR data in region {region}: {str(e)}")
    
    def _get_repositories(self, client, repository_names: Optional[List[str]], region: str,
                         include_images: bool, include_vulnerabilities: bool, 
                         include_metrics: bool) -> List[Dict[str, Any]]:
        """
        Get ECR repositories information.
        """
        try:
            # Describe repositories
            if repository_names:
                response = client.describe_repositories(repositoryNames=repository_names)
            else:
                response = client.describe_repositories()
            
            repositories = []
            for repo in response['repositories']:
                repo_info = {
                    'repository_name': repo['repositoryName'],
                    'repository_arn': repo['repositoryArn'],
                    'repository_uri': repo['repositoryUri'],
                    'registry_id': repo['registryId'],
                    'region': region,
                    'created_at': format_timestamp(repo['createdAt']),
                    'image_tag_mutability': repo.get('imageTageTagMutability', 'MUTABLE'),
                    'image_scanning_configuration': repo.get('imageScanningConfiguration', {}),
                    'encryption_configuration': repo.get('encryptionConfiguration', {})
                }
                
                # Get repository size and image count
                try:
                    repo_stats = self._get_repository_statistics(client, repo['repositoryName'])
                    repo_info.update(repo_stats)
                except Exception as e:
                    self.logger.warning(f"Failed to get repository stats for {repo['repositoryName']}: {str(e)}")
                    repo_info['repository_size_bytes'] = 0
                    repo_info['image_count'] = 0
                
                # Get repository policy
                try:
                    policy_response = client.get_repository_policy(repositoryName=repo['repositoryName'])
                    repo_info['repository_policy'] = {
                        'policy_text': policy_response['policyText'],
                        'registry_id': policy_response['registryId']
                    }
                except ClientError as e:
                    if e.response['Error']['Code'] != 'RepositoryPolicyNotFoundException':
                        self.logger.warning(f"Failed to get repository policy for {repo['repositoryName']}: {str(e)}")
                    repo_info['repository_policy'] = None
                
                # Get lifecycle policy
                try:
                    lifecycle_response = client.get_lifecycle_policy(repositoryName=repo['repositoryName'])
                    repo_info['lifecycle_policy'] = {
                        'policy_text': lifecycle_response['lifecyclePolicyText'],
                        'registry_id': lifecycle_response['registryId'],
                        'last_evaluated_at': format_timestamp(lifecycle_response.get('lastEvaluatedAt'))
                    }
                except ClientError as e:
                    if e.response['Error']['Code'] != 'LifecyclePolicyNotFoundException':
                        self.logger.warning(f"Failed to get lifecycle policy for {repo['repositoryName']}: {str(e)}")
                    repo_info['lifecycle_policy'] = None
                
                # Get images if requested
                if include_images:
                    images = self._get_repository_images(
                        client, repo['repositoryName'], include_vulnerabilities
                    )
                    repo_info['images'] = images
                
                # Get CloudWatch metrics if requested
                if include_metrics:
                    metrics = self._get_repository_metrics(repo['repositoryName'], region)
                    repo_info['metrics'] = metrics
                
                repositories.append(repo_info)
            
            return repositories
            
        except Exception as e:
            self.logger.error(f"Failed to get repositories in region {region}: {str(e)}")
            return []
    
    def _get_repository_statistics(self, client, repository_name: str) -> Dict[str, Any]:
        """
        Get repository statistics including size and image count.
        """
        try:
            # List images to get count and calculate total size
            response = client.list_images(repositoryName=repository_name)
            images = response['imageIds']
            
            # Get image details to calculate total size
            total_size = 0
            if images:
                # Get first batch of images (ECR API limits)
                batch_size = min(len(images), 100)  # ECR API limit
                image_batch = images[:batch_size]
                
                try:
                    details_response = client.describe_images(
                        repositoryName=repository_name,
                        imageIds=image_batch
                    )
                    
                    for image_detail in details_response['imageDetails']:
                        total_size += image_detail.get('imageSizeInBytes', 0)
                    
                    # If there are more images than we sampled, estimate total size
                    if len(images) > batch_size:
                        avg_size = total_size / batch_size if batch_size > 0 else 0
                        total_size = avg_size * len(images)
                        
                except Exception as e:
                    self.logger.warning(f"Failed to get image details for size calculation: {str(e)}")
                    total_size = 0
            
            return {
                'image_count': len(images),
                'repository_size_bytes': int(total_size),
                'repository_size_human': bytes_to_human_readable(int(total_size))
            }
            
        except Exception as e:
            self.logger.warning(f"Failed to get repository statistics for {repository_name}: {str(e)}")
            return {
                'image_count': 0,
                'repository_size_bytes': 0,
                'repository_size_human': '0 B'
            }
    
    def _get_repository_images(self, client, repository_name: str, 
                              include_vulnerabilities: bool) -> List[Dict[str, Any]]:
        """
        Get detailed information about images in a repository.
        """
        try:
            # List images
            response = client.list_images(repositoryName=repository_name)
            image_ids = response['imageIds']
            
            if not image_ids:
                return []
            
            # Limit to avoid API limits - get first 50 images
            limited_image_ids = image_ids[:50]
            
            # Describe images
            describe_response = client.describe_images(
                repositoryName=repository_name,
                imageIds=limited_image_ids
            )
            
            images = []
            for image in describe_response['imageDetails']:
                image_info = {
                    'image_digest': image.get('imageDigest'),
                    'image_tags': image.get('imageTags', []),
                    'image_size_bytes': image.get('imageSizeInBytes', 0),
                    'image_size_human': bytes_to_human_readable(image.get('imageSizeInBytes', 0)),
                    'image_pushed_at': format_timestamp(image.get('imagePushedAt')),
                    'image_manifest_media_type': image.get('imageManifestMediaType'),
                    'artifact_media_type': image.get('artifactMediaType'),
                    'registry_id': image.get('registryId')
                }
                
                # Add vulnerability scan results if requested
                if include_vulnerabilities:
                    vuln_results = self._get_image_vulnerabilities(
                        client, repository_name, image.get('imageDigest')
                    )
                    image_info['vulnerability_scan'] = vuln_results
                
                images.append(image_info)
            
            return images
            
        except Exception as e:
            self.logger.error(f"Failed to get images for repository {repository_name}: {str(e)}")
            return []
    
    def _get_image_vulnerabilities(self, client, repository_name: str, 
                                  image_digest: str) -> Dict[str, Any]:
        """
        Get vulnerability scan results for an image.
        """
        try:
            response = client.describe_image_scan_findings(
                repositoryName=repository_name,
                imageId={'imageDigest': image_digest}
            )
            
            scan_status = response.get('imageScanStatus', {})
            findings = response.get('imageScanFindings', {})
            
            # Count findings by severity
            severity_counts = {}
            total_findings = 0
            
            for finding in findings.get('findings', []):
                severity = finding.get('severity', 'UNDEFINED')
                severity_counts[severity] = severity_counts.get(severity, 0) + 1
                total_findings += 1
            
            return {
                'scan_status': scan_status.get('status'),
                'scan_completed_at': format_timestamp(scan_status.get('completedAt')),
                'findings_count': findings.get('findingCounts', {}),
                'total_findings': total_findings,
                'severity_distribution': severity_counts,
                'enhanced_findings': len(findings.get('enhancedFindings', [])),
                'scan_on_push_enabled': scan_status.get('scanOnPush', False)
            }
            
        except ClientError as e:
            if e.response['Error']['Code'] == 'ScanNotFoundException':
                return {'scan_status': 'NOT_SCANNED', 'error': 'No scan found for image'}
            else:
                self.logger.warning(f"Failed to get vulnerability scan for image: {str(e)}")
                return {'scan_status': 'ERROR', 'error': str(e)}
        except Exception as e:
            self.logger.warning(f"Failed to get vulnerability scan for image: {str(e)}")
            return {'scan_status': 'ERROR', 'error': str(e)}
    
    def _get_repository_metrics(self, repository_name: str, region: str) -> Dict[str, Any]:
        """
        Get CloudWatch metrics for an ECR repository.
        """
        if region not in self.cloudwatch_clients:
            return {'error': 'CloudWatch client not available for region'}
        
        try:
            cloudwatch = self.cloudwatch_clients[region]
            
            # Define time range (last 7 days for repository metrics)
            end_time = datetime.now(timezone.utc)
            start_time = end_time - timedelta(days=7)
            
            metrics = {}
            
            # Repository Size
            try:
                size_response = cloudwatch.get_metric_statistics(
                    Namespace='AWS/ECR',
                    MetricName='RepositorySizeInBytes',
                    Dimensions=[
                        {'Name': 'RepositoryName', 'Value': repository_name}
                    ],
                    StartTime=start_time,
                    EndTime=end_time,
                    Period=86400,  # Daily
                    Statistics=['Average']
                )
                
                size_data = size_response.get('Datapoints', [])
                if size_data:
                    latest_size = sorted(size_data, key=lambda x: x['Timestamp'])[-1]['Average']
                    metrics['repository_size'] = {
                        'latest_size_bytes': int(latest_size),
                        'latest_size_human': bytes_to_human_readable(int(latest_size)),
                        'datapoints_count': len(size_data)
                    }
            except Exception as e:
                metrics['repository_size'] = {'error': str(e)}
            
            # Image Count (if available)
            try:
                count_response = cloudwatch.get_metric_statistics(
                    Namespace='AWS/ECR',
                    MetricName='ImageCount',
                    Dimensions=[
                        {'Name': 'RepositoryName', 'Value': repository_name}
                    ],
                    StartTime=start_time,
                    EndTime=end_time,
                    Period=86400,  # Daily
                    Statistics=['Average']
                )
                
                count_data = count_response.get('Datapoints', [])
                if count_data:
                    latest_count = sorted(count_data, key=lambda x: x['Timestamp'])[-1]['Average']
                    metrics['image_count'] = {
                        'latest_count': int(latest_count),
                        'datapoints_count': len(count_data)
                    }
            except Exception as e:
                metrics['image_count'] = {'error': str(e)}
            
            metrics['metrics_period'] = {
                'start_time': format_timestamp(start_time),
                'end_time': format_timestamp(end_time),
                'duration_days': 7
            }
            
            return metrics
            
        except Exception as e:
            self.logger.warning(f"Failed to get metrics for repository {repository_name}: {str(e)}")
            return {'error': f'Failed to retrieve metrics: {str(e)}'}


def main():
    """
    Example usage of the ECR monitor.
    """
    import argparse
    
    parser = argparse.ArgumentParser(description='ECR Repository Monitor')
    parser.add_argument('--regions', nargs='+', help='AWS regions to monitor')
    parser.add_argument('--repositories', nargs='+', help='Specific repository names to monitor')
    parser.add_argument('--profile', help='AWS profile to use')
    parser.add_argument('--no-images', action='store_true', help='Skip detailed image information')
    parser.add_argument('--no-vulnerabilities', action='store_true', help='Skip vulnerability scan results')
    parser.add_argument('--no-metrics', action='store_true', help='Skip CloudWatch metrics')
    
    args = parser.parse_args()
    
    # Initialize and run monitor
    monitor = ECRMonitor(regions=args.regions, profile=args.profile)
    
    monitor.run(
        repository_names=args.repositories,
        include_images=not args.no_images,
        include_vulnerabilities=not args.no_vulnerabilities,
        include_metrics=not args.no_metrics
    )


if __name__ == "__main__":
    main()
