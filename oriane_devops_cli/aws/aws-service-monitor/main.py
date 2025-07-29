#!/usr/bin/env python3
"""
Main orchestrator for AWS Service Monitor.
Provides CLI interface to monitor AWS services, aggregates results, generates reports, and handles errors with retries.
"""

import sys
import argparse
import logging
import json
import csv
import os
from pathlib import Path
from typing import List, Dict, Any, Optional
from datetime import datetime, timezone
from concurrent.futures import ThreadPoolExecutor, as_completed
import time

# Import all service monitors
try:
    from monitors.lambda.lambda_monitor import LambdaMonitor
    from monitors.ec2.ec2_monitor import EC2Monitor
    from monitors.ecs.ecs_monitor import ECSMonitor
    from monitors.dynamodb.dynamodb_monitor import DynamoDBMonitor
    from monitors.sqs.sqs_monitor import SQSMonitor
    from monitors.vpc.vpc_monitor import VPCMonitor
    from monitors.route53.route53_monitor import Route53Monitor
    from monitors.amplify.amplify_monitor import AmplifyMonitor
    from monitors.batch.batch_monitor import BatchMonitor
    from monitors.apprunner.apprunner_monitor import AppRunnerMonitor
    from monitors.aurora_sql.aurora_sql_monitor import AuroraSQLMonitor
    from monitors.aurora_nosql.aurora_nosql_monitor import AuroraNoSQLMonitor
    from monitors.ecr.ecr_monitor import ECRMonitor
except ImportError as e:
    print(f"Warning: Some monitors could not be imported: {e}")
    # Import only the available ones
    from monitors.lambda.lambda_monitor import LambdaMonitor
    from monitors.ec2.ec2_monitor import EC2Monitor

from utils import (
    setup_logging, 
    handle_aws_error, 
    retry_aws_operation, 
    output_data, 
    format_timestamp,
    flatten_dict
)
from config import config


