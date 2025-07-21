#!/usr/bin/env python3
"""
Utility functions for AWS Service Monitor.
Common helper functions used across different monitors.
"""

import json
import csv
import logging
import sys
from typing import Any, Dict, List, Optional, Union
from datetime import datetime, timezone
from pathlib import Path
import boto3
from botocore.exceptions import ClientError, BotoCoreError


def setup_logging(level: str = "INFO", log_file: Optional[str] = None) -> logging.Logger:
    """
    Setup logging configuration.
    
    Args:
        level: Log level (DEBUG, INFO, WARNING, ERROR, CRITICAL)
        log_file: Optional log file path
        
    Returns:
        Configured logger instance
    """
    logger = logging.getLogger("aws_monitor")
    logger.setLevel(getattr(logging, level.upper()))
    
    # Clear existing handlers
    logger.handlers.clear()
    
    # Create formatter
    formatter = logging.Formatter(
        '%(asctime)s - %(name)s - %(levelname)s - %(message)s'
    )
    
    # Console handler
    console_handler = logging.StreamHandler(sys.stdout)
    console_handler.setFormatter(formatter)
    logger.addHandler(console_handler)
    
    # File handler if specified
    if log_file:
        file_handler = logging.FileHandler(log_file)
        file_handler.setFormatter(formatter)
        logger.addHandler(file_handler)
    
    return logger


def format_timestamp(dt: Optional[datetime] = None) -> str:
    """
    Format datetime as ISO string with timezone.
    
    Args:
        dt: Datetime object. If None, uses current UTC time.
        
    Returns:
        ISO formatted timestamp string
    """
    if dt is None:
        dt = datetime.now(timezone.utc)
    
    # Ensure timezone info is present
    if dt.tzinfo is None:
        dt = dt.replace(tzinfo=timezone.utc)
    
    return dt.isoformat()


def safe_get(data: Dict[str, Any], key_path: str, default: Any = None) -> Any:
    """
    Safely get nested dictionary value using dot notation.
    
    Args:
        data: Dictionary to search in
        key_path: Dot-separated path (e.g., 'metadata.labels.app')
        default: Default value if key not found
        
    Returns:
        Value at key path or default
    """
    try:
        current = data
        for key in key_path.split('.'):
            if isinstance(current, dict) and key in current:
                current = current[key]
            elif isinstance(current, list) and key.isdigit():
                current = current[int(key)]
            else:
                return default
        return current
    except (KeyError, IndexError, TypeError):
        return default


def bytes_to_human_readable(size_bytes: int) -> str:
    """
    Convert bytes to human readable format.
    
    Args:
        size_bytes: Size in bytes
        
    Returns:
        Human readable size string
    """
    if size_bytes == 0:
        return "0 B"
    
    size_names = ["B", "KB", "MB", "GB", "TB", "PB"]
    i = 0
    while size_bytes >= 1024 and i < len(size_names) - 1:
        size_bytes /= 1024.0
        i += 1
    
    return f"{size_bytes:.1f} {size_names[i]}"


def validate_aws_region(region: str) -> bool:
    """
    Validate if AWS region is valid.
    
    Args:
        region: AWS region name
        
    Returns:
        True if valid region
    """
    try:
        # Get list of available regions
        ec2 = boto3.client('ec2', region_name='us-east-1')
        regions = ec2.describe_regions()['Regions']
        valid_regions = [r['RegionName'] for r in regions]
        return region in valid_regions
    except Exception:
        # If we can't validate, assume it's valid
        return True


def handle_aws_error(error: Exception, service: str = "AWS", operation: str = "operation") -> Dict[str, Any]:
    """
    Handle AWS service errors and return formatted error information.
    
    Args:
        error: Exception object
        service: AWS service name
        operation: Operation being performed
        
    Returns:
        Formatted error dictionary
    """
    error_info = {
        'timestamp': format_timestamp(),
        'service': service,
        'operation': operation,
        'error_type': type(error).__name__,
        'error_message': str(error),
        'success': False
    }
    
    if isinstance(error, ClientError):
        error_code = error.response['Error']['Code']
        error_message = error.response['Error']['Message']
        error_info.update({
            'error_code': error_code,
            'error_message': error_message,
            'http_status': error.response['ResponseMetadata'].get('HTTPStatusCode')
        })
    elif isinstance(error, BotoCoreError):
        error_info['error_message'] = str(error)
    
    return error_info


def retry_aws_operation(operation, max_retries: int = 3, delay: float = 1.0):
    """
    Retry AWS operation with exponential backoff.
    
    Args:
        operation: Function to retry
        max_retries: Maximum number of retries
        delay: Initial delay between retries
        
    Returns:
        Operation result or raises last exception
    """
    import time
    
    last_exception = None
    
    for attempt in range(max_retries + 1):
        try:
            return operation()
        except (ClientError, BotoCoreError) as e:
            last_exception = e
            if attempt < max_retries:
                time.sleep(delay * (2 ** attempt))  # Exponential backoff
                continue
            raise
        except Exception as e:
            # For non-AWS errors, don't retry
            raise
    
    raise last_exception


