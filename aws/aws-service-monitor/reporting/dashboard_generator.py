#!/usr/bin/env python3
"""
Enhanced HTML Dashboard Generator for AWS Service Monitor.
Creates interactive dashboards with cost analysis, charts, and advanced reporting features.
"""

import json
import os
import sys
from pathlib import Path
from datetime import datetime, timezone, timedelta
from typing import Dict, List, Any, Optional
import base64

# Add parent directory to path for imports
sys.path.insert(0, str(Path(__file__).parent.parent))

from utils import format_timestamp, bytes_to_human_readable, safe_get


class DashboardGenerator:
    """Enhanced HTML dashboard generator with advanced features."""
    
    def __init__(self, output_dir: str = "reports"):
        """
        Initialize the dashboard generator.
        
        Args:
            output_dir: Directory to save generated dashboards
        """
        self.output_dir = Path(output_dir)
        self.output_dir.mkdir(parents=True, exist_ok=True)
        self.cost_data = {}
        
    def generate_dashboard(self, 
                          data: Dict[str, Any], 
                          template_type: str = "comprehensive",
                          title: str = "AWS Service Monitor Dashboard",
                          include_cost_analysis: bool = True,
                          include_charts: bool = True) -> str:
        """
        Generate enhanced HTML dashboard.
        
        Args:
            data: Monitoring data
            template_type: Dashboard template type
            title: Dashboard title
            include_cost_analysis: Whether to include cost analysis
            include_charts: Whether to include interactive charts
            
        Returns:
            Path to generated HTML file
        """
        timestamp = datetime.now().strftime('%Y%m%d_%H%M%S')
        output_file = self.output_dir / f"aws_dashboard_{timestamp}.html"
        
        html_content = self._generate_html_content(
            data, template_type, title, include_cost_analysis, include_charts
        )
        
        with open(output_file, 'w', encoding='utf-8') as f:
            f.write(html_content)
        
        return str(output_file)
    
    def _generate_html_content(self, 
                              data: Dict[str, Any], 
                              template_type: str,
                              title: str,
                              include_cost_analysis: bool,
                              include_charts: bool) -> str:
        """Generate complete HTML content."""
        
        html_head = self._generate_html_head(title)
        html_body = self._generate_html_body(
            data, template_type, title, include_cost_analysis, include_charts
        )
        
        return f"""<!DOCTYPE html>
<html lang="en">
{html_head}
{html_body}
</html>"""
    
    def _generate_html_head(self, title: str) -> str:
        """Generate HTML head section with CSS and JavaScript."""
        return f"""<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>{title}</title>
    <script src="https://cdn.jsdelivr.net/npm/chart.js"></script>
    <style>
        :root {{
            --primary-color: #2563eb;
            --success-color: #10b981;
            --warning-color: #f59e0b;
            --danger-color: #ef4444;
            --secondary-color: #6b7280;
            --bg-color: #f8fafc;
            --card-bg: #ffffff;
            --text-primary: #111827;
            --text-secondary: #6b7280;
            --border-color: #e5e7eb;
        }}
        
        * {{
            margin: 0;
            padding: 0;
            box-sizing: border-box;
        }}
        
        body {{
            font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, Oxygen, Ubuntu, Cantarell, sans-serif;
            background-color: var(--bg-color);
            color: var(--text-primary);
            line-height: 1.6;
        }}
        
        .container {{
            max-width: 1400px;
            margin: 0 auto;
            padding: 20px;
        }}
        
        .header {{
            background: linear-gradient(135deg, var(--primary-color), #1d4ed8);
            color: white;
            padding: 30px;
            border-radius: 12px;
            margin-bottom: 30px;
            box-shadow: 0 4px 6px -1px rgba(0, 0, 0, 0.1);
        }}
        
        .header h1 {{
            font-size: 2.5rem;
            font-weight: 700;
            margin-bottom: 10px;
        }}
        
        .header .meta {{
            opacity: 0.9;
            display: grid;
            grid-template-columns: repeat(auto-fit, minmax(200px, 1fr));
            gap: 20px;
            margin-top: 20px;
        }}
        
        .meta-item {{
            display: flex;
            align-items: center;
            gap: 8px;
        }}
        
        .meta-item svg {{
            width: 16px;
            height: 16px;
        }}
        
        .dashboard-grid {{
            display: grid;
            grid-template-columns: repeat(auto-fit, minmax(280px, 1fr));
            gap: 24px;
            margin-bottom: 30px;
        }}
        
        .metric-card {{
            background: var(--card-bg);
            padding: 24px;
            border-radius: 12px;
            box-shadow: 0 1px 3px rgba(0, 0, 0, 0.1);
            border: 1px solid var(--border-color);
            transition: transform 0.2s ease, box-shadow 0.2s ease;
        }}
        
        .metric-card:hover {{
            transform: translateY(-2px);
            box-shadow: 0 4px 12px rgba(0, 0, 0, 0.15);
        }}
        
        .metric-value {{
            font-size: 2.5rem;
            font-weight: 700;
            line-height: 1.1;
            margin-bottom: 8px;
        }}
        
        .metric-label {{
            color: var(--text-secondary);
            font-size: 0.9rem;
            text-transform: uppercase;
            letter-spacing: 0.05em;
            font-weight: 500;
        }}
        
        .metric-change {{
            font-size: 0.8rem;
            margin-top: 4px;
            padding: 2px 8px;
            border-radius: 4px;
            font-weight: 500;
        }}
        
        .change-positive {{ background: #dcfce7; color: #15803d; }}
        .change-negative {{ background: #fee2e2; color: #dc2626; }}
        .change-neutral {{ background: #f3f4f6; color: var(--text-secondary); }}
        
        .success {{ color: var(--success-color); }}
        .warning {{ color: var(--warning-color); }}
        .danger {{ color: var(--danger-color); }}
        
        .card {{
            background: var(--card-bg);
            border-radius: 12px;
            box-shadow: 0 1px 3px rgba(0, 0, 0, 0.1);
            border: 1px solid var(--border-color);
            margin-bottom: 24px;
            overflow: hidden;
        }}
        
        .card-header {{
            padding: 20px 24px;
            border-bottom: 1px solid var(--border-color);
            background: #f9fafb;
        }}
        
        .card-title {{
            font-size: 1.25rem;
            font-weight: 600;
            display: flex;
            align-items: center;
            gap: 8px;
        }}
        
        .card-content {{
            padding: 24px;
        }}
        
        .chart-container {{
            position: relative;
            height: 300px;
            margin: 20px 0;
        }}
        
        .service-grid {{
            display: grid;
            grid-template-columns: repeat(auto-fit, minmax(300px, 1fr));
            gap: 20px;
            margin-top: 24px;
        }}
        
        .service-card {{
            background: var(--card-bg);
            border-radius: 8px;
            border: 1px solid var(--border-color);
            overflow: hidden;
        }}
        
        .service-header {{
            padding: 16px 20px;
            background: #f9fafb;
            display: flex;
            justify-content: between;
            align-items: center;
        }}
        
        .service-status {{
            padding: 4px 8px;
            border-radius: 4px;
            font-size: 0.8rem;
            font-weight: 500;
        }}
        
        .status-success {{ background: #dcfce7; color: #15803d; }}
        .status-error {{ background: #fee2e2; color: #dc2626; }}
        .status-warning {{ background: #fef3c7; color: #d97706; }}
        
        .service-content {{
            padding: 20px;
        }}
        
        .cost-section {{
            background: linear-gradient(135deg, #10b981, #059669);
            color: white;
            padding: 24px;
            border-radius: 12px;
            margin-bottom: 24px;
        }}
        
        .cost-grid {{
            display: grid;
            grid-template-columns: repeat(auto-fit, minmax(200px, 1fr));
            gap: 20px;
            margin-top: 20px;
        }}
        
        .cost-item {{
            text-align: center;
        }}
        
        .cost-value {{
            font-size: 2rem;
            font-weight: 700;
            margin-bottom: 4px;
        }}
        
        .cost-label {{
            opacity: 0.9;
            font-size: 0.9rem;
        }}
        
        .alert-section {{
            background: #fef3c7;
            border: 1px solid #f59e0b;
            border-radius: 8px;
            padding: 16px 20px;
            margin: 20px 0;
        }}
        
        .alert-title {{
            color: #92400e;
            font-weight: 600;
            margin-bottom: 8px;
        }}
        
        .alert-list {{
            list-style: none;
        }}
        
        .alert-item {{
            color: #92400e;
            padding: 4px 0;
            display: flex;
            align-items: center;
            gap: 8px;
        }}
        
        .btn {{
            display: inline-flex;
            align-items: center;
            gap: 8px;
            padding: 8px 16px;
            border-radius: 6px;
            font-size: 0.9rem;
            font-weight: 500;
            text-decoration: none;
            border: none;
            cursor: pointer;
            transition: all 0.2s ease;
        }}
        
        .btn-primary {{
            background: var(--primary-color);
            color: white;
        }}
        
        .btn-primary:hover {{
            background: #1d4ed8;
        }}
        
        .btn-secondary {{
            background: #f3f4f6;
            color: var(--text-primary);
        }}
        
        .btn-secondary:hover {{
            background: #e5e7eb;
        }}
        
        .tabs {{
            display: flex;
            border-bottom: 1px solid var(--border-color);
            margin-bottom: 24px;
        }}
        
        .tab {{
            padding: 12px 24px;
            background: none;
            border: none;
            cursor: pointer;
            color: var(--text-secondary);
            font-weight: 500;
            transition: all 0.2s ease;
        }}
        
        .tab.active {{
            color: var(--primary-color);
            border-bottom: 2px solid var(--primary-color);
        }}
        
        .tab-content {{
            display: none;
        }}
        
        .tab-content.active {{
            display: block;
        }}
        
        .progress-bar {{
            width: 100%;
            height: 8px;
            background: #e5e7eb;
            border-radius: 4px;
            overflow: hidden;
            margin: 8px 0;
        }}
        
        .progress-fill {{
            height: 100%;
            border-radius: 4px;
            transition: width 0.3s ease;
        }}
        
        .json-viewer {{
            background: #f8f9fa;
            border: 1px solid var(--border-color);
            border-radius: 6px;
            padding: 16px;
            overflow-x: auto;
            font-family: 'Monaco', 'Consolas', monospace;
            font-size: 0.85rem;
            line-height: 1.4;
            max-height: 400px;
        }}
        
        .expandable {{
            cursor: pointer;
            user-select: none;
        }}
        
        .expandable:hover {{
            background: #f3f4f6;
        }}
        
        @media (max-width: 768px) {{
            .dashboard-grid {{
                grid-template-columns: 1fr;
            }}
            
            .service-grid {{
                grid-template-columns: 1fr;
            }}
            
            .header h1 {{
                font-size: 2rem;
            }}
            
            .container {{
                padding: 16px;
            }}
        }}
        
        .loading {{
            display: inline-block;
            width: 20px;
            height: 20px;
            border: 3px solid #f3f3f3;
            border-radius: 50%;
            border-top-color: var(--primary-color);
            animation: spin 1s ease-in-out infinite;
        }}
        
        @keyframes spin {{
            to {{ transform: rotate(360deg); }}
        }}
        
        .tooltip {{
            position: relative;
            cursor: help;
        }}
        
        .tooltip:hover::after {{
            content: attr(data-tooltip);
            position: absolute;
            bottom: 100%;
            left: 50%;
            transform: translateX(-50%);
            background: rgba(0, 0, 0, 0.9);
            color: white;
            padding: 8px 12px;
            border-radius: 4px;
            font-size: 0.8rem;
            white-space: nowrap;
            z-index: 1000;
        }}
    </style>
</head>"""
    
    def _generate_html_body(self, 
                           data: Dict[str, Any], 
                           template_type: str,
                           title: str,
                           include_cost_analysis: bool,
                           include_charts: bool) -> str:
        """Generate HTML body content."""
        
        orchestrator_info = data.get('orchestrator_info', {})
        summary = data.get('summary', {})
        service_results = data.get('service_results', {})
        
        # Generate cost analysis if enabled
        cost_analysis = ""
        if include_cost_analysis:
            cost_analysis = self._generate_cost_analysis(data)
        
        # Generate charts if enabled
        charts_section = ""
        if include_charts:
            charts_section = self._generate_charts_section(data)
        
        # Generate alerts section
        alerts_section = self._generate_alerts_section(data)
        
        # Generate services section
        services_section = self._generate_services_section(service_results)
        
        body = f"""<body>
    <div class="container">
        <header class="header">
            <h1>{title}</h1>
            <div class="meta">
                <div class="meta-item">
                    <svg fill="currentColor" viewBox="0 0 20 20">
                        <path fill-rule="evenodd" d="M6 2a1 1 0 00-1 1v1H4a2 2 0 00-2 2v10a2 2 0 002 2h12a2 2 0 002-2V6a2 2 0 00-2-2h-1V3a1 1 0 10-2 0v1H7V3a1 1 0 00-1-1zm0 5a1 1 0 000 2h8a1 1 0 100-2H6z" clip-rule="evenodd"></path>
                    </svg>
                    <span>Generated: {orchestrator_info.get('timestamp', 'Unknown')}</span>
                </div>
                <div class="meta-item">
                    <svg fill="currentColor" viewBox="0 0 20 20">
                        <path fill-rule="evenodd" d="M4.083 9h1.946c.089-1.546.383-2.97.837-4.118A6.004 6.004 0 004.083 9zM10 2a8 8 0 100 16 8 8 0 000-16zm0 2c-.076 0-.232.032-.465.262-.238.234-.497.623-.737 1.182-.389.907-.673 2.142-.766 3.556h3.936c-.093-1.414-.377-2.649-.766-3.556-.24-.56-.5-.948-.737-1.182C10.232 4.032 10.076 4 10 4zm3.971 5c-.089-1.546-.383-2.97-.837-4.118A6.004 6.004 0 0115.917 9h-1.946zm-2.003 2H8.032c.093 1.414.377 2.649.766 3.556.24.56.5.948.737 1.182.233.23.389.262.465.262.076 0 .232-.032.465-.262.238-.234.498-.623.737-1.182.389-.907.673-2.142.766-3.556zm1.166 4.118c.454-1.147.748-2.572.837-4.118h1.946a6.004 6.004 0 01-2.783 4.118zm-6.268 0C6.412 13.97 6.118 12.546 6.03 11H4.083a6.004 6.004 0 002.783 4.118z" clip-rule="evenodd"></path>
                    </svg>
                    <span>Regions: {', '.join(orchestrator_info.get('regions_monitored', []))}</span>
                </div>
                <div class="meta-item">
                    <svg fill="currentColor" viewBox="0 0 20 20">
                        <path fill-rule="evenodd" d="M10 9a3 3 0 100-6 3 3 0 000 6zm-7 9a7 7 0 1114 0H3z" clip-rule="evenodd"></path>
                    </svg>
                    <span>Profile: {orchestrator_info.get('profile_used', 'default')}</span>
                </div>
                <div class="meta-item">
                    <svg fill="currentColor" viewBox="0 0 20 20">
                        <path fill-rule="evenodd" d="M3 4a1 1 0 011-1h12a1 1 0 011 1v2a1 1 0 01-1 1H4a1 1 0 01-1-1V4zM3 10a1 1 0 011-1h6a1 1 0 011 1v6a1 1 0 01-1 1H4a1 1 0 01-1-1v-6zM14 9a1 1 0 00-1 1v6a1 1 0 001 1h2a1 1 0 001-1v-6a1 1 0 00-1-1h-2z" clip-rule="evenodd"></path>
                    </svg>
                    <span>Services: {summary.get('total_services', 0)}</span>
                </div>
            </div>
        </header>

        {self._generate_summary_metrics(summary)}
        
        {cost_analysis}
        
        {alerts_section}
        
        {charts_section}
        
        {services_section}
        
        <footer style="margin-top: 60px; padding: 24px; text-align: center; color: var(--text-secondary); border-top: 1px solid var(--border-color);">
            <p>Generated by AWS Service Monitor | {format_timestamp()}</p>
        </footer>
    </div>

    <script>
        // Tab functionality
        function initTabs() {{
            const tabs = document.querySelectorAll('.tab');
            const tabContents = document.querySelectorAll('.tab-content');
            
            tabs.forEach(tab => {{
                tab.addEventListener('click', () => {{
                    const targetId = tab.dataset.tab;
                    
                    tabs.forEach(t => t.classList.remove('active'));
                    tabContents.forEach(tc => tc.classList.remove('active'));
                    
                    tab.classList.add('active');
                    document.getElementById(targetId).classList.add('active');
                }});
            }});
        }}

        // JSON viewer functionality
        function initJsonViewers() {{
            document.querySelectorAll('.expandable').forEach(el => {{
                el.addEventListener('click', function() {{
                    const content = this.nextElementSibling;
                    if (content && content.style.display === 'none') {{
                        content.style.display = 'block';
                        this.textContent = this.textContent.replace('▶', '▼');
                    }} else if (content) {{
                        content.style.display = 'none';
                        this.textContent = this.textContent.replace('▼', '▶');
                    }}
                }});
            }});
        }}

        // Initialize dashboard
        document.addEventListener('DOMContentLoaded', function() {{
            initTabs();
            initJsonViewers();
            
            // Auto-refresh option (if enabled)
            const refreshInterval = {self._get_refresh_interval()};
            if (refreshInterval > 0) {{
                setTimeout(() => {{
                    window.location.reload();
                }}, refreshInterval);
            }}
        }});
    </script>
</body>"""
        
        return body
    
    def _generate_summary_metrics(self, summary: Dict[str, Any]) -> str:
        """Generate summary metrics dashboard."""
        success_rate = summary.get('success_rate', 0)
        total_services = summary.get('total_services', 0)
        successful_services = summary.get('successful_services', 0)
        failed_services = summary.get('failed_services', 0)
        execution_time = summary.get('total_execution_time_seconds', 0)
        
        # Determine health status color
        if success_rate >= 95:
            health_color = "success"
        elif success_rate >= 80:
            health_color = "warning"
        else:
            health_color = "danger"
        
        return f"""
        <div class="dashboard-grid">
            <div class="metric-card">
                <div class="metric-value {health_color}">{success_rate:.1f}%</div>
                <div class="metric-label">System Health</div>
                <div class="progress-bar">
                    <div class="progress-fill {health_color}" style="width: {success_rate}%; background: var(--{health_color}-color);"></div>
                </div>
            </div>
            
            <div class="metric-card">
                <div class="metric-value">{total_services}</div>
                <div class="metric-label">Total Services</div>
                <div class="metric-change change-neutral">Monitored across all regions</div>
            </div>
            
            <div class="metric-card">
                <div class="metric-value success">{successful_services}</div>
                <div class="metric-label">Successful Services</div>
                <div class="metric-change change-positive">✓ Operational</div>
            </div>
            
            <div class="metric-card">
                <div class="metric-value {'danger' if failed_services > 0 else 'success'}">{failed_services}</div>
                <div class="metric-label">Failed Services</div>
                <div class="metric-change {'change-negative' if failed_services > 0 else 'change-positive'}">
                    {'⚠ Needs attention' if failed_services > 0 else '✓ All healthy'}
                </div>
            </div>
            
            <div class="metric-card">
                <div class="metric-value">{execution_time:.2f}s</div>
                <div class="metric-label">Execution Time</div>
                <div class="metric-change change-neutral">Last monitoring run</div>
            </div>
        </div>"""
    
    def _generate_cost_analysis(self, data: Dict[str, Any]) -> str:
        """Generate cost analysis section."""
        # This is a placeholder for cost analysis
        # In a real implementation, you would integrate with AWS Cost Explorer API
        
        estimated_monthly_cost = self._estimate_monthly_costs(data)
        
        return f"""
        <div class="card">
            <div class="card-header">
                <h2 class="card-title">
                    <svg width="20" height="20" fill="currentColor" viewBox="0 0 20 20">
                        <path d="M8.433 7.418c.155-.103.346-.196.567-.267v1.698a2.305 2.305 0 01-.567-.267C8.07 8.34 8 8.114 8 8c0-.114.07-.34.433-.582zM11 12.849v-1.698c.22.071.412.164.567.267.364.243.433.468.433.582 0 .114-.07.34-.433.582a2.305 2.305 0 01-.567.267z"></path>
                        <path fill-rule="evenodd" d="M10 18a8 8 0 100-16 8 8 0 000 16zm1-13a1 1 0 10-2 0v.092a4.535 4.535 0 00-1.676.662C6.602 6.234 6 7.009 6 8c0 .99.602 1.765 1.324 2.246.48.32 1.054.545 1.676.662v1.941c-.391-.127-.68-.317-.843-.504a1 1 0 10-1.51 1.31c.562.649 1.413 1.076 2.353 1.253V15a1 1 0 102 0v-.092a4.535 4.535 0 001.676-.662C13.398 13.766 14 12.991 14 12c0-.99-.602-1.765-1.324-2.246A4.535 4.535 0 0011 9.092V7.151c.391.127.68.317.843.504a1 1 0 101.511-1.31c-.563-.649-1.413-1.076-2.354-1.253V5z" clip-rule="evenodd"></path>
                    </svg>
                    Cost Analysis & Optimization
                </h2>
            </div>
            <div class="card-content">
                <div class="cost-section">
                    <h3>Estimated Monthly Costs</h3>
                    <div class="cost-grid">
                        <div class="cost-item">
                            <div class="cost-value">${estimated_monthly_cost['total']:.2f}</div>
                            <div class="cost-label">Total Estimated</div>
                        </div>
                        <div class="cost-item">
                            <div class="cost-value">${estimated_monthly_cost['compute']:.2f}</div>
                            <div class="cost-label">Compute Services</div>
                        </div>
                        <div class="cost-item">
                            <div class="cost-value">${estimated_monthly_cost['storage']:.2f}</div>
                            <div class="cost-label">Storage & Data</div>
                        </div>
                        <div class="cost-item">
                            <div class="cost-value">${estimated_monthly_cost['network']:.2f}</div>
                            <div class="cost-label">Network & Transfer</div>
                        </div>
                    </div>
                </div>
                
                <div class="tabs">
                    <button class="tab active" data-tab="cost-breakdown">Cost Breakdown</button>
                    <button class="tab" data-tab="optimization">Optimization Recommendations</button>
                </div>
                
                <div id="cost-breakdown" class="tab-content active">
                    {self._generate_cost_breakdown(data)}
                </div>
                
                <div id="optimization" class="tab-content">
                    {self._generate_optimization_recommendations(data)}
                </div>
            </div>
        </div>"""
    
    def _generate_alerts_section(self, data: Dict[str, Any]) -> str:
        """Generate alerts and threshold notifications."""
        alerts = self._analyze_alerts(data)
        
        if not alerts:
            return ""
        
        alert_items = ""
        for alert in alerts:
            alert_items += f"""
            <li class="alert-item">
                <svg width="16" height="16" fill="currentColor" viewBox="0 0 20 20">
                    <path fill-rule="evenodd" d="M8.257 3.099c.765-1.36 2.722-1.36 3.486 0l5.58 9.92c.75 1.334-.213 2.98-1.742 2.98H4.42c-1.53 0-2.493-1.646-1.743-2.98l5.58-9.92zM11 13a1 1 0 11-2 0 1 1 0 012 0zm-1-8a1 1 0 00-1 1v3a1 1 0 002 0V6a1 1 0 00-1-1z" clip-rule="evenodd"></path>
                </svg>
                {alert['message']}
            </li>"""
        
        return f"""
        <div class="alert-section">
            <div class="alert-title">⚠ System Alerts ({len(alerts)})</div>
            <ul class="alert-list">
                {alert_items}
            </ul>
        </div>"""
    
    def _generate_charts_section(self, data: Dict[str, Any]) -> str:
        """Generate interactive charts section."""
        return f"""
        <div class="card">
            <div class="card-header">
                <h2 class="card-title">
                    <svg width="20" height="20" fill="currentColor" viewBox="0 0 20 20">
                        <path d="M2 11a1 1 0 011-1h2a1 1 0 011 1v5a1 1 0 01-1 1H3a1 1 0 01-1-1v-5zM8 7a1 1 0 011-1h2a1 1 0 011 1v9a1 1 0 01-1 1H9a1 1 0 01-1-1V7zM14 4a1 1 0 011-1h2a1 1 0 011 1v12a1 1 0 01-1 1h-2a1 1 0 01-1-1V4z"></path>
                    </svg>
                    Performance & Metrics Overview
                </h2>
            </div>
            <div class="card-content">
                <div class="chart-container">
                    <canvas id="servicesChart"></canvas>
                </div>
                <div class="chart-container">
                    <canvas id="regionChart"></canvas>
                </div>
            </div>
        </div>
        
        <script>
            // Services Status Chart
            const servicesCtx = document.getElementById('servicesChart').getContext('2d');
            new Chart(servicesCtx, {{
                type: 'doughnut',
                data: {{
                    labels: ['Successful', 'Failed'],
                    datasets: [{{
                        data: [{data.get('summary', {}).get('successful_services', 0)}, {data.get('summary', {}).get('failed_services', 0)}],
                        backgroundColor: ['#10b981', '#ef4444'],
                        borderWidth: 0
                    }}]
                }},
                options: {{
                    responsive: true,
                    maintainAspectRatio: false,
                    plugins: {{
                        title: {{
                            display: true,
                            text: 'Service Status Distribution'
                        }},
                        legend: {{
                            position: 'bottom'
                        }}
                    }}
                }}
            }});
            
            // Region Distribution Chart
            const regionCtx = document.getElementById('regionChart').getContext('2d');
            const regionData = {self._prepare_region_chart_data(data)};
            new Chart(regionCtx, {{
                type: 'bar',
                data: regionData,
                options: {{
                    responsive: true,
                    maintainAspectRatio: false,
                    plugins: {{
                        title: {{
                            display: true,
                            text: 'Services by Region'
                        }}
                    }},
                    scales: {{
                        y: {{
                            beginAtZero: true
                        }}
                    }}
                }}
            }});
        </script>"""
    
    def _generate_services_section(self, service_results: Dict[str, Any]) -> str:
        """Generate detailed services section."""
        services_html = ""
        
        for service_name, result in service_results.items():
            is_error = 'error' in result
            status_class = 'status-error' if is_error else 'status-success'
            status_text = 'Failed' if is_error else 'Success'
            status_icon = '❌' if is_error else '✅'
            
            # Generate service metrics if available
            service_metrics = self._extract_service_metrics(result)
            
            services_html += f"""
            <div class="service-card">
                <div class="service-header">
                    <h3>{service_name.upper()}</h3>
                    <span class="service-status {status_class}">{status_icon} {status_text}</span>
                </div>
                <div class="service-content">
                    {service_metrics}
                    <details>
                        <summary class="expandable">▶ View Raw Data</summary>
                        <div class="json-viewer" style="display: none;">
                            <pre>{json.dumps(result, indent=2, default=str)}</pre>
                        </div>
                    </details>
                </div>
            </div>"""
        
        return f"""
        <div class="card">
            <div class="card-header">
                <h2 class="card-title">
                    <svg width="20" height="20" fill="currentColor" viewBox="0 0 20 20">
                        <path fill-rule="evenodd" d="M3 4a1 1 0 011-1h12a1 1 0 011 1v2a1 1 0 01-1 1H4a1 1 0 01-1-1V4zM3 10a1 1 0 011-1h6a1 1 0 011 1v6a1 1 0 01-1 1H4a1 1 0 01-1-1v-6zM14 9a1 1 0 00-1 1v6a1 1 0 001 1h2a1 1 0 001-1v-6a1 1 0 00-1-1h-2z" clip-rule="evenodd"></path>
                    </svg>
                    Service Details
                </h2>
            </div>
            <div class="card-content">
                <div class="service-grid">
                    {services_html}
                </div>
            </div>
        </div>"""
    
    def _estimate_monthly_costs(self, data: Dict[str, Any]) -> Dict[str, float]:
        """Estimate monthly costs based on monitored resources."""
        # Placeholder cost estimation logic
        service_results = data.get('service_results', {})
        
        costs = {
            'compute': 0.0,
            'storage': 0.0,
            'network': 0.0,
            'total': 0.0
        }
        
        # Basic cost estimation (in a real implementation, integrate with AWS Cost Explorer)
        for service_name, result in service_results.items():
            if 'error' not in result:
                # Rough cost estimates per service type
                service_cost_estimates = {
                    'lambda': 15.50,
                    'ec2': 45.20,
                    'ecs': 32.80,
                    'dynamodb': 18.90,
                    'sqs': 5.40,
                    'vpc': 12.30,
                    'route53': 8.70
                }
                
                base_cost = service_cost_estimates.get(service_name, 10.0)
                costs['compute'] += base_cost * 0.6
                costs['storage'] += base_cost * 0.25
                costs['network'] += base_cost * 0.15
        
        costs['total'] = costs['compute'] + costs['storage'] + costs['network']
        return costs
    
    def _generate_cost_breakdown(self, data: Dict[str, Any]) -> str:
        """Generate detailed cost breakdown."""
        service_results = data.get('service_results', {})
        
        breakdown_html = "<div class='service-grid'>"
        
        for service_name, result in service_results.items():
            if 'error' not in result:
                estimated_cost = self._estimate_service_cost(service_name, result)
                
                breakdown_html += f"""
                <div class="metric-card">
                    <div class="metric-value">${estimated_cost:.2f}</div>
                    <div class="metric-label">{service_name.upper()}</div>
                    <div class="metric-change change-neutral">Monthly estimate</div>
                </div>"""
        
        breakdown_html += "</div>"
        return breakdown_html
    
    def _generate_optimization_recommendations(self, data: Dict[str, Any]) -> str:
        """Generate cost optimization recommendations."""
        recommendations = [
            "Consider using Reserved Instances for long-running EC2 workloads",
            "Enable S3 Intelligent Tiering for automatic cost optimization",
            "Review Lambda memory allocations for cost efficiency",
            "Set up DynamoDB on-demand billing for variable workloads",
            "Use CloudWatch to identify underutilized resources"
        ]
        
        rec_html = "<ul>"
        for rec in recommendations:
            rec_html += f"<li style='padding: 8px 0;'>{rec}</li>"
        rec_html += "</ul>"
        
        return rec_html
    
    def _estimate_service_cost(self, service_name: str, result: Dict[str, Any]) -> float:
        """Estimate cost for a specific service."""
        # Placeholder service cost estimation
        base_costs = {
            'lambda': 15.50,
            'ec2': 45.20,
            'ecs': 32.80,
            'dynamodb': 18.90,
            'sqs': 5.40,
            'vpc': 12.30,
            'route53': 8.70
        }
        return base_costs.get(service_name, 10.0)
    
    def _analyze_alerts(self, data: Dict[str, Any]) -> List[Dict[str, Any]]:
        """Analyze data for alerts and threshold violations."""
        alerts = []
        summary = data.get('summary', {})
        service_results = data.get('service_results', {})
        
        # Check success rate threshold
        success_rate = summary.get('success_rate', 100)
        if success_rate < 90:
            alerts.append({
                'type': 'warning',
                'message': f'System health is at {success_rate:.1f}% - below recommended 90% threshold'
            })
        
        # Check failed services
        failed_services = summary.get('failed_services', 0)
        if failed_services > 0:
            failed_list = [name for name, result in service_results.items() if 'error' in result]
            alerts.append({
                'type': 'error',
                'message': f'{failed_services} service(s) failed: {", ".join(failed_list[:3])}{"..." if len(failed_list) > 3 else ""}'
            })
        
        # Check execution time
        execution_time = summary.get('total_execution_time_seconds', 0)
        if execution_time > 300:  # 5 minutes
            alerts.append({
                'type': 'warning',
                'message': f'Monitoring execution took {execution_time:.1f}s - consider optimizing or running in parallel'
            })
        
        return alerts
    
    def _extract_service_metrics(self, result: Dict[str, Any]) -> str:
        """Extract and format service-specific metrics."""
        if 'error' in result:
            return f"""
            <div class="metric-change change-negative">
                Error: {result.get('error_message', 'Unknown error')}
            </div>"""
        
        # Extract common metrics
        metrics_html = ""
        timestamp = result.get('timestamp', 'Unknown')
        
        metrics_html += f"""
        <div style="display: grid; grid-template-columns: repeat(auto-fit, minmax(120px, 1fr)); gap: 12px; margin: 12px 0;">
            <div>
                <div style="font-size: 0.9rem; color: var(--text-secondary);">Last Updated</div>
                <div style="font-weight: 500;">{timestamp}</div>
            </div>"""
        
        # Add service-specific metrics based on available data
        if 'functions' in result:
            func_count = len(result.get('functions', []))
            metrics_html += f"""
            <div>
                <div style="font-size: 0.9rem; color: var(--text-secondary);">Functions</div>
                <div style="font-weight: 500;">{func_count}</div>
            </div>"""
        
        if 'instances' in result:
            instance_count = len(result.get('instances', []))
            metrics_html += f"""
            <div>
                <div style="font-size: 0.9rem; color: var(--text-secondary);">Instances</div>
                <div style="font-weight: 500;">{instance_count}</div>
            </div>"""
        
        metrics_html += "</div>"
        return metrics_html
    
    def _prepare_region_chart_data(self, data: Dict[str, Any]) -> str:
        """Prepare data for region distribution chart."""
        regions = data.get('orchestrator_info', {}).get('regions_monitored', [])
        service_count = data.get('summary', {}).get('total_services', 0)
        
        # Simple distribution (in real implementation, would have per-region data)
        region_data = {
            'labels': regions,
            'datasets': [{
                'label': 'Services',
                'data': [service_count // len(regions) for _ in regions] if regions else [],
                'backgroundColor': '#2563eb',
                'borderColor': '#1d4ed8',
                'borderWidth': 1
            }]
        }
        
        return json.dumps(region_data)
    
    def _get_refresh_interval(self) -> int:
        """Get dashboard refresh interval in milliseconds."""
        # Return 0 to disable auto-refresh, or positive value for refresh interval
        return 0
