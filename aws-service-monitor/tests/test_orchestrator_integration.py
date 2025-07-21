#!/usr/bin/env python3
"""
Integration tests for AWS Service Monitor Orchestrator.
Tests the main orchestrator's coordination of multiple service monitors.
"""

import pytest
import sys
import os
from pathlib import Path
from unittest.mock import Mock, patch, MagicMock
import json
import tempfile
import shutil
from datetime import datetime, timezone

# Add parent directory to path
project_root = Path(__file__).parent.parent
sys.path.insert(0, str(project_root))

from main import AWSServiceOrchestrator


class TestAWSServiceOrchestrator:
    """Integration tests for AWSServiceOrchestrator class."""
    
    def setup_method(self):
        """Set up test fixtures before each test method."""
        self.test_regions = ['us-east-1', 'us-west-2']
        self.test_profile = 'test-profile'
        
        # Mock monitor responses
        self.mock_lambda_response = {
            'service': 'lambda',
            'timestamp': '2024-01-01T12:00:00+00:00',
            'status': 'completed',
            'data': {
                'functions': [
                    {'name': 'test-lambda-1', 'runtime': 'python3.9'},
                    {'name': 'test-lambda-2', 'runtime': 'nodejs18.x'}
                ]
            }
        }
        
        self.mock_ec2_response = {
            'service': 'ec2',
            'timestamp': '2024-01-01T12:00:00+00:00',
            'status': 'completed',
            'data': {
                'instances': [
                    {'id': 'i-123456789', 'type': 't3.micro', 'state': 'running'},
                    {'id': 'i-987654321', 'type': 't3.small', 'state': 'stopped'}
                ]
            }
        }
        
        self.mock_error_response = {
            'error': 'Access denied',
            'service': 'dynamodb',
            'timestamp': '2024-01-01T12:00:00+00:00',
            'aws_error_code': 'AccessDenied'
        }
    
    @patch('main.config')
    @patch('main.setup_logging')
    def test_orchestrator_initialization(self, mock_setup_logging, mock_config):
        """Test orchestrator initialization."""
        # Arrange
        mock_config.get.side_effect = lambda key: {
            'AWS_REGION': 'us-east-1',
            'AWS_PROFILE': 'default',
            'LOG_LEVEL': 'INFO'
        }.get(key)
        
        mock_logger = Mock()
        mock_setup_logging.return_value = mock_logger
        
        # Act
        orchestrator = AWSServiceOrchestrator(
            regions=self.test_regions,
            profile=self.test_profile
        )
        
        # Assert
        assert orchestrator.regions == self.test_regions
        assert orchestrator.profile == self.test_profile
        assert orchestrator.logger == mock_logger
        assert 'lambda' in orchestrator.available_monitors
        assert 'ec2' in orchestrator.available_monitors
    
    @patch('main.config')
    @patch('main.setup_logging')
    @patch('main.LambdaMonitor')
    @patch('main.EC2Monitor')
    def test_run_single_monitor_success(self, mock_ec2_monitor, mock_lambda_monitor, mock_setup_logging, mock_config):
        """Test running a single monitor successfully."""
        # Arrange
        mock_config.get.side_effect = lambda key, default=None: {
            'AWS_REGION': 'us-east-1',
            'AWS_PROFILE': 'default',
            'LOG_LEVEL': 'INFO',
            'MAX_RETRIES': 3
        }.get(key, default)
        
        mock_setup_logging.return_value = Mock()
        
        # Mock Lambda monitor
        mock_lambda_instance = Mock()
        mock_lambda_monitor.return_value = mock_lambda_instance
        
        # Set up the monitor to capture output
        captured_output = None
        def capture_output(data):
            nonlocal captured_output
            captured_output = data
        
        mock_lambda_instance.output_result = capture_output
        
        orchestrator = AWSServiceOrchestrator(regions=self.test_regions, profile=self.test_profile)
        
        # Act
        result = orchestrator.run_monitor('lambda', test_param='test_value')
        
        # Assert
        mock_lambda_monitor.assert_called_once_with(
            regions=self.test_regions, 
            profile=self.test_profile
        )
        mock_lambda_instance.run.assert_called_once_with(test_param='test_value')
        
        # Check result structure
        assert isinstance(result, dict)
        assert result['service'] == 'lambda'
        assert result['status'] == 'completed'
        assert 'timestamp' in result
    
    @patch('main.config')
    @patch('main.setup_logging')
    @patch('main.LambdaMonitor')
    def test_run_monitor_with_error(self, mock_lambda_monitor, mock_setup_logging, mock_config):
        """Test running a monitor that encounters an error."""
        # Arrange
        mock_config.get.side_effect = lambda key, default=None: {
            'AWS_REGION': 'us-east-1',
            'AWS_PROFILE': 'default',
            'LOG_LEVEL': 'INFO',
            'MAX_RETRIES': 3
        }.get(key, default)
        
        mock_setup_logging.return_value = Mock()
        
        # Mock Lambda monitor to raise exception
        mock_lambda_instance = Mock()
        mock_lambda_monitor.return_value = mock_lambda_instance
        mock_lambda_instance.run.side_effect = Exception("Test error")
        
        orchestrator = AWSServiceOrchestrator()
        
        # Act
        result = orchestrator.run_monitor('lambda')
        
        # Assert
        assert isinstance(result, dict)
        assert 'error' in result
        assert 'Test error' in result['error']
    
    @patch('main.config')
    @patch('main.setup_logging')
    def test_run_unknown_monitor(self, mock_setup_logging, mock_config):
        """Test running a monitor that doesn't exist."""
        # Arrange
        mock_config.get.side_effect = lambda key, default=None: {
            'AWS_REGION': 'us-east-1',
            'AWS_PROFILE': 'default',
            'LOG_LEVEL': 'INFO'
        }.get(key, default)
        
        mock_setup_logging.return_value = Mock()
        
        orchestrator = AWSServiceOrchestrator()
        
        # Act
        result = orchestrator.run_monitor('nonexistent-service')
        
        # Assert
        assert isinstance(result, dict)
        assert 'error' in result
        assert 'not available' in result['error']
        assert result['service'] == 'nonexistent-service'
    
    @patch('main.config')
    @patch('main.setup_logging')
    @patch('main.LambdaMonitor')
    @patch('main.EC2Monitor')
    def test_run_all_monitors_parallel(self, mock_ec2_monitor, mock_lambda_monitor, mock_setup_logging, mock_config):
        """Test running all monitors in parallel mode."""
        # Arrange
        mock_config.get.side_effect = lambda key, default=None: {
            'AWS_REGION': 'us-east-1',
            'AWS_PROFILE': 'default',
            'LOG_LEVEL': 'INFO'
        }.get(key, default)
        
        mock_setup_logging.return_value = Mock()
        
        # Mock monitors
        mock_lambda_instance = Mock()
        mock_lambda_monitor.return_value = mock_lambda_instance
        mock_ec2_instance = Mock()
        mock_ec2_monitor.return_value = mock_ec2_instance
        
        # Set up monitors to return different responses
        lambda_captured = None
        ec2_captured = None
        
        def lambda_capture(data):
            nonlocal lambda_captured
            lambda_captured = self.mock_lambda_response
        
        def ec2_capture(data):
            nonlocal ec2_captured
            ec2_captured = self.mock_ec2_response
        
        mock_lambda_instance.output_result = lambda_capture
        mock_ec2_instance.output_result = ec2_capture
        
        orchestrator = AWSServiceOrchestrator()
        
        # Limit available monitors to just lambda and ec2 for testing
        orchestrator.available_monitors = {
            'lambda': mock_lambda_monitor,
            'ec2': mock_ec2_monitor
        }
        
        # Act
        results = orchestrator.run_all_monitors(parallel=True)
        
        # Assert
        assert isinstance(results, dict)
        assert 'orchestrator_info' in results
        assert 'service_results' in results
        assert 'summary' in results
        
        # Check orchestrator info
        orchestrator_info = results['orchestrator_info']
        assert orchestrator_info['parallel_execution'] == True
        assert len(orchestrator_info['services_available']) == 2
        
        # Check that both monitors were called
        mock_lambda_instance.run.assert_called_once()
        mock_ec2_instance.run.assert_called_once()
        
        # Check service results
        service_results = results['service_results']
        assert 'lambda' in service_results
        assert 'ec2' in service_results
    
    @patch('main.config')
    @patch('main.setup_logging')
    @patch('main.LambdaMonitor')
    @patch('main.EC2Monitor')
    def test_run_all_monitors_sequential(self, mock_ec2_monitor, mock_lambda_monitor, mock_setup_logging, mock_config):
        """Test running all monitors in sequential mode."""
        # Arrange
        mock_config.get.side_effect = lambda key, default=None: {
            'AWS_REGION': 'us-east-1',
            'AWS_PROFILE': 'default',
            'LOG_LEVEL': 'INFO'
        }.get(key, default)
        
        mock_setup_logging.return_value = Mock()
        
        # Mock monitors
        mock_lambda_instance = Mock()
        mock_lambda_monitor.return_value = mock_lambda_instance
        mock_ec2_instance = Mock()
        mock_ec2_monitor.return_value = mock_ec2_instance
        
        orchestrator = AWSServiceOrchestrator()
        orchestrator.available_monitors = {
            'lambda': mock_lambda_monitor,
            'ec2': mock_ec2_monitor
        }
        
        # Act
        results = orchestrator.run_all_monitors(parallel=False, test_param='test_value')
        
        # Assert
        assert isinstance(results, dict)
        assert results['orchestrator_info']['parallel_execution'] == False
        
        # Check that both monitors were called with parameters
        mock_lambda_instance.run.assert_called_once_with(test_param='test_value')
        mock_ec2_instance.run.assert_called_once_with(test_param='test_value')
    
    @patch('main.config')
    @patch('main.setup_logging')
    @patch('main.LambdaMonitor')
    def test_run_all_monitors_with_partial_failures(self, mock_lambda_monitor, mock_setup_logging, mock_config):
        """Test running all monitors when some fail."""
        # Arrange
        mock_config.get.side_effect = lambda key, default=None: {
            'AWS_REGION': 'us-east-1',
            'AWS_PROFILE': 'default',
            'LOG_LEVEL': 'INFO'
        }.get(key, default)
        
        mock_setup_logging.return_value = Mock()
        
        # Mock monitor that fails
        mock_lambda_instance = Mock()
        mock_lambda_monitor.return_value = mock_lambda_instance
        mock_lambda_instance.run.side_effect = Exception("Lambda access denied")
        
        orchestrator = AWSServiceOrchestrator()
        orchestrator.available_monitors = {'lambda': mock_lambda_monitor}
        
        # Act
        results = orchestrator.run_all_monitors(parallel=False)
        
        # Assert
        assert isinstance(results, dict)
        assert 'service_results' in results
        assert 'lambda' in results['service_results']
        
        # Lambda should have error information
        lambda_result = results['service_results']['lambda']
        assert 'error' in lambda_result
        assert 'Lambda access denied' in lambda_result['error']
    
    @patch('main.config')
    @patch('main.setup_logging')  
    def test_generate_summary_statistics(self, mock_setup_logging, mock_config):
        """Test summary statistics generation."""
        # Arrange
        mock_config.get.side_effect = lambda key, default=None: {
            'AWS_REGION': 'us-east-1',
            'AWS_PROFILE': 'default',
            'LOG_LEVEL': 'INFO'
        }.get(key, default)
        
        mock_setup_logging.return_value = Mock()
        
        orchestrator = AWSServiceOrchestrator()
        
        # Mock service results
        service_results = {
            'lambda': self.mock_lambda_response,
            'ec2': self.mock_ec2_response,
            'dynamodb': self.mock_error_response
        }
        
        # Act
        summary = orchestrator._generate_summary(service_results)
        
        # Assert
        assert isinstance(summary, dict)
        assert 'total_services_monitored' in summary
        assert 'successful_services' in summary
        assert 'failed_services' in summary
        assert 'execution_summary' in summary
        
        assert summary['total_services_monitored'] == 3
        assert summary['successful_services'] == 2
        assert summary['failed_services'] == 1
    
    @patch('main.config')
    @patch('main.setup_logging')
    @patch('main.output_data')
    def test_save_results_json(self, mock_output_data, mock_setup_logging, mock_config):
        """Test saving results in JSON format."""
        # Arrange
        mock_config.get.side_effect = lambda key, default=None: {
            'AWS_REGION': 'us-east-1',
            'AWS_PROFILE': 'default',
            'LOG_LEVEL': 'INFO'
        }.get(key, default)
        
        mock_setup_logging.return_value = Mock()
        
        orchestrator = AWSServiceOrchestrator()
        
        test_results = {
            'orchestrator_info': {'timestamp': '2024-01-01T12:00:00+00:00'},
            'service_results': {'lambda': self.mock_lambda_response},
            'summary': {'total_services_monitored': 1}
        }
        
        # Act
        orchestrator.save_results(test_results, output_format='json', output_dir='/tmp/test')
        
        # Assert
        mock_output_data.assert_called_once()
        call_args = mock_output_data.call_args[0]
        assert call_args[0] == test_results  # Data
        assert call_args[1] == 'json'  # Format
        assert '/tmp/test' in call_args[2]  # Filename contains path
    
    @patch('main.config')
    @patch('main.setup_logging')
    def test_specific_services_monitoring(self, mock_setup_logging, mock_config):
        """Test monitoring only specific services."""
        # Arrange
        mock_config.get.side_effect = lambda key, default=None: {
            'AWS_REGION': 'us-east-1',
            'AWS_PROFILE': 'default',
            'LOG_LEVEL': 'INFO'
        }.get(key, default)
        
        mock_setup_logging.return_value = Mock()
        
        orchestrator = AWSServiceOrchestrator()
        
        # Mock run_monitor to track calls
        orchestrator.run_monitor = Mock(return_value={'service': 'lambda', 'status': 'completed'})
        
        # Act
        results = orchestrator.run_specific_services(['lambda', 'ec2'], parallel=True, test_param='value')
        
        # Assert
        assert orchestrator.run_monitor.call_count == 2
        orchestrator.run_monitor.assert_any_call('lambda', test_param='value')
        orchestrator.run_monitor.assert_any_call('ec2', test_param='value')
    
    @patch('main.config')
    @patch('main.setup_logging')
    def test_retry_mechanism(self, mock_setup_logging, mock_config):
        """Test the retry mechanism for failed operations."""
        # Arrange
        mock_config.get.side_effect = lambda key, default=None: {
            'AWS_REGION': 'us-east-1',
            'AWS_PROFILE': 'default',
            'LOG_LEVEL': 'INFO',
            'MAX_RETRIES': 2
        }.get(key, default)
        
        mock_setup_logging.return_value = Mock()
        
        # Mock a monitor that fails twice then succeeds
        with patch('main.LambdaMonitor') as mock_lambda_monitor:
            mock_lambda_instance = Mock()
            mock_lambda_monitor.return_value = mock_lambda_instance
            
            call_count = 0
            def side_effect(*args, **kwargs):
                nonlocal call_count
                call_count += 1
                if call_count < 3:  # Fail first 2 attempts
                    raise Exception("Temporary failure")
                # Succeed on 3rd attempt
                return None
            
            mock_lambda_instance.run.side_effect = side_effect
            
            orchestrator = AWSServiceOrchestrator()
            
            # Act
            result = orchestrator.run_monitor('lambda')
            
            # Assert
            assert mock_lambda_instance.run.call_count == 3  # Initial + 2 retries
            assert result['service'] == 'lambda'
            assert result['status'] == 'completed'