def output_data(data: Union[Dict, List], format_type: str = "json", output_file: Optional[str] = None) -> None:
    """
    Output data in specified format.
    
    Args:
        data: Data to output
        format_type: Output format ('json' or 'csv')
        output_file: Optional output file path
    """
    if format_type.lower() == "json":
        output_json(data, output_file)
    elif format_type.lower() == "csv":
        output_csv(data, output_file)
    else:
        raise ValueError(f"Unsupported output format: {format_type}")


def output_json(data: Union[Dict, List], output_file: Optional[str] = None) -> None:
    """
    Output data as JSON.
    
    Args:
        data: Data to output
        output_file: Optional output file path
    """
    json_str = json.dumps(data, indent=2, default=str, ensure_ascii=False)
    
    if output_file:
        Path(output_file).parent.mkdir(parents=True, exist_ok=True)
        with open(output_file, 'w', encoding='utf-8') as f:
            f.write(json_str)
    else:
        print(json_str)


def output_csv(data: Union[Dict, List], output_file: Optional[str] = None) -> None:
    """
    Output data as CSV.
    
    Args:
        data: Data to output (must be list of dictionaries)
        output_file: Optional output file path
    """
    if not data:
        return
    
    # Convert single dict to list
    if isinstance(data, dict):
        data = [data]
    
    if not isinstance(data, list) or not all(isinstance(item, dict) for item in data):
        raise ValueError("CSV output requires a list of dictionaries")
    
    # Get all unique keys for headers
    headers = set()
    for item in data:
        headers.update(item.keys())
    headers = sorted(list(headers))
    
    # Prepare output
    if output_file:
        Path(output_file).parent.mkdir(parents=True, exist_ok=True)
        with open(output_file, 'w', newline='', encoding='utf-8') as f:
            writer = csv.DictWriter(f, fieldnames=headers)
            writer.writeheader()
            writer.writerows(data)
    else:
        import io
        output = io.StringIO()
        writer = csv.DictWriter(output, fieldnames=headers)
        writer.writeheader()
        writer.writerows(data)
        print(output.getvalue().strip())


def flatten_dict(data: Dict[str, Any], parent_key: str = '', separator: str = '.') -> Dict[str, Any]:
    """
    Flatten nested dictionary.
    
    Args:
        data: Dictionary to flatten
        parent_key: Parent key prefix
        separator: Key separator
        
    Returns:
        Flattened dictionary
    """
    items = []
    
    for key, value in data.items():
        new_key = f"{parent_key}{separator}{key}" if parent_key else key
        
        if isinstance(value, dict):
            items.extend(flatten_dict(value, new_key, separator).items())
        elif isinstance(value, list):
            for i, item in enumerate(value):
                if isinstance(item, dict):
                    items.extend(flatten_dict(item, f"{new_key}[{i}]", separator).items())
                else:
                    items.append((f"{new_key}[{i}]", item))
        else:
            items.append((new_key, value))
    
    return dict(items)


def create_aws_session(region: str, profile: Optional[str] = None, **kwargs) -> boto3.Session:
    """
    Create AWS session with error handling.
    
    Args:
        region: AWS region
        profile: AWS profile name
        **kwargs: Additional session arguments
        
    Returns:
        Boto3 session
    """
    try:
        session_kwargs = {'region_name': region}
        
        if profile:
            session_kwargs['profile_name'] = profile
        
        session_kwargs.update(kwargs)
        
        session = boto3.Session(**session_kwargs)
        
        # Test credentials by making a simple call
        sts = session.client('sts')
        sts.get_caller_identity()
        
        return session
    except Exception as e:
        raise ValueError(f"Failed to create AWS session: {str(e)}")


def paginate_aws_response(client, operation_name: str, **kwargs):
    """
    Paginate AWS API responses.
    
    Args:
        client: Boto3 client
        operation_name: Name of the operation
        **kwargs: Operation parameters
        
    Yields:
        Items from paginated response
    """
    paginator = client.get_paginator(operation_name)
    
    for page in paginator.paginate(**kwargs):
        # Find the key that contains the list of items
        for key, value in page.items():
            if isinstance(value, list) and key != 'ResponseMetadata':
                for item in value:
                    yield item
                break


def filter_resources_by_tags(resources: List[Dict[str, Any]], tag_filters: Dict[str, str]) -> List[Dict[str, Any]]:
    """
    Filter AWS resources by tags.
    
    Args:
        resources: List of resource dictionaries
        tag_filters: Dictionary of tag key-value pairs to filter by
        
    Returns:
        Filtered list of resources
    """
    if not tag_filters:
        return resources
    
    filtered = []
    
    for resource in resources:
        tags = resource.get('Tags', [])
        tag_dict = {tag.get('Key', ''): tag.get('Value', '') for tag in tags}
        
        # Check if all tag filters match
        matches = all(
            tag_dict.get(key) == value 
            for key, value in tag_filters.items()
        )
        
        if matches:
            filtered.append(resource)
    
    return filtered
