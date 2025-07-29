#!/usr/bin/env python3
"""
Unit tests for LambdaMonitor class.
Tests Lambda-specific monitoring functionality with mock AWS responses.
"""

import pytest
import sys
import os
from pathlib import Path
from unittest.mock import Mock, patch, MagicMock
import json
from datetime import datetime, timezone
from botocore.exceptions import ClientError

# Add parent directory to path
project_root = Path(__file__).parent.parent
sys.path.insert(0, str(project_root))

from monitors.lambda.lambda_monitor import LambdaMonitor


class TestLambdaMonitor:
    """Test cases for LambdaMonitor class."""
    
    def setup_method(self):
        """Set up test fixtures before each test method."""
        self.mock_functions_response = {
            'Functions': [
                {
                    'FunctionName': 'test-function-1',
                    'FunctionArn': 'arn:aws:lambda:us-east-1:123456789012:function:test-function-1',
                    'Runtime': 'python3.9',
                    'Role': 'arn:aws:iam::123456789012:role/lambda-role',
                    'Handler': 'lambda_function.lambda_handler',
                    'CodeSize': 1024,
                    'Description': 'Test Lambda function',
                    'Timeout': 30,
                    'MemorySize': 128,
                    'LastModified': '2024-01-01T12:00:00.000+0000',
                    'CodeSha256': 'abc123...',
                    'Version': '$LATEST',
                    'Environment': {
                        'Variables': {
                            'ENV': 'test',
                            'DEBUG': 'true'
                        }
                    },
                    'DeadLetterConfig': {},
                    'KMSKeyArn': None,
                    'TracingConfig': {'Mode': 'PassThrough'},
                    'MasterArn': None,
                    'RevisionId': 'rev-123',
                    'State': 'Active',
                    'StateReason': None,
                    'StateReasonCode': None,
                    'LastUpdateStatus': 'Successful'
                },
                {
                    'FunctionName': 'test-function-2',
                    'FunctionArn': 'arn:aws:lambda:us-east-1:123456789012:function:test-function-2',
                    'Runtime': 'nodejs18.x',
                    'Role': 'arn:aws:iam::123456789012:role/lambda-role',
                    'Handler': 'index.handler',
                    'CodeSize': 2048,
                    'Description': 'Another test function',
                    'Timeout': 60,
                    'MemorySize': 256,
                    'LastModified': '2024-01-02T12:00:00.000+0000',
                    'CodeSha256': 'def456...',
                    'Version': '$LATEST',
                    'Environment': {'Variables': {}},
                    'DeadLetterConfig': {},
                    'KMSKeyArn': None,
                    'TracingConfig': {'Mode': 'Active'},
                    'MasterArn': None,
                    'RevisionId': 'rev-456',
                    'State': 'Active',
                    'StateReason': None,
                    'StateReasonCode': None,
                    'LastUpdateStatus': 'Successful'
                }
            ],
            'NextMarker': None
        }
        
        self.mock_regions_response = {
            'Regions': [
                {'RegionName': 'us-east-1'},
                {'RegionName': 'us-west-2'},
                {'RegionName': 'eu-west-1'}
            ]
        }
        
        self.mock_metrics_response = {
            'Datapoints': [
                {
                    'Timestamp': datetime(2024, 1, 1, 12, 0, 0, tzinfo=timezone.utc),
                    'Sum': 100.0,
                    'Unit': 'Count'
                },
                {
                    'Timestamp': datetime(2024, 1, 2, 12, 0, 0, tzinfo=timezone.utc),
                    'Sum': 150.0,
                    'Unit': 'Count'
                }
            ],
            'Label': 'Invocations'
        }
    
    @patch('boto3.Session')
    def test_lambda_monitor_initialization(self, mock_session):
        """Test LambdaMonitor initialization."""
        # Arrange
        mock_session_instance = Mock()
        mock_session.return_value = mock_session_instance
        mock_lambda_client = Mock()
        mock_ec2_client = Mock()
        mock_cloudwatch_client = Mock()
        
        mock_session_instance.client.side_effect = lambda service, **kwargs: {
            'lambda': mock_lambda_client,
            'ec2': mock_ec2_client,
            'cloudwatch': mock_cloudwatch_client
        }.get(service, Mock())
        
        mock_ec2_client.describe_regions.return_value = self.mock_regions_response
        
        # Act
        monitor = LambdaMonitor(regions=['us-east-1'], profile='test-profile')
        
        # Assert
        assert monitor.service == 'lambda'
        assert monitor.regions == ['us-east-1']
        assert monitor.profile == 'test-profile'
        assert 'us-east-1' in monitor.cloudwatch_clients
    
    @patch('boto3.Session')
    def test_lambda_monitor_run_basic(self, mock_session):
        """Test basic Lambda monitoring run."""
        # Arrange
        mock_session_instance = Mock()
        mock_session.return_value = mock_session_instance
        mock_lambda_client = Mock()
        mock_ec2_client = Mock()
        mock_cloudwatch_client = Mock()
        
        mock_session_instance.client.side_effect = lambda service, **kwargs: {
            'lambda': mock_lambda_client,
            'ec2': mock_ec2_client,
            'cloudwatch': mock_cloudwatch_client
        }.get(service, Mock())
        
        mock_ec2_client.describe_regions.return_value = self.mock_regions_response
        mock_lambda_client.list_functions.return_value = self.mock_functions_response
        mock_cloudwatch_client.get_metric_statistics.return_value = self.mock_metrics_response
        
        monitor = LambdaMonitor(regions=['us-east-1'])
        
        # Mock output_result to capture results
        captured_results = []
        monitor.output_result = lambda data: captured_results.append(data)
        
        # Act
        monitor.run(include_metrics=False, include_configuration=True)
        
        # Assert
        assert len(captured_results) == 1
        results = captured_results[0]
        
        assert results['service'] == 'Lambda'
        assert 'timestamp' in results
        assert 'monitoring_scope' in results
        assert 'summary' in results
        assert 'functions' in results
        
        # Check functions data
        assert len(results['functions']) == 2
        function_names = [f['FunctionName'] for f in results['functions']]
        assert 'test-function-1' in function_names
        assert 'test-function-2' in function_names
        
        # Check summary
        summary = results['summary']
        assert summary['total_functions'] == 2
        assert 'python3.9' in summary['unique_runtimes']
        assert 'nodejs18.x' in summary['unique_runtimes']
    
    @patch('boto3.Session')
    def test_lambda_monitor_with_specific_functions(self, mock_session):
        """Test monitoring specific Lambda functions."""
        # Arrange
        mock_session_instance = Mock()
        mock_session.return_value = mock_session_instance
        mock_lambda_client = Mock()
        mock_ec2_client = Mock()
        
        mock_session_instance.client.side_effect = lambda service, **kwargs: {
            'lambda': mock_lambda_client,
            'ec2': mock_ec2_client,
            'cloudwatch': Mock()
        }.get(service, Mock())
        
        mock_ec2_client.describe_regions.return_value = self.mock_regions_response
        
        # Mock get_function for specific function
        mock_lambda_client.get_function.return_value = {
            'Configuration': self.mock_functions_response['Functions'][0],
            'Code': {
                'RepositoryType': 'S3',
                'Location': 's3://bucket/key.zip'
            }
        }
        
        monitor = LambdaMonitor(regions=['us-east-1'])
        captured_results = []
        monitor.output_result = lambda data: captured_results.append(data)
        
        # Act
        monitor.run(function_names=['test-function-1'], include_metrics=False)
        
        # Assert
        mock_lambda_client.get_function.assert_called_with(FunctionName='test-function-1')
        
        # Check that specific function was processed
        assert len(captured_results) == 1
        results = captured_results[0]
        assert results['monitoring_scope']['function_filters']['specific_functions'] == ['test-function-1']
    
    @patch('boto3.Session')
    def test_lambda_monitor_with_metrics(self, mock_session):
        """Test Lambda monitoring with CloudWatch metrics."""
        # Arrange
        mock_session_instance = Mock()
        mock_session.return_value = mock_session_instance
        mock_lambda_client = Mock()
        mock_ec2_client = Mock()
        mock_cloudwatch_client = Mock()
        
        mock_session_instance.client.side_effect = lambda service, **kwargs: {
            'lambda': mock_lambda_client,
            'ec2': mock_ec2_client,
            'cloudwatch': mock_cloudwatch_client
        }.get(service, Mock())
        
        mock_ec2_client.describe_regions.return_value = self.mock_regions_response
        mock_lambda_client.list_functions.return_value = self.mock_functions_response
        mock_cloudwatch_client.get_metric_statistics.return_value = self.mock_metrics_response
        
        monitor = LambdaMonitor(regions=['us-east-1'])
        captured_results = []
        monitor.output_result = lambda data: captured_results.append(data)
        
        # Act
        monitor.run(include_metrics=True, metrics_days=7)
        
        # Assert
        # Should have called get_metric_statistics for each function
        expected_calls = len(self.mock_functions_response['Functions']) * 3  # 3 metrics per function
        assert mock_cloudwatch_client.get_metric_statistics.call_count >= expected_calls
        
        # Check that metrics were included in results
        results = captured_results[0]
        assert results['monitoring_scope']['include_metrics'] == True
        assert results['monitoring_scope']['metrics_days'] == 7
    
    @patch('boto3.Session')
    def test_lambda_monitor_error_handling(self, mock_session):
        """Test Lambda monitor error handling."""
        # Arrange
        mock_session_instance = Mock()
        mock_session.return_value = mock_session_instance
        mock_lambda_client = Mock()
        mock_ec2_client = Mock()
        
        mock_session_instance.client.side_effect = lambda service, **kwargs: {
            'lambda': mock_lambda_client,
            'ec2': mock_ec2_client
        }.get(service, Mock())
        
        mock_ec2_client.describe_regions.return_value = self.mock_regions_response
        
        # Simulate AWS error
        error_response = {
            'Error': {
                'Code': 'AccessDenied',
                'Message': 'User is not authorized to perform: lambda:ListFunctions'
            }
        }
        mock_lambda_client.list_functions.side_effect = ClientError(error_response, 'ListFunctions')
        
        monitor = LambdaMonitor(regions=['us-east-1'])
        captured_results = []
        monitor.output_result = lambda data: captured_results.append(data)
        
        # Act
        monitor.run()
        
        # Assert
        assert len(captured_results) == 1
        results = captured_results[0]
        
        # Should have error information
        assert 'error' in results
    
    @patch('boto3.Session')
    def test_lambda_monitor_multiple_regions(self, mock_session):
        """Test Lambda monitoring across multiple regions."""
        # Arrange
        mock_session_instance = Mock()
        mock_session.return_value = mock_session_instance
        
        # Create separate clients for each region
        mock_clients = {
            'us-east-1': Mock(),
            'us-west-2': Mock(),
            'ec2': Mock()
        }
        
        def client_side_effect(service, region_name=None, **kwargs):
            if service == 'lambda':
                return mock_clients.get(region_name, Mock())
            elif service == 'ec2':
                return mock_clients['ec2']
            elif service == 'cloudwatch':
                return Mock()
            return Mock()
        
        mock_session_instance.client.side_effect = client_side_effect
        mock_clients['ec2'].describe_regions.return_value = self.mock_regions_response
        
        # Set up responses for each region
        mock_clients['us-east-1'].list_functions.return_value = self.mock_functions_response
        mock_clients['us-west-2'].list_functions.return_value = {
            'Functions': [self.mock_functions_response['Functions'][0]],  # One function in west
            'NextMarker': None
        }
        
        monitor = LambdaMonitor(regions=['us-east-1', 'us-west-2'])
        captured_results = []
        monitor.output_result = lambda data: captured_results.append(data)
        
        # Act
        monitor.run(include_metrics=False)
        
        # Assert
        results = captured_results[0]
        
        # Should have monitored both regions
        assert len(results['monitoring_scope']['regions_monitored']) == 2
        assert 'us-east-1' in results['region_summaries']
        assert 'us-west-2' in results['region_summaries']
        
        # Should have functions from both regions
        assert results['summary']['total_functions'] == 3  # 2 from east + 1 from west
    
    @patch('boto3.Session')
    def test_lambda_monitor_tag_filtering(self, mock_session):
        """Test Lambda monitoring with tag filters."""
        # Arrange
        mock_session_instance = Mock()
        mock_session.return_value = mock_session_instance
        mock_lambda_client = Mock()
        mock_ec2_client = Mock()
        
        mock_session_instance.client.side_effect = lambda service, **kwargs: {
            'lambda': mock_lambda_client,
            'ec2': mock_ec2_client
        }.get(service, Mock())
        
        mock_ec2_client.describe_regions.return_value = self.mock_regions_response
        mock_lambda_client.list_functions.return_value = self.mock_functions_response
        
        # Mock tags response
        mock_lambda_client.list_tags.return_value = {
            'Tags': {
                'Environment': 'production',
                'Team': 'backend'
            }
        }
        
        monitor = LambdaMonitor(regions=['us-east-1'])
        captured_results = []
        monitor.output_result = lambda data: captured_results.append(data)
        
        # Act
        monitor.run(tag_filters={'Environment': 'production'}, include_metrics=False)
        
        # Assert
        results = captured_results[0]
        tag_filters = results['monitoring_scope']['function_filters']['tag_filters']
        assert tag_filters == {'Environment': 'production'}
    
    @patch('boto3.Session')
    def test_lambda_monitor_pagination(self, mock_session):
        """Test Lambda monitor handles pagination correctly."""
        # Arrange
        mock_session_instance = Mock()
        mock_session.return_value = mock_session_instance
        mock_lambda_client = Mock()
        mock_ec2_client = Mock()
        
        mock_session_instance.client.side_effect = lambda service, **kwargs: {
            'lambda': mock_lambda_client,
            'ec2': mock_ec2_client
        }.get(service, Mock())
        
        mock_ec2_client.describe_regions.return_value = self.mock_regions_response
        
        # First page
        page1_response = {
            'Functions': [self.mock_functions_response['Functions'][0]],
            'NextMarker': 'page2-token'
        }
        
        # Second page
        page2_response = {
            'Functions': [self.mock_functions_response['Functions'][1]],
            'NextMarker': None
        }
        
        mock_lambda_client.list_functions.side_effect = [page1_response, page2_response]
        
        monitor = LambdaMonitor(regions=['us-east-1'])
        captured_results = []
        monitor.output_result = lambda data: captured_results.append(data)
        
        # Act
        monitor.run(include_metrics=False)
        
        # Assert
        # Should have made two calls to handle pagination
        assert mock_lambda_client.list_functions.call_count == 2
        
        results = captured_results[0]
        # Should have collected functions from both pages
        assert results['summary']['total_functions'] == 2


