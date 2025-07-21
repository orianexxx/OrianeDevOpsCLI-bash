#!/usr/bin/env python3
"""
Amplify Monitor - Comprehensive monitoring for AWS Amplify apps and branches.

This monitor provides:
- List all Amplify apps
- Monitor app branches and their status
- Check build and deployment information
- Include custom domains and SSL certificates
- Monitor backend environments
"""

import sys
import os
from pathlib import Path
from typing import List, Dict, Any, Optional
from datetime import datetime, timezone
import boto3
from botocore.exceptions import ClientError

# Add parent directory to path for imports
project_root = Path(__file__).parent.parent.parent
sys.path.insert(0, str(project_root))

try:
    from base_monitor import BaseMonitor
    from utils import (
        format_timestamp,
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


class AmplifyMonitor(BaseMonitor):
    """
    Comprehensive Amplify monitoring for apps, branches, and environments.
    """
    
    def __init__(self, regions: Optional[List[str]] = None, profile: Optional[str] = None):
        """
        Initialize Amplify monitor.
        
        Args:
            regions: List of AWS regions to monitor. If None, monitors all regions.
            profile: AWS profile name
        """
        super().__init__('amplify', region='us-east-1', profile=profile)
        self.regions = regions or self._get_all_regions()
        self.regional_clients = {}
        
        # Initialize regional Amplify clients
        for region in self.regions:
            try:
                self.regional_clients[region] = self.session.client('amplify', region_name=region)
            except Exception as e:
                self.logger.warning(f"Failed to initialize Amplify client for {region}: {str(e)}")
    
    def _get_all_regions(self) -> List[str]:
        """
        Get all available AWS regions.
        
        Returns:
            List of region names
        """
        try:
            # Use EC2 client to get regions since Amplify may not be available in all regions
            ec2_client = self.session.client('ec2', region_name='us-east-1')
            response = ec2_client.describe_regions()
            regions = [region['RegionName'] for region in response['Regions']]
            self.logger.info(f"Found {len(regions)} AWS regions")
            return regions
        except Exception as e:
            self.logger.error(f"Failed to get regions: {str(e)}")
            return ['us-east-1', 'us-west-2', 'eu-west-1']  # Fallback to common regions
    
    def run(self, 
            app_ids: Optional[List[str]] = None,
            tag_filters: Optional[Dict[str, str]] = None,
            include_branches: bool = True,
            include_domains: bool = True,
            include_backend_environments: bool = True,
            include_jobs: bool = True) -> None:
        """
        Monitor Amplify apps across all specified regions.
        
        Args:
            app_ids: Optional list of specific app IDs to monitor
            tag_filters: Optional tag filters to apply
            include_branches: Whether to include branch information
            include_domains: Whether to include custom domain information
            include_backend_environments: Whether to include backend environment information
            include_jobs: Whether to include recent build job information
        """
        try:
            self.logger.info("Starting comprehensive Amplify monitoring across regions")
            
            all_apps = []
            region_summaries = {}
            
            for region in self.regions:
                try:
                    self.logger.info(f"Monitoring Amplify apps in region: {region}")
                    
                    # Get apps for this region
                    region_apps = self._get_region_apps(
                        region, app_ids, tag_filters, include_branches, include_domains,
                        include_backend_environments, include_jobs
                    )
                    
                    all_apps.extend(region_apps)
                    
                    # Create region summary
                    region_summaries[region] = {
                        'total_apps': len(region_apps),
                        'active_apps': len([a for a in region_apps if a.get('app_status') == 'AVAILABLE']),
                        'total_branches': sum(len(a.get('branches', [])) for a in region_apps),
                        'platforms': list(set([a['platform'] for a in region_apps if a.get('platform')])),
                        'repositories': list(set([a['repository'] for a in region_apps if a.get('repository')]))
                    }
                    
                except Exception as e:
                    error_info = self.log_error(e, f"monitor_region_{region}")
                    region_summaries[region] = {'error': error_info}
                    continue
            
            # Create comprehensive results
            results = {
                'timestamp': format_timestamp(),
                'service': 'Amplify',
                'monitoring_scope': {
                    'regions_monitored': self.regions,
                    'app_filters': {
                        'specific_apps': app_ids,
                        'tag_filters': tag_filters
                    },
                    'include_details': {
                        'branches': include_branches,
                        'domains': include_domains,
                        'backend_environments': include_backend_environments,
                        'jobs': include_jobs
                    }
                },
                'summary': {
                    'total_apps': len(all_apps),
                    'total_regions': len(self.regions),
                    'active_apps': len([a for a in all_apps if a.get('app_status') == 'AVAILABLE']),
                    'total_branches': sum(len(a.get('branches', [])) for a in all_apps),
                    'regions_with_apps': [r for r in region_summaries.keys() 
                                        if 'error' not in region_summaries[r] and region_summaries[r]['total_apps'] > 0]
                },
                'region_summaries': region_summaries,
                'apps': all_apps
            }
            
            # Output results
            self.output_result(results)
            
            self.logger.info(f"Successfully monitored {len(all_apps)} Amplify apps across {len(self.regions)} regions")
            
        except Exception as e:
            error_info = self.log_error(e, operation="monitor_amplify_comprehensive")
            self.output_result({'error': error_info})
    
    def _get_region_apps(self,
                        region: str,
                        app_ids: Optional[List[str]] = None,
                        tag_filters: Optional[Dict[str, str]] = None,
                        include_branches: bool = True,
                        include_domains: bool = True,
                        include_backend_environments: bool = True,
                        include_jobs: bool = True) -> List[Dict[str, Any]]:
        """
        Get Amplify apps for a specific region.
        
        Args:
            region: AWS region name
            app_ids: Optional list of app IDs
            tag_filters: Optional tag filters
            include_branches: Include branch information
            include_domains: Include custom domain information
            include_backend_environments: Include backend environment information
            include_jobs: Include recent build job information
            
        Returns:
            List of Amplify app information dictionaries
        """
        try:
            client = self.regional_clients.get(region)
            if not client:
                self.logger.warning(f"No Amplify client available for region {region}")
                return []
            
            # Get apps
            if app_ids:
                apps = []
                for app_id in app_ids:
                    try:
                        response = client.get_app(appId=app_id)
                        apps.append(response['app'])
                    except Exception as e:
                        self.logger.warning(f"Failed to get app {app_id} in region {region}: {str(e)}")
            else:
                # List all apps
                paginator = client.get_paginator('list_apps')
                page_iterator = paginator.paginate()
                
                apps = []
                for page in page_iterator:
                    apps.extend(page['apps'])
            
            amplify_apps = []
            for app in apps:
                app_info = self._extract_app_details(app, region)
                
                # Add detailed information if requested
                if include_branches:
                    app_info['branches'] = self._get_app_branches(app['appId'], client)
                
                if include_domains:
                    app_info['domains'] = self._get_app_domains(app['appId'], client)
                
                if include_backend_environments:
                    app_info['backend_environments'] = self._get_backend_environments(app['appId'], client)
                
                if include_jobs:
                    app_info['recent_jobs'] = self._get_recent_jobs(app['appId'], client)
                
                amplify_apps.append(app_info)
            
            # Apply tag filters if specified
            if tag_filters:
                amplify_apps = filter_resources_by_tags(amplify_apps, tag_filters)
            
            return amplify_apps
            
        except Exception as e:
            # Check if it's a region not supported error
            if 'is not supported' in str(e) or 'InvalidAction' in str(e):
                self.logger.warning(f"Amplify service not available in region {region}")
                return []
            raise Exception(f"Failed to get Amplify apps in region {region}: {str(e)}")
    
    def _extract_app_details(self, app: Dict[str, Any], region: str) -> Dict[str, Any]:
        """
        Extract detailed information from an Amplify app.
        
        Args:
            app: Amplify app data from AWS API
            region: AWS region name
            
        Returns:
            Comprehensive app information dictionary
        """
        # Basic app information
        app_info = {
            'app_id': app.get('appId'),
            'app_arn': app.get('appArn'),
            'name': app.get('name'),
            'description': app.get('description'),
            'region': region,
            'platform': app.get('platform'),
            'create_time': format_timestamp(app.get('createTime')),
            'update_time': format_timestamp(app.get('updateTime')),
            'iam_service_role_arn': app.get('iamServiceRoleArn'),
            'environment_variables': app.get('environmentVariables', {}),
            'default_domain': app.get('defaultDomain'),
            'enable_branch_auto_build': app.get('enableBranchAutoBuild'),
            'enable_branch_auto_deletion': app.get('enableBranchAutoDeletion'),
            'enable_basic_auth': app.get('enableBasicAuth'),
            'basic_auth_credentials': app.get('basicAuthCredentials'),
            'app_status': app.get('appStatus', 'UNKNOWN')
        }
        
        # Repository information
        app_info['repository'] = app.get('repository')
        app_info['oauth_token'] = '***' if app.get('oauthToken') else None  # Mask for security
        app_info['access_token'] = '***' if app.get('accessToken') else None  # Mask for security
        
        # Build specification
        app_info['build_spec'] = app.get('buildSpec')
        
        # Custom rules for URL redirects/rewrites
        app_info['custom_rules'] = []
        for rule in app.get('customRules', []):
            rule_info = {
                'source': rule.get('source'),
                'target': rule.get('target'),
                'status': rule.get('status'),
                'condition': rule.get('condition')
            }
            app_info['custom_rules'].append(rule_info)
        
        # Production branch information
        app_info['production_branch'] = app.get('productionBranch', {})
        
        # Auto branch creation configuration
        auto_branch_creation_config = app.get('autoBranchCreationConfig', {})
        if auto_branch_creation_config:
            app_info['auto_branch_creation_config'] = {
                'stage': auto_branch_creation_config.get('stage'),
                'framework': auto_branch_creation_config.get('framework'),
                'enable_auto_build': auto_branch_creation_config.get('enableAutoBuild'),
                'environment_variables': auto_branch_creation_config.get('environmentVariables', {}),
                'basic_auth_credentials': auto_branch_creation_config.get('basicAuthCredentials'),
                'enable_basic_auth': auto_branch_creation_config.get('enableBasicAuth'),
                'build_spec': auto_branch_creation_config.get('buildSpec'),
                'enable_pull_request_preview': auto_branch_creation_config.get('enablePullRequestPreview')
            }
        
        # Tags
        app_info['tags'] = app.get('tags', {})
        
        return app_info
    
    def _get_app_branches(self, app_id: str, client) -> List[Dict[str, Any]]:
        """
        Get branches for an Amplify app.
        
        Args:
            app_id: Amplify app ID
            client: Regional Amplify client
            
        Returns:
            List of branch information
        """
        try:
            paginator = client.get_paginator('list_branches')
            page_iterator = paginator.paginate(appId=app_id)
            
            branches = []
            for page in page_iterator:
                for branch in page['branches']:
                    branch_info = {
                        'branch_arn': branch.get('branchArn'),
                        'branch_name': branch.get('branchName'),
                        'description': branch.get('description'),
                        'stage': branch.get('stage'),
                        'display_name': branch.get('displayName'),
                        'enable_notification': branch.get('enableNotification'),
                        'create_time': format_timestamp(branch.get('createTime')),
                        'update_time': format_timestamp(branch.get('updateTime')),
                        'environment_variables': branch.get('environmentVariables', {}),
                        'enable_auto_build': branch.get('enableAutoBuild'),
                        'custom_domains': branch.get('customDomains', []),
                        'framework': branch.get('framework'),
                        'active_job_id': branch.get('activeJobId'),
                        'total_number_of_jobs': branch.get('totalNumberOfJobs'),
                        'enable_basic_auth': branch.get('enableBasicAuth'),
                        'thumbnail_url': branch.get('thumbnailUrl'),
                        'basic_auth_credentials': branch.get('basicAuthCredentials'),
                        'build_spec': branch.get('buildSpec'),
                        'ttl': branch.get('ttl'),
                        'associated_resources': branch.get('associatedResources', []),
                        'enable_pull_request_preview': branch.get('enablePullRequestPreview'),
                        'pull_request_environment_name': branch.get('pullRequestEnvironmentName'),
                        'destination_branch': branch.get('destinationBranch'),
                        'source_branch': branch.get('sourceBranch'),
                        'backend_environment_arn': branch.get('backendEnvironmentArn')
                    }
                    branches.append(branch_info)
            
            return branches
            
        except Exception as e:
            self.logger.warning(f"Failed to get branches for app {app_id}: {str(e)}")
            return [{'error': f'Failed to retrieve branches: {str(e)}'}]
    
    def _get_app_domains(self, app_id: str, client) -> List[Dict[str, Any]]:
        """
        Get custom domains for an Amplify app.
        
        Args:
            app_id: Amplify app ID
            client: Regional Amplify client
            
        Returns:
            List of domain information
        """
        try:
            paginator = client.get_paginator('list_domain_associations')
            page_iterator = paginator.paginate(appId=app_id)
            
            domains = []
            for page in page_iterator:
                for domain in page['domainAssociations']:
                    domain_info = {
                        'domain_association_arn': domain.get('domainAssociationArn'),
                        'domain_name': domain.get('domainName'),
                        'enable_auto_sub_domain': domain.get('enableAutoSubDomain'),
                        'auto_sub_domain_creation_patterns': domain.get('autoSubDomainCreationPatterns', []),
                        'auto_sub_domain_iam_role': domain.get('autoSubDomainIAMRole'),
                        'domain_status': domain.get('domainStatus'),
                        'status_reason': domain.get('statusReason'),
                        'certificate_verification_dns_record': domain.get('certificateVerificationDNSRecord'),
                        'sub_domains': []
                    }
                    
                    # Sub-domain information
                    for sub_domain in domain.get('subDomains', []):
                        sub_domain_info = {
                            'sub_domain_setting': sub_domain.get('subDomainSetting', {}),
                            'verified': sub_domain.get('verified'),
                            'dns_record': sub_domain.get('dnsRecord')
                        }
                        domain_info['sub_domains'].append(sub_domain_info)
                    
                    domains.append(domain_info)
            
            return domains
            
        except Exception as e:
            self.logger.warning(f"Failed to get domains for app {app_id}: {str(e)}")
            return [{'error': f'Failed to retrieve domains: {str(e)}'}]
    
    def _get_backend_environments(self, app_id: str, client) -> List[Dict[str, Any]]:
        """
        Get backend environments for an Amplify app.
        
        Args:
            app_id: Amplify app ID
            client: Regional Amplify client
            
        Returns:
            List of backend environment information
        """
        try:
            paginator = client.get_paginator('list_backend_environments')
            page_iterator = paginator.paginate(appId=app_id)
            
            environments = []
            for page in page_iterator:
                for env in page['backendEnvironments']:
                    env_info = {
                        'backend_environment_arn': env.get('backendEnvironmentArn'),
                        'environment_name': env.get('environmentName'),
                        'stack_name': env.get('stackName'),
                        'deployment_artifacts': env.get('deploymentArtifacts'),
                        'create_time': format_timestamp(env.get('createTime')),
                        'update_time': format_timestamp(env.get('updateTime'))
                    }
                    environments.append(env_info)
            
            return environments
            
        except Exception as e:
            self.logger.warning(f"Failed to get backend environments for app {app_id}: {str(e)}")
            return [{'error': f'Failed to retrieve backend environments: {str(e)}'}]
    
    def _get_recent_jobs(self, app_id: str, client, max_results: int = 10) -> List[Dict[str, Any]]:
        """
        Get recent build jobs for an Amplify app.
        
        Args:
            app_id: Amplify app ID
            client: Regional Amplify client
            max_results: Maximum number of jobs to retrieve
            
        Returns:
            List of recent job information
        """
        try:
            # Get branches first to get jobs for each
            branches_response = client.list_branches(appId=app_id)
            
            all_jobs = []
            for branch in branches_response['branches']:
                branch_name = branch['branchName']
                
                try:
                    paginator = client.get_paginator('list_jobs')
                    page_iterator = paginator.paginate(
                        appId=app_id,
                        branchName=branch_name,
                        PaginationConfig={'MaxItems': max_results}
                    )
                    
                    for page in page_iterator:
                        for job in page['jobSummaries']:
                            job_info = {
                                'job_arn': job.get('jobArn'),
                                'job_id': job.get('jobId'),
                                'branch_name': branch_name,
                                'commit_id': job.get('commitId'),
                                'commit_message': job.get('commitMessage'),
                                'commit_time': format_timestamp(job.get('commitTime')),
                                'start_time': format_timestamp(job.get('startTime')),
                                'status': job.get('status'),
                                'end_time': format_timestamp(job.get('endTime')),
                                'job_type': job.get('jobType')
                            }
                            all_jobs.append(job_info)
                
                except Exception as e:
                    self.logger.warning(f"Failed to get jobs for branch {branch_name} in app {app_id}: {str(e)}")
                    continue
            
            # Sort by start time (most recent first) and limit results
            all_jobs.sort(key=lambda x: x.get('start_time', ''), reverse=True)
            return all_jobs[:max_results]
            
        except Exception as e:
            self.logger.warning(f"Failed to get recent jobs for app {app_id}: {str(e)}")
            return [{'error': f'Failed to retrieve recent jobs: {str(e)}'}]
    
    def get_app_by_id(self, app_id: str, region: Optional[str] = None) -> Optional[Dict[str, Any]]:
        """
        Get a specific Amplify app by ID.
        
        Args:
            app_id: Amplify app ID
            region: Optional specific region to search in
            
        Returns:
            App information or None if not found
        """
        search_regions = [region] if region else self.regions
        
        for search_region in search_regions:
            try:
                apps = self._get_region_apps(search_region, [app_id])
                if apps:
                    return apps[0]
            except Exception:
                continue
        
        return None
    
    def get_apps_by_tag(self, tag_key: str, tag_value: str) -> List[Dict[str, Any]]:
        """
        Get Amplify apps filtered by a specific tag.
        
        Args:
            tag_key: Tag key to filter by
            tag_value: Tag value to filter by
            
        Returns:
            List of matching apps
        """
        tag_filters = {tag_key: tag_value}
        
        all_apps = []
        for region in self.regions:
            try:
                apps = self._get_region_apps(region, tag_filters=tag_filters)
                all_apps.extend(apps)
            except Exception as e:
                self.logger.warning(f"Failed to search region {region}: {str(e)}")
                continue
        
        return all_apps


def main():
    """
    Example usage of the Amplify monitor.
    """
    import argparse
    
    parser = argparse.ArgumentParser(description='Amplify App Monitor')
    parser.add_argument('--regions', nargs='+', help='AWS regions to monitor')
    parser.add_argument('--app-ids', nargs='+', help='Specific app IDs to monitor')
    parser.add_argument('--tag-key', help='Tag key for filtering')
    parser.add_argument('--tag-value', help='Tag value for filtering')
    parser.add_argument('--profile', help='AWS profile to use')
    parser.add_argument('--no-branches', action='store_true', help='Skip branch information')
    parser.add_argument('--no-domains', action='store_true', help='Skip domain information')
    parser.add_argument('--no-backend-environments', action='store_true', help='Skip backend environment information')
    parser.add_argument('--no-jobs', action='store_true', help='Skip recent job information')
    
    args = parser.parse_args()
    
    # Prepare tag filters
    tag_filters = None
    if args.tag_key and args.tag_value:
        tag_filters = {args.tag_key: args.tag_value}
    
    # Initialize and run monitor
    monitor = AmplifyMonitor(regions=args.regions, profile=args.profile)
    
    monitor.run(
        app_ids=args.app_ids,
        tag_filters=tag_filters,
        include_branches=not args.no_branches,
        include_domains=not args.no_domains,
        include_backend_environments=not args.no_backend_environments,
        include_jobs=not args.no_jobs
    )


if __name__ == "__main__":
    main()
