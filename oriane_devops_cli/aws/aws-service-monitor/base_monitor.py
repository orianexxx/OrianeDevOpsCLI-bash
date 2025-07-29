#!/usr/bin/env python3
"""
Base monitor class for AWS Service Monitor.
Provides common functionality for all service-specific monitors.
"""

from typing import Optional, Dict, Any
import boto3
from botocore.exceptions import ClientError, BotoCoreError

# Use absolute imports
try:
    from config import config
    from utils import setup_logging, handle_aws_error, output_data, create_aws_session
except ImportError:
    # Fallback for relative imports when used as a module
    try:
        from .config import config
        from .utils import setup_logging, handle_aws_error, output_data, create_aws_session
    except ImportError as e:
        raise ImportError(f"Failed to import required modules: {e}")


class BaseMonitor:
    """
    Base class providing common monitoring functionality for AWS services.
    """
    
    def __init__(self, service_name: str, region: Optional[str] = None, profile: Optional[str] = None):
        """
        Initialize the base monitor with AWS client and settings.
        
        Args:
            service_name: AWS service name
            region: AWS region name
            profile: AWS profile name
        """
        self.service_name = service_name
        self.logger = setup_logging(level=config.get('LOG_LEVEL'))
        aws_region = region or config.get('AWS_REGION')
        aws_profile = profile or config.get('AWS_PROFILE')
        
        # Create AWS session and client
        try:
            self.session = create_aws_session(region=aws_region, profile=aws_profile)
            self.client = self.session.client(service_name)
            self.logger.info(f"Initialized {service_name} client in region {aws_region}")
        except Exception as e:
            error_info = handle_aws_error(e, service="Session Initialization", operation="create_session")
            self.logger.error(f"Failed to initialize AWS session: {error_info}")
            raise
    
    def log_error(self, error: Exception, operation: str) -> Dict[str, Any]:
        """
        Log error information and return formatted error details.
        
        Args:
            error: Exception object
            operation: Operation being performed
        
        Returns:
            Formatted error details
        """
        error_info = handle_aws_error(error, service=self.service_name, operation=operation)
        self.logger.error(f"Error occurred during {operation}: {error_info}")
        return error_info
    
    def run(self, *args, **kwargs) -> None:
        """
        Run the monitor with provided arguments.
        This method should be overridden by subclasses.
        
        Args:
            *args: Positional arguments
            **kwargs: Keyword arguments
        """
        raise NotImplementedError("Subclasses should implement this method")
    
    def output_result(self, data: Any) -> None:
        """
        Output monitoring results.
        
        Args:
            data: Data to output
        """
        format_type = config.get_output_format()
        output_file = config.get('OUTPUT_FILE')
        
        try:
            output_data(data, format_type=format_type, output_file=output_file)
            self.logger.info(f"Output results in {format_type.upper()} format")
        except Exception as e:
            error_info = self.log_error(e, operation="output_result")
            self.logger.error(f"Failed to output results: {error_info}")
    
