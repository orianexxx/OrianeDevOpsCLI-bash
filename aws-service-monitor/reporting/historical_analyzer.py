#!/usr/bin/env python3
"""
Historical Data Analyzer for AWS Service Monitor.
Provides trend analysis, historical comparisons, and performance tracking over time.
"""

import json
import sys
import sqlite3
from pathlib import Path
from datetime import datetime, timezone, timedelta
from typing import Dict, List, Any, Optional, Tuple
from dataclasses import dataclass, asdict
from collections import defaultdict
import statistics

# Add parent directory to path for imports
sys.path.insert(0, str(Path(__file__).parent.parent))

from utils import format_timestamp, setup_logging

# Optional imports for advanced analysis
try:
    import pandas as pd
    import numpy as np
    PANDAS_AVAILABLE = True
except ImportError:
    PANDAS_AVAILABLE = False

try:
    import matplotlib.pyplot as plt
    import matplotlib.dates as mdates
    from matplotlib.figure import Figure
    import seaborn as sns
    PLOTTING_AVAILABLE = True
except ImportError:
    PLOTTING_AVAILABLE = False


@dataclass
class HistoricalMetrics:
    """Container for historical metrics."""
    timestamp: str
    success_rate: float
    total_services: int
    successful_services: int
    failed_services: int
    execution_time: float
    service_details: Dict[str, Any]
    cost_estimate: Optional[float] = None
    region_count: Optional[int] = None


@dataclass
class TrendAnalysis:
    """Container for trend analysis results."""
    metric_name: str
    current_value: float
    previous_value: float
    change_percent: float
    trend_direction: str  # 'up', 'down', 'stable'
    significance: str  # 'high', 'medium', 'low'
    time_period: str
    data_points: int


@dataclass
class ComparisonResult:
    """Container for comparison analysis results."""
    baseline_period: str
    comparison_period: str
    improvements: List[str]
    degradations: List[str]
    stable_metrics: List[str]
    overall_health_change: float
    key_insights: List[str]


