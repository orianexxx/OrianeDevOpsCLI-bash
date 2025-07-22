#!/usr/bin/env python3
"""
Unit tests for BaseMonitor class.
Tests core functionality without requiring AWS credentials.
"""

import pytest
import sys
import os
from pathlib import Path
from unittest.mock import Mock, patch, MagicMock
import json
import tempfile

# Add parent directory to path
project_root = Path(__file__).parent.parent
sys.path.insert(0, str(project_root))

from base_monitor import BaseMonitor
from utils import format_timestamp


class TestBaseMonitor:
    """Test cases for BaseMonitor class."""
    
    def setup_method(self):
        """Set up test fixtures before each test method."""
        self.test_service = 'test-service'
        self.test_region = 'us-east-1'
        self.test_profile = 'default'
    
    @patch('boto3.Session')
    def test_base_monitor_initialization(self, mock_session):
        """Test BaseMonitor initialization."""
        # Arrange
        mock_session_instance = Mock()
        mock_session.return_value = mock_session_instance
        mock_client = Mock()
        mock_session_instance.client.return_value = mock_client
        
        # Act
        monitor = BaseMonitor(
            service=self.test_service,
            region=self.test_region,
            profile=self.test_profile
        )
        
        # Assert
        assert monitor.service == self.test_service
        assert monitor.region == self.test_region
        assert monitor.profile == self.test_profile
        assert monitor.session == mock_session_instance
        assert monitor.client == mock_client
        mock_session.assert_called_once_with(profile_name=self.test_profile, region_name=self.test_region)
    
    @patch('boto3.Session')
    def test_base_monitor_default_region(self, mock_session):
        """Test BaseMonitor with default region."""
        # Arrange
        mock_session_instance = Mock()
        mock_session.return_value = mock_session_instance
        
        # Act
        monitor = BaseMonitor(service=self.test_service)
        
        # Assert
        assert monitor.region == 'us-east-1'  # Default region
        mock_session.assert_called_once_with(profile_name=None, region_name='us-east-1')
    
    @patch('boto3.Session')
    def test_output_result_json_format(self, mock_session):
        """Test JSON output format."""
        # Arrange
        mock_session_instance = Mock()
        mock_session.return_value = mock_session_instance
        monitor = BaseMonitor(service=self.test_service)
        
        test_data = {
            'timestamp': '2024-01-01T12:00:00+00:00',
            'service': 'test',
            'data': ['item1', 'item2']
        }
        
        # Act
        with patch('builtins.print') as mock_print:
            monitor.output_result(test_data)
        
        # Assert
        mock_print.assert_called_once()
        printed_arg = mock_print.call_args[0][0]
        parsed_json = json.loads(printed_arg)
        assert parsed_json == test_data
    
    @patch('boto3.Session')
    @patch.dict(os.environ, {'OUTPUT_FORMAT': 'csv'})
    def test_output_result_csv_format(self, mock_session):
        """Test CSV output format."""
        # Arrange
        mock_session_instance = Mock()
        mock_session.return_value = mock_session_instance
        monitor = BaseMonitor(service=self.test_service)
        
        test_data = {
            'service': 'test',
            'region': 'us-east-1',
            'count': 5
        }
        
        # Act
        with patch('builtins.print') as mock_print:
            monitor.output_result(test_data)
        
        # Assert
        mock_print.assert_called()
        # Check that CSV headers and data were printed
        calls = [str(call) for call in mock_print.call_args_list]
        csv_output = ''.join(calls)
        assert 'service' in csv_output
        assert 'region' in csv_output
        assert 'count' in csv_output
    
    @patch('boto3.Session')
    def test_log_error_method(self, mock_session):
        """Test error logging functionality."""
        # Arrange
        mock_session_instance = Mock()
        mock_session.return_value = mock_session_instance
        monitor = BaseMonitor(service=self.test_service)
        
        test_exception = Exception("Test error message")
        operation = "test_operation"
        
        # Act
        error_info = monitor.log_error(test_exception, operation)
        
        # Assert
        assert isinstance(error_info, dict)
        assert 'error' in error_info
        assert 'operation' in error_info
        assert 'timestamp' in error_info
        assert error_info['error'] == "Test error message"
        assert error_info['operation'] == operation
    
    @patch('boto3.Session')
    def test_log_error_with_aws_client_error(self, mock_session):
        """Test error logging with AWS ClientError."""
        # Arrange
        mock_session_instance = Mock()
        mock_session.return_value = mock_session_instance
        monitor = BaseMonitor(service=self.test_service)
        
        from botocore.exceptions import ClientError
        error_response = {
            'Error': {
                'Code': 'AccessDenied',
                'Message': 'Access denied to resource'
            }
        }
        aws_error = ClientError(error_response, 'describe_instances')
        operation = "aws_operation"
        
        # Act
        error_info = monitor.log_error(aws_error, operation)
        
        # Assert
        assert isinstance(error_info, dict)
        assert 'error' in error_info
        assert 'aws_error_code' in error_info
        assert error_info['aws_error_code'] == 'AccessDenied'
        assert 'Access denied to resource' in error_info['error']
    
    @patch('boto3.Session')
    def test_run_method_not_implemented(self, mock_session):
        """Test that run method raises NotImplementedError."""
        # Arrange
        mock_session_instance = Mock()
        mock_session.return_value = mock_session_instance
        monitor = BaseMonitor(service=self.test_service)
        
        # Act & Assert
        with pytest.raises(NotImplementedError):
            monitor.run()
    
    @patch('boto3.Session')
    def test_monitor_with_invalid_profile(self, mock_session):
        """Test monitor initialization with invalid AWS profile."""
        # Arrange
        from botocore.exceptions import ProfileNotFound
        mock_session.side_effect = ProfileNotFound(profile='invalid-profile')
        
        # Act & Assert
        with pytest.raises(ProfileNotFound):
            BaseMonitor(service=self.test_service, profile='invalid-profile')
    
    @patch('boto3.Session')
    def test_output_to_file(self, mock_session):
        """Test output to file functionality."""
        # Arrange
        mock_session_instance = Mock()
        mock_session.return_value = mock_session_instance
        
        test_data = {'test': 'data', 'timestamp': format_timestamp()}
        
        with tempfile.NamedTemporaryFile(mode='w+', delete=False) as temp_file:
            temp_filename = temp_file.name
        
        # Act
        with patch.dict(os.environ, {'OUTPUT_FILE': temp_filename}):
            monitor = BaseMonitor(service=self.test_service)
            monitor.output_result(test_data)
        
        # Assert
        with open(temp_filename, 'r') as f:
            file_content = f.read()
            parsed_data = json.loads(file_content)
            assert parsed_data == test_data
        
        # Cleanup
        os.unlink(temp_filename)


