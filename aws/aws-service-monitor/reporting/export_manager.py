#!/usr/bin/env python3
"""
Export Manager for AWS Service Monitor.
Provides comprehensive export functionality for multiple formats including PDF, Excel, CSV, and streaming APIs.
"""

import json
import csv
import sys
import io
import base64
from pathlib import Path
from datetime import datetime, timezone
from typing import Dict, List, Any, Optional, Union, TextIO
from dataclasses import dataclass, asdict
import logging

# Add parent directory to path for imports
sys.path.insert(0, str(Path(__file__).parent.parent))

from utils import format_timestamp, bytes_to_human_readable, setup_logging

# Optional imports for advanced formats
try:
    import openpyxl
    from openpyxl.styles import Font, Fill, PatternFill, Alignment
    from openpyxl.utils.dataframe import dataframe_to_rows
    EXCEL_AVAILABLE = True
except ImportError:
    EXCEL_AVAILABLE = False

try:
    import pandas as pd
    PANDAS_AVAILABLE = True
except ImportError:
    PANDAS_AVAILABLE = False

try:
    from reportlab.lib.pagesizes import letter, A4
    from reportlab.platypus import SimpleDocTemplate, Paragraph, Spacer, Table, TableStyle, PageBreak
    from reportlab.lib.styles import getSampleStyleSheet, ParagraphStyle
    from reportlab.lib.units import inch
    from reportlab.lib import colors
    from reportlab.graphics.shapes import Drawing
    from reportlab.graphics.charts.piecharts import Pie
    from reportlab.graphics.charts.barcharts import VerticalBarChart
    PDF_AVAILABLE = True
except ImportError:
    PDF_AVAILABLE = False


@dataclass
class ExportOptions:
    """Configuration options for exports."""
    include_metadata: bool = True
    include_raw_data: bool = False
    include_charts: bool = True
    include_recommendations: bool = True
    compress_output: bool = False
    password_protect: bool = False
    password: Optional[str] = None
    custom_title: Optional[str] = None
    custom_logo: Optional[str] = None
    watermark: Optional[str] = None