class HistoricalAnalyzer:
    """Historical data analysis and trend tracking."""
    
    def __init__(self, data_dir: str = "historical_data", db_file: str = "monitoring_history.db"):
        """
        Initialize the historical analyzer.
        
        Args:
            data_dir: Directory for historical data storage
            db_file: SQLite database file for metrics storage
        """
        self.data_dir = Path(data_dir)
        self.data_dir.mkdir(parents=True, exist_ok=True)
        
        self.db_path = self.data_dir / db_file
        self.logger = setup_logging()
        
        # Initialize database
        self._init_database()
    
    def _init_database(self) -> None:
        """Initialize SQLite database for historical metrics."""
        with sqlite3.connect(self.db_path) as conn:
            cursor = conn.cursor()
            
            # Create metrics table
            cursor.execute("""
                CREATE TABLE IF NOT EXISTS monitoring_metrics (
                    id INTEGER PRIMARY KEY AUTOINCREMENT,
                    timestamp TEXT NOT NULL,
                    success_rate REAL NOT NULL,
                    total_services INTEGER NOT NULL,
                    successful_services INTEGER NOT NULL,
                    failed_services INTEGER NOT NULL,
                    execution_time REAL NOT NULL,
                    cost_estimate REAL,
                    region_count INTEGER,
                    raw_data TEXT,
                    created_at DATETIME DEFAULT CURRENT_TIMESTAMP
                )
            """)
            
            # Create service metrics table
            cursor.execute("""
                CREATE TABLE IF NOT EXISTS service_metrics (
                    id INTEGER PRIMARY KEY AUTOINCREMENT,
                    monitoring_id INTEGER,
                    service_name TEXT NOT NULL,
                    status TEXT NOT NULL,
                    error_message TEXT,
                    metrics_data TEXT,
                    timestamp TEXT NOT NULL,
                    FOREIGN KEY (monitoring_id) REFERENCES monitoring_metrics(id)
                )
            """)
            
            # Create indexes
            cursor.execute("""
                CREATE INDEX IF NOT EXISTS idx_timestamp 
                ON monitoring_metrics(timestamp)
            """)
            
            cursor.execute("""
                CREATE INDEX IF NOT EXISTS idx_service_timestamp 
                ON service_metrics(service_name, timestamp)
            """)
            
            conn.commit()
    
    def store_monitoring_data(self, data: Dict[str, Any]) -> int:
        """
        Store monitoring data for historical analysis.
        
        Args:
            data: Complete monitoring results data
            
        Returns:
            Database record ID
        """
        summary = data.get('summary', {})
        orchestrator_info = data.get('orchestrator_info', {})
        service_results = data.get('service_results', {})
        
        # Extract main metrics
        metrics = HistoricalMetrics(
            timestamp=orchestrator_info.get('timestamp', format_timestamp()),
            success_rate=summary.get('success_rate', 0.0),
            total_services=summary.get('total_services', 0),
            successful_services=summary.get('successful_services', 0),
            failed_services=summary.get('failed_services', 0),
            execution_time=summary.get('total_execution_time_seconds', 0.0),
            service_details=service_results,
            region_count=len(orchestrator_info.get('regions_monitored', []))
        )
        
        # Estimate cost if available
        metrics.cost_estimate = self._estimate_cost_from_data(data)
        
        with sqlite3.connect(self.db_path) as conn:
            cursor = conn.cursor()
            
            # Insert main metrics
            cursor.execute("""
                INSERT INTO monitoring_metrics 
                (timestamp, success_rate, total_services, successful_services, 
                 failed_services, execution_time, cost_estimate, region_count, raw_data)
                VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
            """, (
                metrics.timestamp,
                metrics.success_rate,
                metrics.total_services,
                metrics.successful_services,
                metrics.failed_services,
                metrics.execution_time,
                metrics.cost_estimate,
                metrics.region_count,
                json.dumps(data, default=str)
            ))
            
            monitoring_id = cursor.lastrowid
            
            # Insert service metrics
            for service_name, result in service_results.items():
                cursor.execute("""
                    INSERT INTO service_metrics 
                    (monitoring_id, service_name, status, error_message, metrics_data, timestamp)
                    VALUES (?, ?, ?, ?, ?, ?)
                """, (
                    monitoring_id,
                    service_name,
                    'failed' if 'error' in result else 'success',
                    result.get('error_message') if 'error' in result else None,
                    json.dumps(result, default=str),
                    result.get('timestamp', metrics.timestamp)
                ))
            
            conn.commit()
        
        self.logger.info(f"Stored historical metrics with ID: {monitoring_id}")
        return monitoring_id
    
    def get_trend_analysis(self, 
                          metric: str = 'success_rate',
                          days: int = 30,
                          min_data_points: int = 5) -> Optional[TrendAnalysis]:
        """
        Analyze trends for a specific metric over time.
        
        Args:
            metric: Metric to analyze
            days: Number of days to analyze
            min_data_points: Minimum data points required for analysis
            
        Returns:
            Trend analysis results
        """
        cutoff_date = (datetime.now() - timedelta(days=days)).isoformat()
        
        with sqlite3.connect(self.db_path) as conn:
            cursor = conn.cursor()
            
            cursor.execute("""
                SELECT timestamp, {} FROM monitoring_metrics 
                WHERE timestamp >= ? 
                ORDER BY timestamp ASC
            """.format(metric), (cutoff_date,))
            
            results = cursor.fetchall()
        
        if len(results) < min_data_points:
            self.logger.warning(f"Insufficient data points for trend analysis: {len(results)} < {min_data_points}")
            return None
        
        # Extract values and timestamps
        timestamps, values = zip(*results)
        current_value = values[-1]
        
        # Calculate trend
        if len(values) >= 2:
            # Use linear regression for trend if pandas/numpy available
            if PANDAS_AVAILABLE:
                df = pd.DataFrame({'timestamp': timestamps, 'value': values})
                df['timestamp_numeric'] = pd.to_datetime(df['timestamp']).astype(int) / 10**9
                
                correlation = np.corrcoef(df['timestamp_numeric'], df['value'])[0, 1]
                
                if correlation > 0.1:
                    trend_direction = 'up'
                    significance = 'high' if abs(correlation) > 0.7 else 'medium' if abs(correlation) > 0.3 else 'low'
                elif correlation < -0.1:
                    trend_direction = 'down'
                    significance = 'high' if abs(correlation) > 0.7 else 'medium' if abs(correlation) > 0.3 else 'low'
                else:
                    trend_direction = 'stable'
                    significance = 'low'
            else:
                # Simple comparison of recent vs older values
                recent_avg = statistics.mean(values[-min(5, len(values)):])
                older_avg = statistics.mean(values[:min(5, len(values))])
                
                change_percent = ((recent_avg - older_avg) / older_avg * 100) if older_avg != 0 else 0
                
                if change_percent > 5:
                    trend_direction = 'up'
                    significance = 'high' if change_percent > 20 else 'medium'
                elif change_percent < -5:
                    trend_direction = 'down'
                    significance = 'high' if change_percent < -20 else 'medium'
                else:
                    trend_direction = 'stable'
                    significance = 'low'
        
        # Calculate change percentage
        if len(values) >= 2:
            previous_value = values[-2]
            change_percent = ((current_value - previous_value) / previous_value * 100) if previous_value != 0 else 0
        else:
            previous_value = current_value
            change_percent = 0
        
        return TrendAnalysis(
            metric_name=metric,
            current_value=current_value,
            previous_value=previous_value,
            change_percent=change_percent,
            trend_direction=trend_direction,
            significance=significance,
            time_period=f"{days} days",
            data_points=len(results)
        )
    
    def compare_periods(self, 
                       baseline_days: int = 30,
                       comparison_days: int = 7) -> ComparisonResult:
        """
        Compare metrics between two time periods.
        
        Args:
            baseline_days: Days for baseline period (older)
            comparison_days: Days for comparison period (recent)
            
        Returns:
            Comparison analysis results
        """
        now = datetime.now()
        comparison_start = (now - timedelta(days=comparison_days)).isoformat()
        baseline_start = (now - timedelta(days=baseline_days + comparison_days)).isoformat()
        baseline_end = (now - timedelta(days=comparison_days)).isoformat()
        
        with sqlite3.connect(self.db_path) as conn:
            cursor = conn.cursor()
            
            # Get baseline period data
            cursor.execute("""
                SELECT success_rate, execution_time, failed_services 
                FROM monitoring_metrics 
                WHERE timestamp >= ? AND timestamp < ?
            """, (baseline_start, baseline_end))
            baseline_data = cursor.fetchall()
            
            # Get comparison period data
            cursor.execute("""
                SELECT success_rate, execution_time, failed_services 
                FROM monitoring_metrics 
                WHERE timestamp >= ?
            """, (comparison_start,))
            comparison_data = cursor.fetchall()
        
        if not baseline_data or not comparison_data:
            self.logger.warning("Insufficient data for period comparison")
            return ComparisonResult(
                baseline_period=f"Last {baseline_days} days",
                comparison_period=f"Last {comparison_days} days",
                improvements=[],
                degradations=[],
                stable_metrics=[],
                overall_health_change=0,
                key_insights=["Insufficient historical data for comparison"]
            )
        
        # Calculate averages
        baseline_avg = {
            'success_rate': statistics.mean([x[0] for x in baseline_data]),
            'execution_time': statistics.mean([x[1] for x in baseline_data]),
            'failed_services': statistics.mean([x[2] for x in baseline_data])
        }
        
        comparison_avg = {
            'success_rate': statistics.mean([x[0] for x in comparison_data]),
            'execution_time': statistics.mean([x[1] for x in comparison_data]),
            'failed_services': statistics.mean([x[2] for x in comparison_data])
        }
        
        # Analyze changes
        improvements = []
        degradations = []
        stable_metrics = []
        
        # Success rate analysis
        success_rate_change = comparison_avg['success_rate'] - baseline_avg['success_rate']
        if success_rate_change > 2:
            improvements.append(f"Success rate improved by {success_rate_change:.1f}%")
        elif success_rate_change < -2:
            degradations.append(f"Success rate decreased by {abs(success_rate_change):.1f}%")
        else:
            stable_metrics.append("Success rate remained stable")
        
        # Execution time analysis
        exec_time_change = ((comparison_avg['execution_time'] - baseline_avg['execution_time']) 
                           / baseline_avg['execution_time'] * 100) if baseline_avg['execution_time'] > 0 else 0
        if exec_time_change < -10:
            improvements.append(f"Execution time improved by {abs(exec_time_change):.1f}%")
        elif exec_time_change > 10:
            degradations.append(f"Execution time worsened by {exec_time_change:.1f}%")
        else:
            stable_metrics.append("Execution time remained stable")
        
        # Failed services analysis
        failed_services_change = comparison_avg['failed_services'] - baseline_avg['failed_services']
        if failed_services_change < -0.5:
            improvements.append(f"Average failed services decreased by {abs(failed_services_change):.1f}")
        elif failed_services_change > 0.5:
            degradations.append(f"Average failed services increased by {failed_services_change:.1f}")
        else:
            stable_metrics.append("Failed services count remained stable")
        
        # Generate insights
        key_insights = []
        if len(improvements) > len(degradations):
            key_insights.append("Overall system performance has improved")
        elif len(degradations) > len(improvements):
            key_insights.append("System performance shows concerning trends")
        else:
            key_insights.append("System performance has remained relatively stable")
        
        if comparison_avg['success_rate'] > 95:
            key_insights.append("System maintains excellent health metrics")
        elif comparison_avg['success_rate'] < 80:
            key_insights.append("System health metrics require attention")
        
        return ComparisonResult(
            baseline_period=f"{baseline_days} days ago",
            comparison_period=f"Last {comparison_days} days",
            improvements=improvements,
            degradations=degradations,
            stable_metrics=stable_metrics,
            overall_health_change=success_rate_change,
            key_insights=key_insights
        )
    
    def get_service_reliability_history(self, 
                                       service_name: str, 
                                       days: int = 30) -> Dict[str, Any]:
        """
        Get reliability history for a specific service.
        
        Args:
            service_name: Name of the service to analyze
            days: Number of days to analyze
            
        Returns:
            Service reliability analysis
        """
        cutoff_date = (datetime.now() - timedelta(days=days)).isoformat()
        
        with sqlite3.connect(self.db_path) as conn:
            cursor = conn.cursor()
            
            cursor.execute("""
                SELECT timestamp, status, error_message 
                FROM service_metrics 
                WHERE service_name = ? AND timestamp >= ?
                ORDER BY timestamp ASC
            """, (service_name, cutoff_date))
            
            results = cursor.fetchall()
        
        if not results:
            return {
                'service_name': service_name,
                'reliability_score': 0,
                'total_checks': 0,
                'successful_checks': 0,
                'failed_checks': 0,
                'error_patterns': [],
                'availability_trend': 'unknown'
            }
        
        # Calculate reliability metrics
        total_checks = len(results)
        successful_checks = len([r for r in results if r[1] == 'success'])
        failed_checks = total_checks - successful_checks
        reliability_score = (successful_checks / total_checks) * 100 if total_checks > 0 else 0
        
        # Analyze error patterns
        error_messages = [r[2] for r in results if r[2] is not None]
        error_patterns = []
        
        if error_messages:
            error_counts = defaultdict(int)
            for error in error_messages:
                # Simplify error message for pattern matching
                simplified_error = error.split(':')[0] if ':' in error else error
                error_counts[simplified_error] += 1
            
            # Get top error patterns
            error_patterns = [
                {'error': error, 'count': count, 'percentage': (count / len(error_messages)) * 100}
                for error, count in sorted(error_counts.items(), key=lambda x: x[1], reverse=True)[:5]
            ]
        
        # Determine availability trend
        if len(results) >= 10:
            # Split into first and second half to compare
            mid_point = len(results) // 2
            first_half_success = len([r for r in results[:mid_point] if r[1] == 'success'])
            second_half_success = len([r for r in results[mid_point:] if r[1] == 'success'])
            
            first_half_rate = (first_half_success / mid_point) * 100
            second_half_rate = (second_half_success / (len(results) - mid_point)) * 100
            
            if second_half_rate > first_half_rate + 10:
                availability_trend = 'improving'
            elif second_half_rate < first_half_rate - 10:
                availability_trend = 'degrading'
            else:
                availability_trend = 'stable'
        else:
            availability_trend = 'insufficient_data'
        
        return {
            'service_name': service_name,
            'reliability_score': reliability_score,
            'total_checks': total_checks,
            'successful_checks': successful_checks,
            'failed_checks': failed_checks,
            'error_patterns': error_patterns,
            'availability_trend': availability_trend,
            'analysis_period': f"{days} days",
            'data_quality': 'good' if total_checks >= 10 else 'limited'
        }
    
    def generate_historical_report(self, days: int = 30) -> Dict[str, Any]:
        """
        Generate comprehensive historical analysis report.
        
        Args:
            days: Number of days to analyze
            
        Returns:
            Complete historical analysis report
        """
        self.logger.info(f"Generating historical report for last {days} days")
        
        # Get overall trends
        success_rate_trend = self.get_trend_analysis('success_rate', days)
        execution_time_trend = self.get_trend_analysis('execution_time', days)
        
        # Get period comparison
        comparison = self.compare_periods(baseline_days=days, comparison_days=min(7, days//4))
        
        # Get service reliability for all services
        service_reliability = {}
        with sqlite3.connect(self.db_path) as conn:
            cursor = conn.cursor()
            cursor.execute("SELECT DISTINCT service_name FROM service_metrics")
            services = [row[0] for row in cursor.fetchall()]
            
            for service in services:
                service_reliability[service] = self.get_service_reliability_history(service, days)
        
        # Get summary statistics
        summary_stats = self._get_summary_statistics(days)
        
        # Generate insights
        insights = self._generate_insights(
            success_rate_trend, 
            execution_time_trend, 
            comparison, 
            service_reliability,
            summary_stats
        )
        
        return {
            'report_metadata': {
                'generated_at': format_timestamp(),
                'analysis_period_days': days,
                'data_quality': 'good' if summary_stats['total_data_points'] >= 10 else 'limited'
            },
            'summary_statistics': summary_stats,
            'trend_analysis': {
                'success_rate': asdict(success_rate_trend) if success_rate_trend else None,
                'execution_time': asdict(execution_time_trend) if execution_time_trend else None
            },
            'period_comparison': asdict(comparison),
            'service_reliability': service_reliability,
            'key_insights': insights,
            'recommendations': self._generate_recommendations(insights, service_reliability)
        }
    
    def export_historical_data(self, 
                              days: int = 90,
                              format_type: str = 'json',
                              output_file: Optional[str] = None) -> str:
        """
        Export historical data for external analysis.
        
        Args:
            days: Number of days to export
            format_type: Export format ('json', 'csv')
            output_file: Optional output file path
            
        Returns:
            Path to exported file
        """
        cutoff_date = (datetime.now() - timedelta(days=days)).isoformat()
        
        with sqlite3.connect(self.db_path) as conn:
            if format_type.lower() == 'csv':
                # Export as CSV
                if PANDAS_AVAILABLE:
                    df = pd.read_sql_query("""
                        SELECT timestamp, success_rate, total_services, successful_services,
                               failed_services, execution_time, cost_estimate, region_count
                        FROM monitoring_metrics 
                        WHERE timestamp >= ?
                        ORDER BY timestamp ASC
                    """, conn, params=[cutoff_date])
                    
                    if output_file is None:
                        output_file = self.data_dir / f"historical_data_{datetime.now().strftime('%Y%m%d_%H%M%S')}.csv"
                    
                    df.to_csv(output_file, index=False)
                else:
                    raise ImportError("Pandas is required for CSV export")
            else:
                # Export as JSON
                cursor = conn.cursor()
                cursor.execute("""
                    SELECT * FROM monitoring_metrics 
                    WHERE timestamp >= ?
                    ORDER BY timestamp ASC
                """, (cutoff_date,))
                
                columns = [description[0] for description in cursor.description]
                data = []
                
                for row in cursor.fetchall():
                    data.append(dict(zip(columns, row)))
                
                if output_file is None:
                    output_file = self.data_dir / f"historical_data_{datetime.now().strftime('%Y%m%d_%H%M%S')}.json"
                
                with open(output_file, 'w') as f:
                    json.dump(data, f, indent=2, default=str)
        
        self.logger.info(f"Historical data exported to: {output_file}")
        return str(output_file)
    
    def cleanup_old_data(self, retention_days: int = 365) -> int:
        """
        Clean up old historical data beyond retention period.
        
        Args:
            retention_days: Days to retain data
            
        Returns:
            Number of records deleted
        """
        cutoff_date = (datetime.now() - timedelta(days=retention_days)).isoformat()
        
        with sqlite3.connect(self.db_path) as conn:
            cursor = conn.cursor()
            
            # Delete old service metrics
            cursor.execute("""
                DELETE FROM service_metrics 
                WHERE monitoring_id IN (
                    SELECT id FROM monitoring_metrics 
                    WHERE timestamp < ?
                )
            """, (cutoff_date,))
            
            service_deleted = cursor.rowcount
            
            # Delete old monitoring metrics
            cursor.execute("""
                DELETE FROM monitoring_metrics 
                WHERE timestamp < ?
            """, (cutoff_date,))
            
            metrics_deleted = cursor.rowcount
            
            # Vacuum database to reclaim space
            cursor.execute("VACUUM")
            
            conn.commit()
        
        total_deleted = service_deleted + metrics_deleted
        self.logger.info(f"Cleaned up {total_deleted} old records older than {retention_days} days")
        
        return total_deleted
    
    def _estimate_cost_from_data(self, data: Dict[str, Any]) -> Optional[float]:
        """Estimate cost from monitoring data."""
        # Placeholder cost estimation - in reality would integrate with AWS Cost Explorer
        service_results = data.get('service_results', {})
        
        service_costs = {
            'lambda': 15.50,
            'ec2': 45.20,
            'ecs': 32.80,
            'dynamodb': 18.90,
            'sqs': 5.40,
            'vpc': 12.30,
            'route53': 8.70
        }
        
        total_cost = 0.0
        for service_name, result in service_results.items():
            if 'error' not in result:
                total_cost += service_costs.get(service_name, 10.0)
        
        return total_cost if total_cost > 0 else None
    
    def _get_summary_statistics(self, days: int) -> Dict[str, Any]:
        """Get summary statistics for the analysis period."""
        cutoff_date = (datetime.now() - timedelta(days=days)).isoformat()
        
        with sqlite3.connect(self.db_path) as conn:
            cursor = conn.cursor()
            
            cursor.execute("""
                SELECT 
                    COUNT(*) as total_data_points,
                    AVG(success_rate) as avg_success_rate,
                    MIN(success_rate) as min_success_rate,
                    MAX(success_rate) as max_success_rate,
                    AVG(execution_time) as avg_execution_time,
                    SUM(failed_services) as total_failed_checks,
                    AVG(cost_estimate) as avg_cost_estimate
                FROM monitoring_metrics 
                WHERE timestamp >= ?
            """, (cutoff_date,))
            
            result = cursor.fetchone()
        
        return {
            'total_data_points': result[0] or 0,
            'avg_success_rate': result[1] or 0,
            'min_success_rate': result[2] or 0,
            'max_success_rate': result[3] or 0,
            'avg_execution_time': result[4] or 0,
            'total_failed_checks': result[5] or 0,
            'avg_cost_estimate': result[6] or 0
        }
    
    def _generate_insights(self, 
                          success_trend: Optional[TrendAnalysis],
                          execution_trend: Optional[TrendAnalysis],
                          comparison: ComparisonResult,
                          service_reliability: Dict[str, Any],
                          summary_stats: Dict[str, Any]) -> List[str]:
        """Generate key insights from analysis."""
        insights = []
        
        # Overall health insights
        if summary_stats['avg_success_rate'] > 98:
            insights.append("System demonstrates exceptional reliability with >98% success rate")
        elif summary_stats['avg_success_rate'] > 95:
            insights.append("System shows strong reliability metrics")
        elif summary_stats['avg_success_rate'] < 85:
            insights.append("System reliability is below acceptable thresholds (<85%)")
        
        # Trend insights
        if success_trend and success_trend.trend_direction == 'up' and success_trend.significance == 'high':
            insights.append("Success rate shows strong positive trend - system health is improving")
        elif success_trend and success_trend.trend_direction == 'down' and success_trend.significance == 'high':
            insights.append("Success rate shows concerning downward trend - requires attention")
        
        if execution_trend and execution_trend.trend_direction == 'down' and execution_trend.significance == 'high':
            insights.append("Execution times are improving - monitoring efficiency is increasing")
        elif execution_trend and execution_trend.trend_direction == 'up' and execution_trend.significance == 'high':
            insights.append("Execution times are increasing - may indicate performance issues")
        
        # Service-specific insights
        unreliable_services = [
            service for service, data in service_reliability.items()
            if data['reliability_score'] < 90 and data['total_checks'] >= 5
        ]
        
        if unreliable_services:
            insights.append(f"Services requiring attention: {', '.join(unreliable_services[:3])}")
        
        improving_services = [
            service for service, data in service_reliability.items()
            if data['availability_trend'] == 'improving'
        ]
        
        if improving_services:
            insights.append(f"Improving services: {', '.join(improving_services[:3])}")
        
        # Period comparison insights
        if len(comparison.improvements) > len(comparison.degradations):
            insights.append("Recent performance improvements outweigh any degradations")
        elif len(comparison.degradations) > len(comparison.improvements):
            insights.append("Recent performance shows more degradations than improvements")
        
        return insights
    
    def _generate_recommendations(self, 
                                insights: List[str],
                                service_reliability: Dict[str, Any]) -> List[str]:
        """Generate actionable recommendations."""
        recommendations = []
        
        # Find services with low reliability
        problematic_services = [
            service for service, data in service_reliability.items()
            if data['reliability_score'] < 85 and data['total_checks'] >= 5
        ]
        
        if problematic_services:
            recommendations.append(
                f"Investigate and resolve issues with {', '.join(problematic_services[:3])} services"
            )
        
        # Find services with high error rates
        high_error_services = [
            service for service, data in service_reliability.items()
            if data['failed_checks'] > data['total_checks'] * 0.2 and data['total_checks'] >= 10
        ]
        
        if high_error_services:
            recommendations.append(
                f"Review error patterns and implement fixes for {', '.join(high_error_services[:3])}"
            )
        
        # General recommendations based on patterns
        recommendations.extend([
            "Consider implementing automated remediation for common failure patterns",
            "Set up proactive monitoring alerts for early issue detection",
            "Regular review of historical trends to identify optimization opportunities",
            "Document and analyze recurring issues to prevent future occurrences"
        ])
        
        return recommendations
