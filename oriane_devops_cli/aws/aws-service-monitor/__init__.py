#!/usr/bin/env python3
"""
AWS Service Monitor Package

A comprehensive monitoring solution for AWS services.
"""

__version__ = '1.0.0'
__author__ = 'AWS Service Monitor'

from .base_monitor import BaseMonitor
from .config import config, Config
from .utils import (
    setup_logging, 
    format_timestamp, 
    output_data,
    output_json,
    output_csv,
    handle_aws_error,
    create_aws_session
)

__all__ = [
    'BaseMonitor',
    'config', 
    'Config',
    'setup_logging',
    'format_timestamp',
    'output_data',
    'output_json', 
    'output_csv',
    'handle_aws_error',
    'create_aws_session'
]