class TestLambdaMonitorEdgeCases:
    """Test edge cases and error conditions for LambdaMonitor."""
    
    @patch('boto3.Session')
    def test_lambda_monitor_empty_response(self, mock_session):
        """Test Lambda monitor with no functions."""
        # Arrange
        mock_session_instance = Mock()
        mock_session.return_value = mock_session_instance
        mock_lambda_client = Mock()
        mock_ec2_client = Mock()
        
        mock_session_instance.client.side_effect = lambda service, **kwargs: {
            'lambda': mock_lambda_client,
            'ec2': mock_ec2_client,
            'cloudwatch': Mock()
        }.get(service, Mock())
        
        mock_ec2_client.describe_regions.return_value = {'Regions': [{'RegionName': 'us-east-1'}]}
        mock_lambda_client.list_functions.return_value = {'Functions': [], 'NextMarker': None}
        
        monitor = LambdaMonitor(regions=['us-east-1'])
        captured_results = []
        monitor.output_result = lambda data: captured_results.append(data)
        
        # Act
        monitor.run()
        
        # Assert
        results = captured_results[0]
        assert results['summary']['total_functions'] == 0
        assert len(results['functions']) == 0
    
    @patch('boto3.Session')
    def test_lambda_monitor_cloudwatch_failure(self, mock_session):
        """Test Lambda monitor when CloudWatch client fails."""
        # Arrange
        mock_session_instance = Mock()
        mock_session.return_value = mock_session_instance
        mock_lambda_client = Mock()
        mock_ec2_client = Mock()
        
        # CloudWatch client creation fails
        def client_side_effect(service, **kwargs):
            if service == 'cloudwatch':
                raise Exception("CloudWatch service unavailable")
            elif service == 'lambda':
                return mock_lambda_client
            elif service == 'ec2':
                return mock_ec2_client
            return Mock()
        
        mock_session_instance.client.side_effect = client_side_effect
        
        mock_ec2_client.describe_regions.return_value = {'Regions': [{'RegionName': 'us-east-1'}]}
        mock_lambda_client.list_functions.return_value = {'Functions': [], 'NextMarker': None}
        
        # Act & Assert - Should not raise exception
        monitor = LambdaMonitor(regions=['us-east-1'])
        assert 'us-east-1' not in monitor.cloudwatch_clients
    
    @patch('boto3.Session')
    def test_lambda_monitor_invalid_region(self, mock_session):
        """Test Lambda monitor with invalid region."""
        # Arrange
        mock_session_instance = Mock()
        mock_session.return_value = mock_session_instance
        mock_lambda_client = Mock()
        mock_ec2_client = Mock()
        
        mock_session_instance.client.side_effect = lambda service, **kwargs: {
            'lambda': mock_lambda_client,
            'ec2': mock_ec2_client
        }.get(service, Mock())
        
        mock_ec2_client.describe_regions.return_value = {'Regions': [{'RegionName': 'us-east-1'}]}
        
        # Simulate region not found error
        error_response = {
            'Error': {
                'Code': 'InvalidParameterValue',
                'Message': 'Invalid region: invalid-region'
            }
        }
        mock_lambda_client.list_functions.side_effect = ClientError(error_response, 'ListFunctions')
        
        monitor = LambdaMonitor(regions=['invalid-region'])
        captured_results = []
        monitor.output_result = lambda data: captured_results.append(data)
        
        # Act
        monitor.run()
        
        # Assert
        results = captured_results[0]
        assert 'invalid-region' in results['region_summaries']
        assert 'error' in results['region_summaries']['invalid-region']


if __name__ == '__main__':
    pytest.main([__file__, '-v'])
