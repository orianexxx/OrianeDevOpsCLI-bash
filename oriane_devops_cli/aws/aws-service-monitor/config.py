#!/usr/bin/env python3
"""
Configuration module for AWS Service Monitor.
Loads configuration from environment variables and .env files.
"""

import os
from typing import Optional, Dict, Any
from pathlib import Path


class Config:
    """Configuration class to manage environment variables and settings."""
    
    def __init__(self, env_file: Optional[str] = None):
        """
        Initialize configuration.
        
        Args:
            env_file: Optional path to .env file. If None, looks for .env in project root.
        """
        self._config = {}
        self._load_env_file(env_file)
        self._load_defaults()
    
    def _load_env_file(self, env_file: Optional[str] = None) -> None:
        """Load environment variables from .env file."""
        if env_file is None:
            # Look for .env file in project root (parent of aws-service-monitor)
            current_dir = Path(__file__).parent
            env_file = current_dir.parent / ".env"
        else:
            env_file = Path(env_file)
        
        if env_file.exists():
            with open(env_file, 'r') as f:
                for line in f:
                    line = line.strip()
                    if line and not line.startswith('#') and '=' in line:
                        key, value = line.split('=', 1)
                        # Only set if not already in environment
                        if key not in os.environ:
                            os.environ[key] = value
    
    def _load_defaults(self) -> None:
        """Load default configuration values."""
        self._config = {
            # AWS Configuration
            'AWS_REGION': os.getenv('AWS_REGION', 'us-east-1'),
            'AWS_PROFILE': os.getenv('AWS_PROFILE', 'default'),
            'AWS_ACCESS_KEY_ID': os.getenv('AWS_ACCESS_KEY_ID'),
            'AWS_SECRET_ACCESS_KEY': os.getenv('AWS_SECRET_ACCESS_KEY'),
            'AWS_SESSION_TOKEN': os.getenv('AWS_SESSION_TOKEN'),
            
            # Project Configuration
            'PROJECT_NAME': os.getenv('PROJECT_NAME', 'AWS-Service-Monitor'),
            'PROJECT_VERSION': os.getenv('PROJECT_VERSION', '1.0.0'),
            
            # Debug Configuration
            'DEBUG': os.getenv('DEBUG', 'false').lower() == 'true',
            'VERBOSE': os.getenv('VERBOSE', 'false').lower() == 'true',
            
            # Output Configuration
            'OUTPUT_FORMAT': os.getenv('OUTPUT_FORMAT', 'json').lower(),
            'OUTPUT_FILE': os.getenv('OUTPUT_FILE'),
            'LOG_LEVEL': os.getenv('LOG_LEVEL', 'INFO').upper(),
            
            # Monitoring Configuration
            'MONITORING_INTERVAL': int(os.getenv('MONITORING_INTERVAL', '300')),  # 5 minutes
            'MAX_RETRIES': int(os.getenv('MAX_RETRIES', '3')),
            'TIMEOUT': int(os.getenv('TIMEOUT', '30')),
            
            # Alert Configuration
            'ALERT_THRESHOLD': float(os.getenv('ALERT_THRESHOLD', '80.0')),
            'ALERT_EMAIL': os.getenv('ALERT_EMAIL'),
            'ALERT_SNS_TOPIC': os.getenv('ALERT_SNS_TOPIC'),
        }
    
    def get(self, key: str, default: Any = None) -> Any:
        """Get configuration value."""
        return self._config.get(key, default)
    
    def set(self, key: str, value: Any) -> None:
        """Set configuration value."""
        self._config[key] = value
    
    def get_aws_config(self) -> Dict[str, Any]:
        """Get AWS-specific configuration."""
        aws_config = {
            'region_name': self.get('AWS_REGION')
        }
        
        # Add credentials if provided
        if self.get('AWS_ACCESS_KEY_ID'):
            aws_config['aws_access_key_id'] = self.get('AWS_ACCESS_KEY_ID')
        
        if self.get('AWS_SECRET_ACCESS_KEY'):
            aws_config['aws_secret_access_key'] = self.get('AWS_SECRET_ACCESS_KEY')
        
        if self.get('AWS_SESSION_TOKEN'):
            aws_config['aws_session_token'] = self.get('AWS_SESSION_TOKEN')
        
        return aws_config
    
    def is_debug(self) -> bool:
        """Check if debug mode is enabled."""
        return self.get('DEBUG', False)
    
    def is_verbose(self) -> bool:
        """Check if verbose mode is enabled."""
        return self.get('VERBOSE', False)
    
    def get_output_format(self) -> str:
        """Get output format (json or csv)."""
        return self.get('OUTPUT_FORMAT', 'json')
    
    def validate_aws_config(self) -> bool:
        """Validate AWS configuration."""
        region = self.get('AWS_REGION')
        if not region:
            return False
        
        # Check if credentials are available (either via env vars, profile, or IAM role)
        has_credentials = (
            self.get('AWS_ACCESS_KEY_ID') and self.get('AWS_SECRET_ACCESS_KEY')
        ) or self.get('AWS_PROFILE') != 'default'
        
        return has_credentials
    
    def __repr__(self) -> str:
        """String representation of config (without sensitive data)."""
        safe_config = {k: v for k, v in self._config.items() 
                      if not any(sensitive in k.lower() for sensitive in ['key', 'secret', 'token', 'password'])}
        return f"Config({safe_config})"


# Global configuration instance
config = Config()