class AWSServiceOrchestrator:
    """
    Central orchestrator for AWS service monitoring.
    """
    
    def __init__(self, regions: Optional[List[str]] = None, profile: Optional[str] = None):
        """
        Initialize the orchestrator.
        
        Args:
            regions: List of AWS regions to monitor
            profile: AWS profile to use
        """
        self.regions = regions or [config.get('AWS_REGION')]
        self.profile = profile or config.get('AWS_PROFILE')
        self.logger = setup_logging(config.get('LOG_LEVEL'))
        
        # Available monitors mapping
        self.available_monitors = {
            'lambda': LambdaMonitor,
            'ec2': EC2Monitor,
            'ecs': ECSMonitor if 'ECSMonitor' in globals() else None,
            'dynamodb': DynamoDBMonitor if 'DynamoDBMonitor' in globals() else None,
            'sqs': SQSMonitor if 'SQSMonitor' in globals() else None,
            'vpc': VPCMonitor if 'VPCMonitor' in globals() else None,
            'route53': Route53Monitor if 'Route53Monitor' in globals() else None,
            'amplify': AmplifyMonitor if 'AmplifyMonitor' in globals() else None,
            'batch': BatchMonitor if 'BatchMonitor' in globals() else None,
            'apprunner': AppRunnerMonitor if 'AppRunnerMonitor' in globals() else None,
            'aurora_sql': AuroraSQLMonitor if 'AuroraSQLMonitor' in globals() else None,
            'aurora_nosql': AuroraNoSQLMonitor if 'AuroraNoSQLMonitor' in globals() else None,
            'ecr': ECRMonitor if 'ECRMonitor' in globals() else None,
        }
        
        # Filter out None monitors
        self.available_monitors = {k: v for k, v in self.available_monitors.items() if v is not None}
        
        self.logger.info(f"Available monitors: {list(self.available_monitors.keys())}")
    
    def run_monitor(self, service_name: str, **kwargs) -> Dict[str, Any]:
        """
        Run a specific monitor with error handling and retry logic.
        
        Args:
            service_name: Name of the service to monitor
            **kwargs: Additional arguments for the monitor
            
        Returns:
            Monitor results or error information
        """
        if service_name not in self.available_monitors:
            error_msg = f"Monitor '{service_name}' not available. Available: {list(self.available_monitors.keys())}"
            self.logger.error(error_msg)
            return {'error': error_msg, 'service': service_name, 'timestamp': format_timestamp()}
        
        monitor_class = self.available_monitors[service_name]
        
        def _run_monitor():
            try:
                self.logger.info(f"Starting {service_name} monitor...")
                monitor = monitor_class(regions=self.regions, profile=self.profile)
                
                # Capture the output instead of letting monitor output directly
                original_output_result = monitor.output_result
                results = None
                
                def capture_output(data):
                    nonlocal results
                    results = data
                
                monitor.output_result = capture_output
                monitor.run(**kwargs)
                
                if results is None:
                    # If no results captured, return success indicator
                    results = {
                        'service': service_name,
                        'timestamp': format_timestamp(),
                        'status': 'completed',
                        'message': f'{service_name} monitor completed successfully'
                    }
                
                self.logger.info(f"Successfully completed {service_name} monitor")
                return results
                
            except Exception as e:
                error_info = handle_aws_error(e, service=service_name, operation="monitor_execution")
                self.logger.error(f"{service_name} monitor failed: {error_info}")
                return error_info
        
        # Use retry mechanism with exponential backoff
        try:
            return retry_aws_operation(
                _run_monitor, 
                max_retries=config.get('MAX_RETRIES', 3)
            )
        except Exception as e:
            error_info = handle_aws_error(e, service=service_name, operation="monitor_execution_with_retry")
            self.logger.error(f"Final failure for {service_name} monitor after retries: {error_info}")
            return error_info
    
    def run_all_monitors(self, parallel: bool = True, **kwargs) -> Dict[str, Any]:
        """
        Run all available monitors and aggregate results.
        
        Args:
            parallel: Whether to run monitors in parallel
            **kwargs: Additional arguments for monitors
            
        Returns:
            Dictionary of aggregated monitor results
        """
        start_time = datetime.now(timezone.utc)
        self.logger.info(f"Starting comprehensive AWS service monitoring across {len(self.available_monitors)} services")
        
        results = {
            'orchestrator_info': {
                'timestamp': format_timestamp(start_time),
                'regions_monitored': self.regions,
                'profile_used': self.profile,
                'services_available': list(self.available_monitors.keys()),
                'parallel_execution': parallel
            },
            'service_results': {},
            'summary': {}
        }
        
        if parallel:
            # Run monitors in parallel using ThreadPoolExecutor
            with ThreadPoolExecutor(max_workers=min(len(self.available_monitors), 5)) as executor:
                future_to_service = {
                    executor.submit(self.run_monitor, service, **kwargs): service 
                    for service in self.available_monitors
                }
                
                for future in as_completed(future_to_service):
                    service = future_to_service[future]
                    try:
                        result = future.result()
                        results['service_results'][service] = result
                    except Exception as e:
                        error_info = handle_aws_error(e, service=service, operation="parallel_monitor_execution")
                        results['service_results'][service] = error_info
                        self.logger.error(f"Parallel execution failed for {service}: {error_info}")
        else:
            # Run monitors sequentially
            for service in self.available_monitors:
                results['service_results'][service] = self.run_monitor(service, **kwargs)
        
        # Generate summary
        end_time = datetime.now(timezone.utc)
        execution_time = (end_time - start_time).total_seconds()
        
        successful_services = [s for s, r in results['service_results'].items() if 'error' not in r]
        failed_services = [s for s, r in results['service_results'].items() if 'error' in r]
        
        results['summary'] = {
            'execution_completed': format_timestamp(end_time),
            'total_execution_time_seconds': execution_time,
            'total_services': len(self.available_monitors),
            'successful_services': len(successful_services),
            'failed_services': len(failed_services),
            'success_rate': len(successful_services) / len(self.available_monitors) * 100,
            'successful_service_list': successful_services,
            'failed_service_list': failed_services
        }
        
        self.logger.info(f"Completed monitoring {len(self.available_monitors)} services in {execution_time:.2f} seconds")
        self.logger.info(f"Success rate: {results['summary']['success_rate']:.1f}% ({len(successful_services)}/{len(self.available_monitors)})")
        
        return results
    
    def generate_html_report(self, data: Dict[str, Any], output_file: str = None) -> str:
        """
        Generate HTML report from monitoring data.
        
        Args:
            data: Monitoring results data
            output_file: Output file path
            
        Returns:
            HTML content string
        """
        html_content = f"""
<!DOCTYPE html>
<html>
<head>
    <title>AWS Service Monitor Report</title>
    <style>
        body {{ font-family: Arial, sans-serif; margin: 20px; }}
        .header {{ background-color: #f0f0f0; padding: 20px; border-radius: 5px; }}
        .summary {{ background-color: #e8f5e8; padding: 15px; border-radius: 5px; margin: 20px 0; }}
        .error {{ background-color: #fce8e8; padding: 15px; border-radius: 5px; margin: 10px 0; }}
        .service {{ border: 1px solid #ddd; margin: 10px 0; padding: 15px; border-radius: 5px; }}
        .success {{ border-left: 5px solid #4CAF50; }}
        .failure {{ border-left: 5px solid #f44336; }}
        pre {{ background-color: #f5f5f5; padding: 10px; border-radius: 3px; overflow-x: auto; }}
        table {{ border-collapse: collapse; width: 100%; margin-top: 10px; }}
        th, td {{ border: 1px solid #ddd; padding: 8px; text-align: left; }}
        th {{ background-color: #f2f2f2; }}
    </style>
</head>
<body>
    <div class="header">
        <h1>AWS Service Monitor Report</h1>
        <p><strong>Generated:</strong> {data.get('orchestrator_info', {}).get('timestamp', 'Unknown')}</p>
        <p><strong>Regions:</strong> {', '.join(data.get('orchestrator_info', {}).get('regions_monitored', []))}</p>
        <p><strong>Profile:</strong> {data.get('orchestrator_info', {}).get('profile_used', 'default')}</p>
    </div>
    
    <div class="summary">
        <h2>Execution Summary</h2>
        <table>
            <tr><th>Metric</th><th>Value</th></tr>
            <tr><td>Total Services</td><td>{data.get('summary', {}).get('total_services', 0)}</td></tr>
            <tr><td>Successful</td><td>{data.get('summary', {}).get('successful_services', 0)}</td></tr>
            <tr><td>Failed</td><td>{data.get('summary', {}).get('failed_services', 0)}</td></tr>
            <tr><td>Success Rate</td><td>{data.get('summary', {}).get('success_rate', 0):.1f}%</td></tr>
            <tr><td>Execution Time</td><td>{data.get('summary', {}).get('total_execution_time_seconds', 0):.2f} seconds</td></tr>
        </table>
    </div>
    
    <h2>Service Details</h2>
"""
        
        service_results = data.get('service_results', {})
        for service, result in service_results.items():
            is_error = 'error' in result
            status_class = 'failure' if is_error else 'success'
            status_text = 'Failed' if is_error else 'Success'
            
            html_content += f"""
    <div class="service {status_class}">
        <h3>{service.upper()} Monitor - {status_text}</h3>
        <pre>{json.dumps(result, indent=2, default=str)}</pre>
    </div>
"""
        
        html_content += """
</body>
</html>
"""
        
        if output_file:
            Path(output_file).parent.mkdir(parents=True, exist_ok=True)
            with open(output_file, 'w', encoding='utf-8') as f:
                f.write(html_content)
            self.logger.info(f"HTML report written to {output_file}")
        
        return html_content
    
    def generate_comprehensive_reports(self, data: Dict[str, Any], output_dir: str = "reports") -> Dict[str, str]:
        """
        Generate comprehensive reports in multiple formats.
        
        Args:
            data: Monitoring results data
            output_dir: Directory to save reports
            
        Returns:
            Dictionary mapping format to output file path
        """
        output_dir = Path(output_dir)
        output_dir.mkdir(parents=True, exist_ok=True)
        
        timestamp = datetime.now().strftime('%Y%m%d_%H%M%S')
        report_files = {}
        
        try:
            # JSON Report
            json_file = output_dir / f"aws_monitor_report_{timestamp}.json"
            output_data(data, format_type='json', output_file=str(json_file))
            report_files['json'] = str(json_file)
            self.logger.info(f"JSON report generated: {json_file}")
            
            # HTML Report
            html_file = output_dir / f"aws_monitor_report_{timestamp}.html"
            self.generate_html_report(data, str(html_file))
            report_files['html'] = str(html_file)
            
            # CSV Report (flattened summary data)
            csv_file = output_dir / f"aws_monitor_summary_{timestamp}.csv"
            summary_data = []
            
            for service, result in data.get('service_results', {}).items():
                if 'error' in result:
                    summary_data.append({
                        'service': service,
                        'status': 'failed',
                        'error_type': result.get('error_type', 'unknown'),
                        'error_message': result.get('error_message', 'unknown'),
                        'timestamp': result.get('timestamp', '')
                    })
                else:
                    summary_data.append({
                        'service': service,
                        'status': 'success',
                        'timestamp': result.get('timestamp', ''),
                        'details': json.dumps(result, default=str)[:200] + '...' if len(json.dumps(result, default=str)) > 200 else json.dumps(result, default=str)
                    })
            
            if summary_data:
                output_data(summary_data, format_type='csv', output_file=str(csv_file))
                report_files['csv'] = str(csv_file)
                self.logger.info(f"CSV report generated: {csv_file}")
            
        except Exception as e:
            self.logger.error(f"Error generating reports: {str(e)}")
        
        return report_files