class ExportManager:
    """Comprehensive export manager for AWS monitoring reports."""
    
    def __init__(self, output_dir: str = "exports"):
        """
        Initialize the export manager.
        
        Args:
            output_dir: Directory for exported files
        """
        self.output_dir = Path(output_dir)
        self.output_dir.mkdir(parents=True, exist_ok=True)
        self.logger = setup_logging()
        
    def export_data(self, 
                   data: Dict[str, Any], 
                   export_format: str,
                   filename: Optional[str] = None,
                   options: Optional[ExportOptions] = None) -> str:
        """
        Export monitoring data in the specified format.
        
        Args:
            data: Monitoring data to export
            export_format: Export format (json, csv, excel, pdf, xml, yaml)
            filename: Optional custom filename
            options: Export configuration options
            
        Returns:
            Path to exported file
        """
        if options is None:
            options = ExportOptions()
            
        timestamp = datetime.now().strftime('%Y%m%d_%H%M%S')
        
        if filename is None:
            filename = f"aws_monitor_export_{timestamp}.{export_format.lower()}"
        
        output_path = self.output_dir / filename
        
        self.logger.info(f"Exporting data to {export_format.upper()} format: {output_path}")
        
        try:
            if export_format.lower() == 'json':
                return self._export_json(data, output_path, options)
            elif export_format.lower() == 'csv':
                return self._export_csv(data, output_path, options)
            elif export_format.lower() == 'excel':
                return self._export_excel(data, output_path, options)
            elif export_format.lower() == 'pdf':
                return self._export_pdf(data, output_path, options)
            elif export_format.lower() == 'xml':
                return self._export_xml(data, output_path, options)
            elif export_format.lower() == 'yaml':
                return self._export_yaml(data, output_path, options)
            elif export_format.lower() == 'markdown':
                return self._export_markdown(data, output_path, options)
            else:
                raise ValueError(f"Unsupported export format: {export_format}")
                
        except Exception as e:
            self.logger.error(f"Export failed: {str(e)}")
            raise
    
    def _export_json(self, data: Dict[str, Any], output_path: Path, options: ExportOptions) -> str:
        """Export data as JSON."""
        export_data = self._prepare_export_data(data, options)
        
        with open(output_path, 'w', encoding='utf-8') as f:
            json.dump(export_data, f, indent=2, default=str, ensure_ascii=False)
        
        if options.compress_output:
            return self._compress_file(output_path)
        
        return str(output_path)
    
    def _export_csv(self, data: Dict[str, Any], output_path: Path, options: ExportOptions) -> str:
        """Export data as CSV."""
        export_data = self._prepare_export_data(data, options)
        
        # Flatten the data for CSV export
        rows = []
        
        # Add summary row
        summary = export_data.get('summary', {})
        if summary:
            rows.append({
                'Type': 'Summary',
                'Metric': 'System Health',
                'Value': f"{summary.get('success_rate', 0):.1f}%",
                'Details': f"Total: {summary.get('total_services', 0)}, Failed: {summary.get('failed_services', 0)}"
            })
        
        # Add service results
        service_results = export_data.get('service_results', {})
        for service, result in service_results.items():
            if 'error' in result:
                rows.append({
                    'Type': 'Service',
                    'Service': service.upper(),
                    'Status': 'Failed',
                    'Error': result.get('error_message', 'Unknown error'),
                    'Timestamp': result.get('timestamp', '')
                })
            else:
                rows.append({
                    'Type': 'Service',
                    'Service': service.upper(),
                    'Status': 'Success',
                    'Details': str(result)[:100] + '...' if len(str(result)) > 100 else str(result),
                    'Timestamp': result.get('timestamp', '')
                })
        
        if not rows:
            rows.append({'Message': 'No data to export'})
        
        # Write CSV
        with open(output_path, 'w', newline='', encoding='utf-8') as f:
            if rows:
                fieldnames = rows[0].keys()
                writer = csv.DictWriter(f, fieldnames=fieldnames)
                writer.writeheader()
                writer.writerows(rows)
        
        if options.compress_output:
            return self._compress_file(output_path)
        
        return str(output_path)
    
    def _export_excel(self, data: Dict[str, Any], output_path: Path, options: ExportOptions) -> str:
        """Export data as Excel file."""
        if not EXCEL_AVAILABLE:
            raise ImportError("openpyxl is required for Excel export. Install with: pip install openpyxl")
        
        export_data = self._prepare_export_data(data, options)
        
        wb = openpyxl.Workbook()
        
        # Remove default sheet
        wb.remove(wb.active)
        
        # Create summary sheet
        self._create_excel_summary_sheet(wb, export_data, options)
        
        # Create service details sheet
        self._create_excel_services_sheet(wb, export_data, options)
        
        # Create alerts sheet if there are any
        if export_data.get('alerts'):
            self._create_excel_alerts_sheet(wb, export_data, options)
        
        # Create raw data sheet if requested
        if options.include_raw_data:
            self._create_excel_raw_data_sheet(wb, export_data, options)
        
        # Save workbook
        if options.password_protect and options.password:
            wb.security.workbook_password = options.password
        
        wb.save(output_path)
        
        if options.compress_output:
            return self._compress_file(output_path)
        
        return str(output_path)
    
    def _export_pdf(self, data: Dict[str, Any], output_path: Path, options: ExportOptions) -> str:
        """Export data as PDF report."""
        if not PDF_AVAILABLE:
            raise ImportError("reportlab is required for PDF export. Install with: pip install reportlab")
        
        export_data = self._prepare_export_data(data, options)
        
        doc = SimpleDocTemplate(str(output_path), pagesize=A4)
        story = []
        styles = getSampleStyleSheet()
        
        # Custom styles
        title_style = ParagraphStyle(
            'CustomTitle',
            parent=styles['Heading1'],
            fontSize=24,
            spaceAfter=30,
            alignment=1  # Center
        )
        
        heading_style = ParagraphStyle(
            'CustomHeading',
            parent=styles['Heading2'],
            fontSize=16,
            spaceAfter=12,
            textColor=colors.darkblue
        )
        
        # Title
        title = options.custom_title or "AWS Service Monitor Report"
        story.append(Paragraph(title, title_style))
        story.append(Spacer(1, 12))
        
        # Metadata
        if options.include_metadata:
            orchestrator_info = export_data.get('orchestrator_info', {})
            story.append(Paragraph("Report Information", heading_style))
            
            info_data = [
                ['Generated:', orchestrator_info.get('timestamp', 'Unknown')],
                ['Regions:', ', '.join(orchestrator_info.get('regions_monitored', []))],
                ['Profile:', orchestrator_info.get('profile_used', 'default')],
                ['Services:', str(export_data.get('summary', {}).get('total_services', 0))]
            ]
            
            info_table = Table(info_data, colWidths=[1.5*inch, 4*inch])
            info_table.setStyle(TableStyle([
                ('BACKGROUND', (0, 0), (-1, 0), colors.lightgrey),
                ('TEXTCOLOR', (0, 0), (-1, 0), colors.black),
                ('ALIGN', (0, 0), (-1, -1), 'LEFT'),
                ('FONTNAME', (0, 0), (-1, -1), 'Helvetica'),
                ('FONTSIZE', (0, 0), (-1, -1), 10),
                ('BOTTOMPADDING', (0, 0), (-1, -1), 12),
                ('BACKGROUND', (0, 1), (-1, -1), colors.white),
                ('GRID', (0, 0), (-1, -1), 1, colors.black)
            ]))
            
            story.append(info_table)
            story.append(Spacer(1, 20))
        
        # Summary
        summary = export_data.get('summary', {})
        if summary:
            story.append(Paragraph("Executive Summary", heading_style))
            
            summary_data = [
                ['Metric', 'Value'],
                ['System Health', f"{summary.get('success_rate', 0):.1f}%"],
                ['Total Services', str(summary.get('total_services', 0))],
                ['Successful Services', str(summary.get('successful_services', 0))],
                ['Failed Services', str(summary.get('failed_services', 0))],
                ['Execution Time', f"{summary.get('total_execution_time_seconds', 0):.2f} seconds"]
            ]
            
            summary_table = Table(summary_data, colWidths=[2.5*inch, 2.5*inch])
            summary_table.setStyle(TableStyle([
                ('BACKGROUND', (0, 0), (-1, 0), colors.darkblue),
                ('TEXTCOLOR', (0, 0), (-1, 0), colors.whitesmoke),
                ('ALIGN', (0, 0), (-1, -1), 'CENTER'),
                ('FONTNAME', (0, 0), (-1, 0), 'Helvetica-Bold'),
                ('FONTNAME', (0, 1), (-1, -1), 'Helvetica'),
                ('FONTSIZE', (0, 0), (-1, -1), 10),
                ('BOTTOMPADDING', (0, 0), (-1, -1), 12),
                ('BACKGROUND', (0, 1), (-1, -1), colors.lightgrey),
                ('GRID', (0, 0), (-1, -1), 1, colors.black)
            ]))
            
            story.append(summary_table)
            story.append(Spacer(1, 20))
        
        # Service Details
        story.append(Paragraph("Service Details", heading_style))
        
        service_results = export_data.get('service_results', {})
        for service_name, result in service_results.items():
            story.append(Paragraph(f"{service_name.upper()} Service", styles['Heading3']))
            
            if 'error' in result:
                story.append(Paragraph(f"<font color='red'>Status: Failed</font>", styles['Normal']))
                story.append(Paragraph(f"Error: {result.get('error_message', 'Unknown error')}", styles['Normal']))
            else:
                story.append(Paragraph(f"<font color='green'>Status: Success</font>", styles['Normal']))
                story.append(Paragraph(f"Timestamp: {result.get('timestamp', 'Unknown')}", styles['Normal']))
            
            story.append(Spacer(1, 12))
        
        # Build PDF
        doc.build(story)
        
        if options.compress_output:
            return self._compress_file(output_path)
        
        return str(output_path)
    
    def _export_xml(self, data: Dict[str, Any], output_path: Path, options: ExportOptions) -> str:
        """Export data as XML."""
        export_data = self._prepare_export_data(data, options)
        
        def dict_to_xml(obj, root_name='root', level=0):
            """Convert dictionary to XML string."""
            indent = '  ' * level
            xml_lines = []
            
            if level == 0:
                xml_lines.append('<?xml version="1.0" encoding="UTF-8"?>')
                xml_lines.append(f'<{root_name}>')
            
            for key, value in obj.items():
                if isinstance(value, dict):
                    xml_lines.append(f'{indent}<{key}>')
                    xml_lines.append(dict_to_xml(value, level=level + 1))
                    xml_lines.append(f'{indent}</{key}>')
                elif isinstance(value, list):
                    xml_lines.append(f'{indent}<{key}>')
                    for i, item in enumerate(value):
                        if isinstance(item, dict):
                            xml_lines.append(f'{indent}  <item_{i}>')
                            xml_lines.append(dict_to_xml(item, level=level + 2))
                            xml_lines.append(f'{indent}  </item_{i}>')
                        else:
                            xml_lines.append(f'{indent}  <item_{i}>{self._escape_xml(str(item))}</item_{i}>')
                    xml_lines.append(f'{indent}</{key}>')
                else:
                    xml_lines.append(f'{indent}<{key}>{self._escape_xml(str(value))}</{key}>')
            
            if level == 0:
                xml_lines.append(f'</{root_name}>')
                return '\n'.join(xml_lines)
            else:
                return '\n'.join(xml_lines[1:])  # Skip the root tag for nested calls
        
        xml_content = dict_to_xml(export_data, 'aws_monitor_report')
        
        with open(output_path, 'w', encoding='utf-8') as f:
            f.write(xml_content)
        
        if options.compress_output:
            return self._compress_file(output_path)
        
        return str(output_path)
    
    def _export_yaml(self, data: Dict[str, Any], output_path: Path, options: ExportOptions) -> str:
        """Export data as YAML."""
        try:
            import yaml
        except ImportError:
            raise ImportError("PyYAML is required for YAML export. Install with: pip install PyYAML")
        
        export_data = self._prepare_export_data(data, options)
        
        with open(output_path, 'w', encoding='utf-8') as f:
            yaml.dump(export_data, f, default_flow_style=False, allow_unicode=True)
        
        if options.compress_output:
            return self._compress_file(output_path)
        
        return str(output_path)
    
    def _export_markdown(self, data: Dict[str, Any], output_path: Path, options: ExportOptions) -> str:
        """Export data as Markdown."""
        export_data = self._prepare_export_data(data, options)
        
        md_content = []
        
        # Title
        title = options.custom_title or "AWS Service Monitor Report"
        md_content.append(f"# {title}\n")
        
        # Metadata
        if options.include_metadata:
            orchestrator_info = export_data.get('orchestrator_info', {})
            md_content.append("## Report Information\n")
            md_content.append(f"- **Generated:** {orchestrator_info.get('timestamp', 'Unknown')}")
            md_content.append(f"- **Regions:** {', '.join(orchestrator_info.get('regions_monitored', []))}")
            md_content.append(f"- **Profile:** {orchestrator_info.get('profile_used', 'default')}")
            md_content.append(f"- **Services:** {export_data.get('summary', {}).get('total_services', 0)}\n")
        
        # Summary
        summary = export_data.get('summary', {})
        if summary:
            md_content.append("## Executive Summary\n")
            md_content.append("| Metric | Value |")
            md_content.append("|--------|-------|")
            md_content.append(f"| System Health | {summary.get('success_rate', 0):.1f}% |")
            md_content.append(f"| Total Services | {summary.get('total_services', 0)} |")
            md_content.append(f"| Successful Services | {summary.get('successful_services', 0)} |")
            md_content.append(f"| Failed Services | {summary.get('failed_services', 0)} |")
            md_content.append(f"| Execution Time | {summary.get('total_execution_time_seconds', 0):.2f} seconds |\n")
        
        # Service Details
        md_content.append("## Service Details\n")
        
        service_results = export_data.get('service_results', {})
        for service_name, result in service_results.items():
            md_content.append(f"### {service_name.upper()} Service\n")
            
            if 'error' in result:
                md_content.append("**Status:** ❌ Failed")
                md_content.append(f"**Error:** {result.get('error_message', 'Unknown error')}")
            else:
                md_content.append("**Status:** ✅ Success")
                md_content.append(f"**Timestamp:** {result.get('timestamp', 'Unknown')}")
            
            md_content.append("")
        
        # Raw data section
        if options.include_raw_data:
            md_content.append("## Raw Data\n")
            md_content.append("```json")
            md_content.append(json.dumps(export_data, indent=2, default=str))
            md_content.append("```\n")
        
        with open(output_path, 'w', encoding='utf-8') as f:
            f.write('\n'.join(md_content))
        
        if options.compress_output:
            return self._compress_file(output_path)
        
        return str(output_path)
    
    def export_streaming_json(self, data: Dict[str, Any], output_stream: TextIO) -> None:
        """Export data as streaming JSON."""
        export_data = self._prepare_export_data(data, ExportOptions())
        
        json.dump(export_data, output_stream, indent=2, default=str, ensure_ascii=False)
        output_stream.flush()
    
    def export_to_string(self, data: Dict[str, Any], export_format: str, options: Optional[ExportOptions] = None) -> str:
        """Export data to string format."""
        if options is None:
            options = ExportOptions()
        
        if export_format.lower() == 'json':
            export_data = self._prepare_export_data(data, options)
            return json.dumps(export_data, indent=2, default=str, ensure_ascii=False)
        
        elif export_format.lower() == 'csv':
            output = io.StringIO()
            temp_path = self.output_dir / "temp.csv"
            self._export_csv(data, temp_path, options)
            
            with open(temp_path, 'r', encoding='utf-8') as f:
                content = f.read()
            
            temp_path.unlink()  # Clean up temp file
            return content
        
        elif export_format.lower() == 'xml':
            export_data = self._prepare_export_data(data, options)
            return self._dict_to_xml_string(export_data)
        
        elif export_format.lower() == 'yaml':
            try:
                import yaml
                export_data = self._prepare_export_data(data, options)
                return yaml.dump(export_data, default_flow_style=False, allow_unicode=True)
            except ImportError:
                raise ImportError("PyYAML is required for YAML export")
        
        else:
            raise ValueError(f"String export not supported for format: {export_format}")
    
    def _prepare_export_data(self, data: Dict[str, Any], options: ExportOptions) -> Dict[str, Any]:
        """Prepare data for export based on options."""
        export_data = data.copy()
        
        # Add export metadata
        if options.include_metadata:
            export_data['export_metadata'] = {
                'exported_at': format_timestamp(),
                'export_options': asdict(options),
                'exporter_version': '1.0.0'
            }
        
        # Remove raw data if not requested
        if not options.include_raw_data:
            # Keep only essential data structures
            essential_keys = ['summary', 'service_results', 'orchestrator_info', 'export_metadata']
            export_data = {k: v for k, v in export_data.items() if k in essential_keys}
        
        return export_data
    
    def _create_excel_summary_sheet(self, wb: openpyxl.Workbook, data: Dict[str, Any], options: ExportOptions) -> None:
        """Create Excel summary sheet."""
        ws = wb.create_sheet("Summary")
        
        # Header
        ws['A1'] = options.custom_title or "AWS Service Monitor Report"
        ws['A1'].font = Font(size=16, bold=True)
        ws.merge_cells('A1:D1')
        
        # Report info
        row = 3
        orchestrator_info = data.get('orchestrator_info', {})
        
        info_data = [
            ('Generated:', orchestrator_info.get('timestamp', 'Unknown')),
            ('Regions:', ', '.join(orchestrator_info.get('regions_monitored', []))),
            ('Profile:', orchestrator_info.get('profile_used', 'default')),
        ]
        
        for label, value in info_data:
            ws[f'A{row}'] = label
            ws[f'B{row}'] = value
            ws[f'A{row}'].font = Font(bold=True)
            row += 1
        
        # Summary metrics
        row += 2
        ws[f'A{row}'] = "Summary Metrics"
        ws[f'A{row}'].font = Font(size=14, bold=True)
        row += 1
        
        summary = data.get('summary', {})
        metrics_data = [
            ('System Health', f"{summary.get('success_rate', 0):.1f}%"),
            ('Total Services', str(summary.get('total_services', 0))),
            ('Successful Services', str(summary.get('successful_services', 0))),
            ('Failed Services', str(summary.get('failed_services', 0))),
            ('Execution Time', f"{summary.get('total_execution_time_seconds', 0):.2f} seconds")
        ]
        
        for label, value in metrics_data:
            ws[f'A{row}'] = label
            ws[f'B{row}'] = value
            ws[f'A{row}'].font = Font(bold=True)
            row += 1
        
        # Auto-adjust column widths
        for column in ws.columns:
            max_length = 0
            column = [cell for cell in column]
            for cell in column:
                try:
                    if len(str(cell.value)) > max_length:
                        max_length = len(str(cell.value))
                except:
                    pass
            adjusted_width = min(max_length + 2, 50)
            ws.column_dimensions[column[0].column_letter].width = adjusted_width
    
    def _create_excel_services_sheet(self, wb: openpyxl.Workbook, data: Dict[str, Any], options: ExportOptions) -> None:
        """Create Excel services sheet."""
        ws = wb.create_sheet("Services")
        
        # Headers
        headers = ['Service', 'Status', 'Timestamp', 'Details/Error']
        for col, header in enumerate(headers, 1):
            cell = ws.cell(row=1, column=col, value=header)
            cell.font = Font(bold=True)
            cell.fill = PatternFill(start_color="DDDDDD", end_color="DDDDDD", fill_type="solid")
        
        # Service data
        row = 2
        service_results = data.get('service_results', {})
        
        for service_name, result in service_results.items():
            ws.cell(row=row, column=1, value=service_name.upper())
            
            if 'error' in result:
                ws.cell(row=row, column=2, value="Failed")
                ws.cell(row=row, column=3, value=result.get('timestamp', ''))
                ws.cell(row=row, column=4, value=result.get('error_message', 'Unknown error'))
                
                # Red background for failed services
                for col in range(1, 5):
                    ws.cell(row=row, column=col).fill = PatternFill(start_color="FFE6E6", end_color="FFE6E6", fill_type="solid")
            else:
                ws.cell(row=row, column=2, value="Success")
                ws.cell(row=row, column=3, value=result.get('timestamp', ''))
                ws.cell(row=row, column=4, value=str(result)[:100] + '...' if len(str(result)) > 100 else str(result))
                
                # Green background for successful services
                for col in range(1, 5):
                    ws.cell(row=row, column=col).fill = PatternFill(start_color="E6FFE6", end_color="E6FFE6", fill_type="solid")
            
            row += 1
        
        # Auto-adjust column widths
        for column in ws.columns:
            max_length = 0
            column = [cell for cell in column]
            for cell in column:
                try:
                    if len(str(cell.value)) > max_length:
                        max_length = len(str(cell.value))
                except:
                    pass
            adjusted_width = min(max_length + 2, 50)
            ws.column_dimensions[column[0].column_letter].width = adjusted_width
    
    def _create_excel_alerts_sheet(self, wb: openpyxl.Workbook, data: Dict[str, Any], options: ExportOptions) -> None:
        """Create Excel alerts sheet."""
        ws = wb.create_sheet("Alerts")
        
        headers = ['Alert Type', 'Severity', 'Title', 'Message', 'Timestamp']
        for col, header in enumerate(headers, 1):
            cell = ws.cell(row=1, column=col, value=header)
            cell.font = Font(bold=True)
            cell.fill = PatternFill(start_color="DDDDDD", end_color="DDDDDD", fill_type="solid")
        
        # Alerts data (if available)
        alerts = data.get('alerts', [])
        row = 2
        
        for alert in alerts:
            ws.cell(row=row, column=1, value=alert.get('type', ''))
            ws.cell(row=row, column=2, value=alert.get('severity', ''))
            ws.cell(row=row, column=3, value=alert.get('title', ''))
            ws.cell(row=row, column=4, value=alert.get('message', ''))
            ws.cell(row=row, column=5, value=alert.get('timestamp', ''))
            
            # Color code by severity
            severity = alert.get('severity', '').lower()
            if severity == 'critical':
                color = "FFB3B3"
            elif severity == 'warning':
                color = "FFFFB3"
            else:
                color = "B3E5FF"
            
            for col in range(1, 6):
                ws.cell(row=row, column=col).fill = PatternFill(start_color=color, end_color=color, fill_type="solid")
            
            row += 1
        
        if not alerts:
            ws.cell(row=2, column=1, value="No alerts generated")
            ws.cell(row=2, column=1).fill = PatternFill(start_color="E6FFE6", end_color="E6FFE6", fill_type="solid")
    
    def _create_excel_raw_data_sheet(self, wb: openpyxl.Workbook, data: Dict[str, Any], options: ExportOptions) -> None:
        """Create Excel raw data sheet."""
        ws = wb.create_sheet("Raw Data")
        
        ws['A1'] = "Raw JSON Data"
        ws['A1'].font = Font(size=14, bold=True)
        
        json_str = json.dumps(data, indent=2, default=str)
        ws['A3'] = json_str
        
        # Set column width
        ws.column_dimensions['A'].width = 100
    
    def _escape_xml(self, text: str) -> str:
        """Escape XML special characters."""
        return (text.replace("&", "&amp;")
                   .replace("<", "&lt;")
                   .replace(">", "&gt;")
                   .replace('"', "&quot;")
                   .replace("'", "&#39;"))
    
    def _dict_to_xml_string(self, data: Dict[str, Any]) -> str:
        """Convert dictionary to XML string."""
        lines = ['<?xml version="1.0" encoding="UTF-8"?>', '<aws_monitor_report>']
        
        def add_element(key, value, indent=1):
            prefix = '  ' * indent
            if isinstance(value, dict):
                lines.append(f'{prefix}<{key}>')
                for k, v in value.items():
                    add_element(k, v, indent + 1)
                lines.append(f'{prefix}</{key}>')
            elif isinstance(value, list):
                lines.append(f'{prefix}<{key}>')
                for i, item in enumerate(value):
                    add_element(f'item_{i}', item, indent + 1)
                lines.append(f'{prefix}</{key}>')
            else:
                lines.append(f'{prefix}<{key}>{self._escape_xml(str(value))}</{key}>')
        
        for key, value in data.items():
            add_element(key, value)
        
        lines.append('</aws_monitor_report>')
        return '\n'.join(lines)
    
    def _compress_file(self, file_path: Path) -> str:
        """Compress a file using gzip."""
        import gzip
        import shutil
        
        compressed_path = f"{file_path}.gz"
        
        with open(file_path, 'rb') as f_in:
            with gzip.open(compressed_path, 'wb') as f_out:
                shutil.copyfileobj(f_in, f_out)
        
        # Remove original file
        file_path.unlink()
        
        return compressed_path
    
    def get_supported_formats(self) -> List[str]:
        """Get list of supported export formats."""
        formats = ['json', 'csv', 'xml', 'markdown']
        
        if PANDAS_AVAILABLE:
            formats.append('parquet')
        
        if EXCEL_AVAILABLE:
            formats.append('excel')
        
        if PDF_AVAILABLE:
            formats.append('pdf')
        
        try:
            import yaml
            formats.append('yaml')
        except ImportError:
            pass
        
        return formats
    
    def batch_export(self, data: Dict[str, Any], formats: List[str], base_filename: Optional[str] = None, options: Optional[ExportOptions] = None) -> Dict[str, str]:
        """Export data to multiple formats simultaneously."""
        results = {}
        
        timestamp = datetime.now().strftime('%Y%m%d_%H%M%S')
        base_name = base_filename or f"aws_monitor_export_{timestamp}"
        
        for fmt in formats:
            try:
                filename = f"{base_name}.{fmt.lower()}"
                result_path = self.export_data(data, fmt, filename, options)
                results[fmt] = result_path
                self.logger.info(f"Successfully exported to {fmt.upper()}: {result_path}")
            except Exception as e:
                self.logger.error(f"Failed to export to {fmt.upper()}: {str(e)}")
                results[fmt] = f"ERROR: {str(e)}"
        
        return results