class TestOrchestoratorEdgeCases:
    """Test edge cases and error conditions for the orchestrator."""
    
    @patch('main.config')
    @patch('main.setup_logging')
    def test_orchestrator_with_empty_available_monitors(self, mock_setup_logging, mock_config):
        """Test orchestrator behavior with no available monitors."""
        # Arrange
        mock_config.get.side_effect = lambda key, default=None: {
            'AWS_REGION': 'us-east-1',
            'AWS_PROFILE': 'default',
            'LOG_LEVEL': 'INFO'
        }.get(key, default)
        
        mock_setup_logging.return_value = Mock()
        
        orchestrator = AWSServiceOrchestrator()
        orchestrator.available_monitors = {}  # No monitors available
        
        # Act
        results = orchestrator.run_all_monitors()
        
        # Assert
        assert results['summary']['total_services_monitored'] == 0
        assert len(results['service_results']) == 0
    
    @patch('main.config')
    @patch('main.setup_logging')
    def test_orchestrator_with_invalid_output_directory(self, mock_setup_logging, mock_config):
        """Test orchestrator with invalid output directory."""
        # Arrange
        mock_config.get.side_effect = lambda key, default=None: {
            'AWS_REGION': 'us-east-1',
            'AWS_PROFILE': 'default',
            'LOG_LEVEL': 'INFO'
        }.get(key, default)
        
        mock_setup_logging.return_value = Mock()
        
        orchestrator = AWSServiceOrchestrator()
        test_results = {'test': 'data'}
        
        # Act & Assert
        with pytest.raises(Exception):
            orchestrator.save_results(
                test_results, 
                output_format='json', 
                output_dir='/invalid/path/that/does/not/exist'
            )
    
    @patch('main.config')
    @patch('main.setup_logging')
    def test_orchestrator_memory_usage_with_large_results(self, mock_setup_logging, mock_config):
        """Test orchestrator handles large result sets efficiently."""
        # Arrange
        mock_config.get.side_effect = lambda key, default=None: {
            'AWS_REGION': 'us-east-1',
            'AWS_PROFILE': 'default',
            'LOG_LEVEL': 'INFO'
        }.get(key, default)
        
        mock_setup_logging.return_value = Mock()
        
        orchestrator = AWSServiceOrchestrator()
        
        # Create large mock results
        large_results = {
            'orchestrator_info': {'timestamp': '2024-01-01T12:00:00+00:00'},
            'service_results': {
                f'service_{i}': {
                    'data': [{'item': f'data_{j}'} for j in range(1000)]
                } for i in range(10)
            },
            'summary': {'total_services_monitored': 10}
        }
        
        # Act - Should handle large data without issues
        summary = orchestrator._generate_summary(large_results['service_results'])
        
        # Assert
        assert isinstance(summary, dict)
        assert summary['total_services_monitored'] == 10


if __name__ == '__main__':
    pytest.main([__file__, '-v'])