class TestBaseMonitorEdgeCases:
    """Test edge cases and error conditions for BaseMonitor."""
    
    @patch('boto3.Session')
    def test_output_result_with_none_data(self, mock_session):
        """Test output_result with None data."""
        # Arrange
        mock_session_instance = Mock()
        mock_session.return_value = mock_session_instance
        monitor = BaseMonitor(service='test')
        
        # Act & Assert
        with patch('builtins.print') as mock_print:
            monitor.output_result(None)
            mock_print.assert_called_once_with('null')
    
    @patch('boto3.Session')
    def test_output_result_with_complex_nested_data(self, mock_session):
        """Test output_result with complex nested data structures."""
        # Arrange
        mock_session_instance = Mock()
        mock_session.return_value = mock_session_instance
        monitor = BaseMonitor(service='test')
        
        complex_data = {
            'level1': {
                'level2': {
                    'level3': ['item1', 'item2', {'nested': 'value'}]
                },
                'array': [1, 2, 3, {'key': 'value'}]
            },
            'timestamp': format_timestamp()
        }
        
        # Act
        with patch('builtins.print') as mock_print:
            monitor.output_result(complex_data)
        
        # Assert
        mock_print.assert_called_once()
        printed_json = json.loads(mock_print.call_args[0][0])
        assert printed_json == complex_data
    
    @patch('boto3.Session')
    def test_log_error_with_unicode_characters(self, mock_session):
        """Test error logging with unicode characters."""
        # Arrange
        mock_session_instance = Mock()
        mock_session.return_value = mock_session_instance
        monitor = BaseMonitor(service='test')
        
        unicode_error = Exception("Error with unicode: 你好, émojis: 🚀")
        
        # Act
        error_info = monitor.log_error(unicode_error, "unicode_test")
        
        # Assert
        assert "你好" in error_info['error']
        assert "🚀" in error_info['error']
    
    @patch('boto3.Session')
    @patch.dict(os.environ, {'OUTPUT_FORMAT': 'unsupported'})
    def test_unsupported_output_format_fallback(self, mock_session):
        """Test fallback to JSON for unsupported output format."""
        # Arrange
        mock_session_instance = Mock()
        mock_session.return_value = mock_session_instance
        monitor = BaseMonitor(service='test')
        
        test_data = {'format': 'test'}
        
        # Act
        with patch('builtins.print') as mock_print:
            monitor.output_result(test_data)
        
        # Assert
        # Should fallback to JSON format
        mock_print.assert_called_once()
        printed_output = mock_print.call_args[0][0]
        parsed_json = json.loads(printed_output)
        assert parsed_json == test_data


if __name__ == '__main__':
    pytest.main([__file__, '-v'])
