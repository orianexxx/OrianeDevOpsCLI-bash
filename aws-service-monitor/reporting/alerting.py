#!/usr/bin/env python3
"""
Threshold-based Alerting System for AWS Service Monitor.
Provides configurable alerts via email, SNS, Slack, and other channels.
"""

import json
import smtplib
import sys
import boto3
import requests
from datetime import datetime, timezone
from email.mime.text import MimeText
from email.mime.multipart import MimeMultipart
from pathlib import Path
from typing import Dict, List, Any, Optional, Tuple
import logging

# Add parent directory to path for imports
sys.path.insert(0, str(Path(__file__).parent.parent))

from config import config
from utils import format_timestamp, setup_logging


class AlertingSystem:
    """Comprehensive alerting system with multiple notification channels."""
    
    def __init__(self, config_data: Optional[Dict[str, Any]] = None):
        """
        Initialize the alerting system.
        
        Args:
            config_data: Optional configuration data override
        """
        self.logger = setup_logging(config.get('LOG_LEVEL'))
        self.config = config_data or config
        
        # Alert thresholds
        self.thresholds = {
            'success_rate': float(self.config.get('ALERT_THRESHOLD', 80.0)),
            'execution_time': float(self.config.get('ALERT_EXECUTION_TIME_THRESHOLD', 300.0)),  # 5 minutes
            'failed_services_count': int(self.config.get('ALERT_FAILED_SERVICES_THRESHOLD', 1)),
            'cost_threshold': float(self.config.get('ALERT_COST_THRESHOLD', 1000.0)),  # $1000
        }
        
        # Notification channels
        self.channels = {
            'email': self.config.get('ALERT_EMAIL'),
            'sns_topic': self.config.get('ALERT_SNS_TOPIC'),
            'slack_webhook': self.config.get('SLACK_WEBHOOK_URL'),
            'teams_webhook': self.config.get('TEAMS_WEBHOOK_URL'),
        }
        
        # Email configuration
        self.smtp_config = {
            'server': self.config.get('SMTP_SERVER'),
            'port': int(self.config.get('SMTP_PORT', 587)),
            'username': self.config.get('SMTP_USERNAME'),
            'password': self.config.get('SMTP_PASSWORD'),
            'use_tls': self.config.get('SMTP_USE_TLS', 'true').lower() == 'true',
        }
        
        self.alert_history = []
    
    def analyze_and_alert(self, monitoring_data: Dict[str, Any]) -> List[Dict[str, Any]]:
        """
        Analyze monitoring data and send alerts if thresholds are exceeded.
        
        Args:
            monitoring_data: Complete monitoring results
            
        Returns:
            List of alerts generated
        """
        self.logger.info("Analyzing monitoring data for alert conditions")
        
        alerts = []
        summary = monitoring_data.get('summary', {})
        service_results = monitoring_data.get('service_results', {})
        orchestrator_info = monitoring_data.get('orchestrator_info', {})
        
        # Check success rate threshold
        alerts.extend(self._check_success_rate(summary))
        
        # Check execution time threshold
        alerts.extend(self._check_execution_time(summary))
        
        # Check failed services
        alerts.extend(self._check_failed_services(summary, service_results))
        
        # Check service-specific thresholds
        alerts.extend(self._check_service_specific_thresholds(service_results))
        
        # Check cost thresholds (if cost data available)
        alerts.extend(self._check_cost_thresholds(monitoring_data))
        
        # Check resource utilization thresholds
        alerts.extend(self._check_resource_utilization(service_results))
        
        # Send alerts through configured channels
        if alerts:
            self._send_alerts(alerts, monitoring_data)
            self.alert_history.extend(alerts)
        
        self.logger.info(f"Generated {len(alerts)} alerts")
        return alerts
    
    def _check_success_rate(self, summary: Dict[str, Any]) -> List[Dict[str, Any]]:
        """Check system success rate against threshold."""
        alerts = []
        success_rate = summary.get('success_rate', 100.0)
        
        if success_rate < self.thresholds['success_rate']:
            severity = 'critical' if success_rate < 70 else 'warning'
            alerts.append({
                'type': 'success_rate',
                'severity': severity,
                'title': f'System Health Below Threshold',
                'message': f'System success rate is {success_rate:.1f}%, below threshold of {self.thresholds["success_rate"]:.1f}%',
                'value': success_rate,
                'threshold': self.thresholds['success_rate'],
                'timestamp': format_timestamp(),
                'recommendations': [
                    'Check failed services for root cause',
                    'Review AWS service status pages',
                    'Consider increasing monitoring frequency',
                    'Validate network connectivity and credentials'
                ]
            })
        
        return alerts
    
    def _check_execution_time(self, summary: Dict[str, Any]) -> List[Dict[str, Any]]:
        """Check monitoring execution time against threshold."""
        alerts = []
        execution_time = summary.get('total_execution_time_seconds', 0.0)
        
        if execution_time > self.thresholds['execution_time']:
            alerts.append({
                'type': 'execution_time',
                'severity': 'warning',
                'title': 'Slow Monitoring Execution',
                'message': f'Monitoring took {execution_time:.1f} seconds, above threshold of {self.thresholds["execution_time"]:.1f} seconds',
                'value': execution_time,
                'threshold': self.thresholds['execution_time'],
                'timestamp': format_timestamp(),
                'recommendations': [
                    'Enable parallel execution if not already enabled',
                    'Reduce number of regions being monitored',
                    'Optimize network connectivity to AWS',
                    'Consider running monitoring from within AWS'
                ]
            })
        
        return alerts
    
    def _check_failed_services(self, summary: Dict[str, Any], service_results: Dict[str, Any]) -> List[Dict[str, Any]]:
        """Check for failed services."""
        alerts = []
        failed_count = summary.get('failed_services', 0)
        
        if failed_count >= self.thresholds['failed_services_count']:
            failed_services = [name for name, result in service_results.items() if 'error' in result]
            
            severity = 'critical' if failed_count > 3 else 'warning'
            alerts.append({
                'type': 'failed_services',
                'severity': severity,
                'title': f'Service Failures Detected',
                'message': f'{failed_count} service(s) failed: {", ".join(failed_services[:5])}{"..." if len(failed_services) > 5 else ""}',
                'value': failed_count,
                'threshold': self.thresholds['failed_services_count'],
                'failed_services': failed_services,
                'timestamp': format_timestamp(),
                'recommendations': [
                    'Check AWS service health dashboard',
                    'Verify IAM permissions for failed services',
                    'Review recent AWS configuration changes',
                    'Check network connectivity and security groups'
                ]
            })
        
        return alerts
    
    def _check_service_specific_thresholds(self, service_results: Dict[str, Any]) -> List[Dict[str, Any]]:
        """Check service-specific thresholds."""
        alerts = []
        
        for service_name, result in service_results.items():
            if 'error' in result:
                continue
            
            # Lambda-specific checks
            if service_name == 'lambda':
                alerts.extend(self._check_lambda_thresholds(result))
            
            # EC2-specific checks
            elif service_name == 'ec2':
                alerts.extend(self._check_ec2_thresholds(result))
            
            # DynamoDB-specific checks
            elif service_name == 'dynamodb':
                alerts.extend(self._check_dynamodb_thresholds(result))
        
        return alerts
    
    def _check_lambda_thresholds(self, lambda_result: Dict[str, Any]) -> List[Dict[str, Any]]:
        """Check Lambda-specific thresholds."""
        alerts = []
        
        # Check for high error rates in functions
        functions = lambda_result.get('functions', [])
        high_error_functions = []
        
        for func in functions:
            error_rate = func.get('error_rate', 0.0)
            if error_rate > 5.0:  # 5% error rate threshold
                high_error_functions.append(func.get('function_name', 'unknown'))
        
        if high_error_functions:
            alerts.append({
                'type': 'lambda_error_rate',
                'severity': 'warning',
                'title': 'High Lambda Error Rate',
                'message': f'{len(high_error_functions)} Lambda function(s) have high error rates: {", ".join(high_error_functions[:3])}',
                'affected_functions': high_error_functions,
                'timestamp': format_timestamp(),
                'recommendations': [
                    'Review CloudWatch logs for error patterns',
                    'Check function timeout configurations',
                    'Verify memory allocation is sufficient',
                    'Review function dependencies and external service health'
                ]
            })
        
        # Check for functions with high memory usage
        high_memory_functions = []
        for func in functions:
            memory_utilization = func.get('memory_utilization', 0.0)
            if memory_utilization > 90.0:  # 90% memory usage threshold
                high_memory_functions.append(func.get('function_name', 'unknown'))
        
        if high_memory_functions:
            alerts.append({
                'type': 'lambda_memory_usage',
                'severity': 'warning',
                'title': 'High Lambda Memory Usage',
                'message': f'{len(high_memory_functions)} Lambda function(s) have high memory usage: {", ".join(high_memory_functions[:3])}',
                'affected_functions': high_memory_functions,
                'timestamp': format_timestamp(),
                'recommendations': [
                    'Consider increasing memory allocation',
                    'Optimize function code for memory efficiency',
                    'Review object lifecycles and garbage collection',
                    'Consider breaking large functions into smaller ones'
                ]
            })
        
        return alerts
    
    def _check_ec2_thresholds(self, ec2_result: Dict[str, Any]) -> List[Dict[str, Any]]:
        """Check EC2-specific thresholds."""
        alerts = []
        
        instances = ec2_result.get('instances', [])
        
        # Check for instances with high CPU utilization
        high_cpu_instances = []
        for instance in instances:
            cpu_utilization = instance.get('cpu_utilization', 0.0)
            if cpu_utilization > 85.0:  # 85% CPU threshold
                high_cpu_instances.append(instance.get('instance_id', 'unknown'))
        
        if high_cpu_instances:
            alerts.append({
                'type': 'ec2_high_cpu',
                'severity': 'warning',
                'title': 'High EC2 CPU Utilization',
                'message': f'{len(high_cpu_instances)} EC2 instance(s) have high CPU usage: {", ".join(high_cpu_instances[:3])}',
                'affected_instances': high_cpu_instances,
                'timestamp': format_timestamp(),
                'recommendations': [
                    'Consider scaling up instance types',
                    'Review application performance and optimization',
                    'Implement auto-scaling if not already configured',
                    'Monitor for unusual traffic patterns or attacks'
                ]
            })
        
        return alerts
    
    def _check_dynamodb_thresholds(self, dynamodb_result: Dict[str, Any]) -> List[Dict[str, Any]]:
        """Check DynamoDB-specific thresholds."""
        alerts = []
        
        tables = dynamodb_result.get('tables', [])
        
        # Check for throttled requests
        throttled_tables = []
        for table in tables:
            throttled_requests = table.get('throttled_requests', 0)
            if throttled_requests > 0:
                throttled_tables.append(table.get('table_name', 'unknown'))
        
        if throttled_tables:
            alerts.append({
                'type': 'dynamodb_throttling',
                'severity': 'warning',
                'title': 'DynamoDB Throttling Detected',
                'message': f'{len(throttled_tables)} DynamoDB table(s) are being throttled: {", ".join(throttled_tables[:3])}',
                'affected_tables': throttled_tables,
                'timestamp': format_timestamp(),
                'recommendations': [
                    'Increase provisioned read/write capacity',
                    'Consider using on-demand billing mode',
                    'Implement exponential backoff in applications',
                    'Review access patterns and consider table design changes'
                ]
            })
        
        return alerts
    
    def _check_cost_thresholds(self, monitoring_data: Dict[str, Any]) -> List[Dict[str, Any]]:
        """Check estimated cost thresholds."""
        alerts = []
        
        # This would integrate with AWS Cost Explorer in a real implementation
        # For now, we'll use placeholder cost estimation
        estimated_monthly_cost = self._estimate_monthly_cost(monitoring_data)
        
        if estimated_monthly_cost > self.thresholds['cost_threshold']:
            alerts.append({
                'type': 'cost_threshold',
                'severity': 'warning',
                'title': 'Cost Threshold Exceeded',
                'message': f'Estimated monthly cost ${estimated_monthly_cost:.2f} exceeds threshold of ${self.thresholds["cost_threshold"]:.2f}',
                'value': estimated_monthly_cost,
                'threshold': self.thresholds['cost_threshold'],
                'timestamp': format_timestamp(),
                'recommendations': [
                    'Review unused or underutilized resources',
                    'Consider Reserved Instances for long-running workloads',
                    'Implement auto-scaling to optimize resource usage',
                    'Review storage classes and data lifecycle policies'
                ]
            })
        
        return alerts
    
    def _check_resource_utilization(self, service_results: Dict[str, Any]) -> List[Dict[str, Any]]:
        """Check for resource utilization issues."""
        alerts = []
        
        # Check for underutilized resources
        underutilized_resources = []
        
        for service_name, result in service_results.items():
            if 'error' in result:
                continue
            
            # Simple underutilization check (in reality, this would be more sophisticated)
            if service_name == 'ec2':
                instances = result.get('instances', [])
                for instance in instances:
                    cpu_utilization = instance.get('cpu_utilization', 0.0)
                    if cpu_utilization < 10.0:  # Less than 10% CPU usage
                        underutilized_resources.append(f"EC2 {instance.get('instance_id', 'unknown')}")
        
        if underutilized_resources:
            alerts.append({
                'type': 'underutilized_resources',
                'severity': 'info',
                'title': 'Underutilized Resources Detected',
                'message': f'Found {len(underutilized_resources)} underutilized resource(s)',
                'affected_resources': underutilized_resources,
                'timestamp': format_timestamp(),
                'recommendations': [
                    'Consider downsizing or terminating unused resources',
                    'Implement auto-scaling to optimize resource allocation',
                    'Review resource scheduling and usage patterns',
                    'Consider spot instances for non-critical workloads'
                ]
            })
        
        return alerts
    
    def _estimate_monthly_cost(self, monitoring_data: Dict[str, Any]) -> float:
        """Estimate monthly cost based on monitored resources."""
        # Placeholder cost estimation
        service_results = monitoring_data.get('service_results', {})
        total_cost = 0.0
        
        service_cost_estimates = {
            'lambda': 15.50,
            'ec2': 45.20,
            'ecs': 32.80,
            'dynamodb': 18.90,
            'sqs': 5.40,
            'vpc': 12.30,
            'route53': 8.70
        }
        
        for service_name, result in service_results.items():
            if 'error' not in result:
                total_cost += service_cost_estimates.get(service_name, 10.0)
        
        return total_cost
    
    def _send_alerts(self, alerts: List[Dict[str, Any]], monitoring_data: Dict[str, Any]) -> None:
        """Send alerts through configured notification channels."""
        self.logger.info(f"Sending {len(alerts)} alerts through configured channels")
        
        # Send email alerts
        if self.channels['email'] and self.smtp_config['server']:
            try:
                self._send_email_alerts(alerts, monitoring_data)
            except Exception as e:
                self.logger.error(f"Failed to send email alerts: {str(e)}")
        
        # Send SNS alerts
        if self.channels['sns_topic']:
            try:
                self._send_sns_alerts(alerts, monitoring_data)
            except Exception as e:
                self.logger.error(f"Failed to send SNS alerts: {str(e)}")
        
        # Send Slack alerts
        if self.channels['slack_webhook']:
            try:
                self._send_slack_alerts(alerts, monitoring_data)
            except Exception as e:
                self.logger.error(f"Failed to send Slack alerts: {str(e)}")
        
        # Send Teams alerts
        if self.channels['teams_webhook']:
            try:
                self._send_teams_alerts(alerts, monitoring_data)
            except Exception as e:
                self.logger.error(f"Failed to send Teams alerts: {str(e)}")
    
    def _send_email_alerts(self, alerts: List[Dict[str, Any]], monitoring_data: Dict[str, Any]) -> None:
        """Send alerts via email."""
        if not self.smtp_config['server'] or not self.channels['email']:
            return
        
        # Create email content
        subject = f"AWS Monitor Alerts - {len(alerts)} issue(s) detected"
        html_body = self._generate_email_html(alerts, monitoring_data)
        text_body = self._generate_email_text(alerts, monitoring_data)
        
        # Create message
        msg = MimeMultipart('alternative')
        msg['Subject'] = subject
        msg['From'] = self.smtp_config['username']
        msg['To'] = self.channels['email']
        
        # Add text and HTML parts
        msg.attach(MimeText(text_body, 'plain'))
        msg.attach(MimeText(html_body, 'html'))
        
        # Send email
        with smtplib.SMTP(self.smtp_config['server'], self.smtp_config['port']) as server:
            if self.smtp_config['use_tls']:
                server.starttls()
            if self.smtp_config['username'] and self.smtp_config['password']:
                server.login(self.smtp_config['username'], self.smtp_config['password'])
            server.send_message(msg)
        
        self.logger.info(f"Email alerts sent to {self.channels['email']}")
    
    def _send_sns_alerts(self, alerts: List[Dict[str, Any]], monitoring_data: Dict[str, Any]) -> None:
        """Send alerts via AWS SNS."""
        try:
            sns = boto3.client('sns')
            
            for alert in alerts:
                message = f"AWS Monitor Alert: {alert['title']}\n\n{alert['message']}"
                
                if alert.get('recommendations'):
                    message += f"\n\nRecommendations:\n" + "\n".join(f"• {rec}" for rec in alert['recommendations'])
                
                sns.publish(
                    TopicArn=self.channels['sns_topic'],
                    Subject=f"AWS Monitor: {alert['title']}",
                    Message=message
                )
            
            self.logger.info(f"SNS alerts sent to {self.channels['sns_topic']}")
        
        except Exception as e:
            self.logger.error(f"Failed to send SNS alerts: {str(e)}")
    
    def _send_slack_alerts(self, alerts: List[Dict[str, Any]], monitoring_data: Dict[str, Any]) -> None:
        """Send alerts via Slack webhook."""
        summary = monitoring_data.get('summary', {})
        
        # Create Slack message
        slack_message = {
            "text": f"🚨 AWS Monitor Alerts - {len(alerts)} issue(s) detected",
            "blocks": [
                {
                    "type": "header",
                    "text": {
                        "type": "plain_text",
                        "text": f"🚨 AWS Monitor Alerts ({len(alerts)} issues)"
                    }
                },
                {
                    "type": "section",
                    "fields": [
                        {
                            "type": "mrkdwn",
                            "text": f"*Success Rate:*\n{summary.get('success_rate', 0):.1f}%"
                        },
                        {
                            "type": "mrkdwn",
                            "text": f"*Failed Services:*\n{summary.get('failed_services', 0)}"
                        }
                    ]
                },
                {
                    "type": "divider"
                }
            ]
        }
        
        # Add alert details
        for alert in alerts[:5]:  # Limit to first 5 alerts to avoid message size limits
            color = {"critical": "#FF0000", "warning": "#FFA500", "info": "#0000FF"}.get(alert['severity'], "#808080")
            
            slack_message["blocks"].append({
                "type": "section",
                "text": {
                    "type": "mrkdwn",
                    "text": f"*{alert['title']}* ({alert['severity'].upper()})\n{alert['message']}"
                }
            })
        
        if len(alerts) > 5:
            slack_message["blocks"].append({
                "type": "section",
                "text": {
                    "type": "mrkdwn",
                    "text": f"... and {len(alerts) - 5} more alerts"
                }
            })
        
        # Send to Slack
        response = requests.post(self.channels['slack_webhook'], json=slack_message)
        response.raise_for_status()
        
        self.logger.info("Slack alerts sent successfully")
    
    def _send_teams_alerts(self, alerts: List[Dict[str, Any]], monitoring_data: Dict[str, Any]) -> None:
        """Send alerts via Microsoft Teams webhook."""
        summary = monitoring_data.get('summary', {})
        
        # Create Teams message
        teams_message = {
            "@type": "MessageCard",
            "@context": "http://schema.org/extensions",
            "summary": f"AWS Monitor Alerts - {len(alerts)} issue(s) detected",
            "themeColor": "FF0000" if any(alert['severity'] == 'critical' for alert in alerts) else "FFA500",
            "sections": [
                {
                    "activityTitle": f"🚨 AWS Monitor Alerts ({len(alerts)} issues)",
                    "activitySubtitle": f"System Health: {summary.get('success_rate', 0):.1f}%",
                    "facts": [
                        {
                            "name": "Total Services",
                            "value": str(summary.get('total_services', 0))
                        },
                        {
                            "name": "Failed Services",
                            "value": str(summary.get('failed_services', 0))
                        },
                        {
                            "name": "Execution Time",
                            "value": f"{summary.get('total_execution_time_seconds', 0):.2f}s"
                        }
                    ]
                }
            ]
        }
        
        # Add alert details
        if alerts:
            alert_text = ""
            for i, alert in enumerate(alerts[:3]):  # Limit to first 3 alerts
                alert_text += f"**{alert['title']}** ({alert['severity'].upper()})\n{alert['message']}\n\n"
            
            if len(alerts) > 3:
                alert_text += f"... and {len(alerts) - 3} more alerts"
            
            teams_message["sections"].append({
                "text": alert_text
            })
        
        # Send to Teams
        response = requests.post(self.channels['teams_webhook'], json=teams_message)
        response.raise_for_status()
        
        self.logger.info("Teams alerts sent successfully")
    
    def _generate_email_html(self, alerts: List[Dict[str, Any]], monitoring_data: Dict[str, Any]) -> str:
        """Generate HTML email content for alerts."""
        summary = monitoring_data.get('summary', {})
        
        html = f"""
        <html>
        <head>
            <style>
                body {{ font-family: Arial, sans-serif; margin: 20px; }}
                .header {{ background-color: #ff6b6b; color: white; padding: 20px; border-radius: 5px; }}
                .summary {{ background-color: #f8f9fa; padding: 15px; border-radius: 5px; margin: 20px 0; }}
                .alert {{ border: 1px solid #ddd; margin: 10px 0; padding: 15px; border-radius: 5px; }}
                .critical {{ border-left: 5px solid #ff0000; }}
                .warning {{ border-left: 5px solid #ffa500; }}
                .info {{ border-left: 5px solid #0080ff; }}
                .recommendations {{ background-color: #e7f3ff; padding: 10px; margin-top: 10px; border-radius: 3px; }}
            </style>
        </head>
        <body>
            <div class="header">
                <h1>🚨 AWS Monitor Alerts</h1>
                <p>{len(alerts)} issue(s) detected at {format_timestamp()}</p>
            </div>
            
            <div class="summary">
                <h3>Summary</h3>
                <p><strong>System Health:</strong> {summary.get('success_rate', 0):.1f}%</p>
                <p><strong>Total Services:</strong> {summary.get('total_services', 0)}</p>
                <p><strong>Failed Services:</strong> {summary.get('failed_services', 0)}</p>
            </div>
        """
        
        for alert in alerts:
            html += f"""
            <div class="alert {alert['severity']}">
                <h3>{alert['title']} ({alert['severity'].upper()})</h3>
                <p>{alert['message']}</p>
                <p><em>Detected at: {alert['timestamp']}</em></p>
            """
            
            if alert.get('recommendations'):
                html += '<div class="recommendations"><strong>Recommendations:</strong><ul>'
                for rec in alert['recommendations']:
                    html += f'<li>{rec}</li>'
                html += '</ul></div>'
            
            html += '</div>'
        
        html += """
            <div style="margin-top: 30px; padding: 20px; border-top: 1px solid #ddd; color: #666;">
                <p>This alert was generated by AWS Service Monitor.</p>
            </div>
        </body>
        </html>
        """
        
        return html
    
    def _generate_email_text(self, alerts: List[Dict[str, Any]], monitoring_data: Dict[str, Any]) -> str:
        """Generate plain text email content for alerts."""
        summary = monitoring_data.get('summary', {})
        
        text = f"""AWS Monitor Alerts - {len(alerts)} issue(s) detected

Generated: {format_timestamp()}

SUMMARY
System Health: {summary.get('success_rate', 0):.1f}%
Total Services: {summary.get('total_services', 0)}
Failed Services: {summary.get('failed_services', 0)}

ALERTS
"""
        
        for i, alert in enumerate(alerts, 1):
            text += f"""
{i}. {alert['title']} ({alert['severity'].upper()})
   {alert['message']}
   Detected at: {alert['timestamp']}
"""
            
            if alert.get('recommendations'):
                text += '   Recommendations:\n'
                for rec in alert['recommendations']:
                    text += f'   • {rec}\n'
        
        text += """
---
This alert was generated by AWS Service Monitor.
"""
        
        return text
    
    def get_alert_history(self) -> List[Dict[str, Any]]:
        """Get the history of all alerts."""
        return self.alert_history
    
    def clear_alert_history(self) -> None:
        """Clear the alert history."""
        self.alert_history = []
    
    def test_notification_channels(self) -> Dict[str, bool]:
        """Test all configured notification channels."""
        results = {}
        
        test_alert = [{
            'type': 'test',
            'severity': 'info',
            'title': 'Test Alert',
            'message': 'This is a test alert to verify notification channels are working.',
            'timestamp': format_timestamp(),
        }]
        
        test_data = {
            'summary': {
                'success_rate': 100.0,
                'total_services': 1,
                'failed_services': 0
            }
        }
        
        # Test email
        if self.channels['email']:
            try:
                self._send_email_alerts(test_alert, test_data)
                results['email'] = True
            except Exception as e:
                self.logger.error(f"Email test failed: {str(e)}")
                results['email'] = False
        
        # Test SNS
        if self.channels['sns_topic']:
            try:
                self._send_sns_alerts(test_alert, test_data)
                results['sns'] = True
            except Exception as e:
                self.logger.error(f"SNS test failed: {str(e)}")
                results['sns'] = False
        
        # Test Slack
        if self.channels['slack_webhook']:
            try:
                self._send_slack_alerts(test_alert, test_data)
                results['slack'] = True
            except Exception as e:
                self.logger.error(f"Slack test failed: {str(e)}")
                results['slack'] = False
        
        # Test Teams
        if self.channels['teams_webhook']:
            try:
                self._send_teams_alerts(test_alert, test_data)
                results['teams'] = True
            except Exception as e:
                self.logger.error(f"Teams test failed: {str(e)}")
                results['teams'] = False
        
        return results