def main() -> int:
    """
    Main function to parse CLI arguments and orchestrate monitoring.
    
    Returns:
        Exit code (0 for success, 1 for failure)
    """
    parser = argparse.ArgumentParser(
        description='AWS Service Monitor Orchestrator',
        formatter_class=argparse.RawDescriptionHelpFormatter,
        epilog="""
Examples:
  python3 main.py                           # Run all monitors
  python3 main.py --service lambda          # Run only Lambda monitor
  python3 main.py --service ec2,ecs         # Run specific monitors
  python3 main.py --regions us-east-1       # Monitor specific region
  python3 main.py --parallel                # Run monitors in parallel
  python3 main.py --output-dir /tmp/reports # Custom output directory
        """
    )
    
    parser.add_argument(
        '--service', 
        type=str, 
        help='Specific service(s) to monitor (comma-separated)'
    )
    parser.add_argument(
        '--regions',
        type=str,
        help='AWS regions to monitor (comma-separated)'
    )
    parser.add_argument(
        '--profile',
        type=str,
        help='AWS profile to use'
    )
    parser.add_argument(
        '--parallel',
        action='store_true',
        help='Run monitors in parallel (default: True)'
    )
    parser.add_argument(
        '--sequential',
        action='store_true',
        help='Run monitors sequentially'
    )
    parser.add_argument(
        '--output-dir',
        type=str,
        default='reports',
        help='Output directory for reports (default: reports)'
    )
    parser.add_argument(
        '--output-format',
        choices=['json', 'csv', 'html', 'all'],
        default='all',
        help='Output format for reports (default: all)'
    )
    parser.add_argument(
        '--log-level',
        choices=['DEBUG', 'INFO', 'WARNING', 'ERROR', 'CRITICAL'],
        default=config.get('LOG_LEVEL'),
        help='Log level'
    )
    parser.add_argument(
        '--include-metrics',
        action='store_true',
        default=True,
        help='Include CloudWatch metrics in monitoring'
    )
    
    args = parser.parse_args()
    
    # Setup logging
    logger = setup_logging(args.log_level)
    logger.info("Starting AWS Service Monitor Orchestrator")
    
    try:
        # Parse regions
        regions = None
        if args.regions:
            regions = [r.strip() for r in args.regions.split(',')]
        
        # Initialize orchestrator
        orchestrator = AWSServiceOrchestrator(regions=regions, profile=args.profile)
        
        # Determine execution mode
        parallel = not args.sequential if not args.parallel else args.parallel
        
        if args.service:
            # Run specific services
            services = [s.strip() for s in args.service.split(',')]
            results = {
                'orchestrator_info': {
                    'timestamp': format_timestamp(),
                    'regions_monitored': regions or [config.get('AWS_REGION')],
                    'profile_used': args.profile or config.get('AWS_PROFILE'),
                    'services_requested': services,
                    'parallel_execution': parallel
                },
                'service_results': {},
                'summary': {}
            }
            
            for service in services:
                logger.info(f"Running monitor for service: {service}")
                results['service_results'][service] = orchestrator.run_monitor(
                    service,
                    include_metrics=args.include_metrics
                )
            
            # Generate summary for specific services
            successful = len([s for s, r in results['service_results'].items() if 'error' not in r])
            total = len(services)
            results['summary'] = {
                'total_services': total,
                'successful_services': successful,
                'failed_services': total - successful,
                'success_rate': successful / total * 100 if total > 0 else 0
            }
            
        else:
            # Run all monitors
            logger.info("Running all available monitors")
            results = orchestrator.run_all_monitors(
                parallel=parallel,
                include_metrics=args.include_metrics
            )
        
        # Generate reports
        if args.output_format == 'all':
            report_files = orchestrator.generate_comprehensive_reports(results, args.output_dir)
            logger.info(f"Reports generated: {list(report_files.values())}")
        else:
            # Generate single format report
            timestamp = datetime.now().strftime('%Y%m%d_%H%M%S')
            output_dir = Path(args.output_dir)
            output_dir.mkdir(parents=True, exist_ok=True)
            
            if args.output_format == 'html':
                output_file = output_dir / f"aws_monitor_report_{timestamp}.html"
                orchestrator.generate_html_report(results, str(output_file))
                logger.info(f"HTML report generated: {output_file}")
            else:
                output_file = output_dir / f"aws_monitor_report_{timestamp}.{args.output_format}"
                output_data(results, format_type=args.output_format, output_file=str(output_file))
                logger.info(f"{args.output_format.upper()} report generated: {output_file}")
        
        # Determine exit code based on success rate
        success_rate = results.get('summary', {}).get('success_rate', 0)
        if success_rate == 100:
            logger.info("All monitors completed successfully")
            return 0
        elif success_rate >= 50:
            logger.warning(f"Partial success: {success_rate:.1f}% of monitors completed successfully")
            return 0
        else:
            logger.error(f"Most monitors failed: only {success_rate:.1f}% completed successfully")
            return 1
            
    except KeyboardInterrupt:
        logger.info("Monitoring interrupted by user")
        return 130
    except Exception as e:
        logger.error(f"Orchestrator failed: {str(e)}", exc_info=True)
        return 1


if __name__ == '__main__':
    sys.exit(main())

