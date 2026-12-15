import 'dart:math' as math;
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import '../models/models.dart';
import '../theme/chative_theme.dart';

class ChartCard extends StatelessWidget {
  final ChartPayload chart;

  const ChartCard({super.key, required this.chart});

  double _toDouble(dynamic val) {
    if (val is num) return val.toDouble();
    if (val is String) {
      final cleaned = val.replaceAll(',', '').trim();
      return double.tryParse(cleaned) ?? 0.0;
    }
    return 0.0;
  }

  String _shortLabel(String text, {int max = 10}) {
    final trimmed = text.trim();
    if (trimmed.length <= max) return trimmed;
    return '${trimmed.substring(0, max - 1)}…';
  }

  String _formatCompact(double value) {
    final abs = value.abs();
    if (abs >= 1e7) return '${(value / 1e7).toStringAsFixed(1)}Cr';
    if (abs >= 1e5) return '${(value / 1e5).toStringAsFixed(1)}L';
    if (abs >= 1e3) return '${(value / 1e3).toStringAsFixed(1)}K';
    if (value == value.roundToDouble()) return value.toInt().toString();
    return value.toStringAsFixed(1);
  }

  @override
  Widget build(BuildContext context) {
    if (chart.data.isEmpty || chart.xKey.isEmpty || chart.yKeys.isEmpty) {
      return const SizedBox.shrink();
    }

    final rows = chart.data.take(12).toList();
    final type = chart.defaultType.toLowerCase();

    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: ChativeColors.bgCode,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: ChativeColors.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.bar_chart_rounded, size: 16, color: ChativeColors.accent),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  '${chart.yKeys.join(" vs ")} by ${chart.xKey}'
                  '${chart.metricUnit.isNotEmpty ? " (${chart.metricUnit})" : ""}',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: ChativeColors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
          if (chart.yKeys.length > 1) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 12,
              runSpacing: 4,
              children: List.generate(chart.yKeys.length, (i) {
                final color = ChativeColors.chartPalette[i % ChativeColors.chartPalette.length];
                return Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      chart.yKeys[i],
                      style: const TextStyle(fontSize: 11, color: ChativeColors.textSecondary),
                    ),
                  ],
                );
              }),
            ),
          ],
          const SizedBox(height: 14),
          SizedBox(
            height: 210,
            child: switch (type) {
              'pie' || 'donut' => _buildPieChart(rows),
              'line' || 'area' => _buildLineChart(rows, isArea: type == 'area'),
              _ => _buildBarChart(rows),
            },
          ),
        ],
      ),
    );
  }

  Widget _buildBarChart(List<Map<String, dynamic>> rows) {
    double maxY = 0;
    for (final row in rows) {
      for (final yk in chart.yKeys) {
        maxY = math.max(maxY, _toDouble(row[yk]));
      }
    }
    if (maxY <= 0) maxY = 10;

    return BarChart(
      BarChartData(
        maxY: maxY * 1.15,
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          getDrawingHorizontalLine: (_) => const FlLine(
            color: ChativeColors.borderSubtle,
            strokeWidth: 1,
          ),
        ),
        borderData: FlBorderData(show: false),
        barTouchData: BarTouchData(
          touchTooltipData: BarTouchTooltipData(
            getTooltipColor: (_) => ChativeColors.bgSidebar,
            getTooltipItem: (group, groupIndex, rod, rodIndex) {
              final label = rows[group.x.toInt()][chart.xKey]?.toString() ?? '';
              final yKey = chart.yKeys[rodIndex];
              return BarTooltipItem(
                '$label\n$yKey: ${_formatCompact(rod.toY)}',
                const TextStyle(color: ChativeColors.textPrimary, fontSize: 12),
              );
            },
          ),
        ),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(),
          rightTitles: const AxisTitles(),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 44,
              getTitlesWidget: (val, meta) => Text(
                _formatCompact(val),
                style: const TextStyle(color: ChativeColors.textMuted, fontSize: 10),
              ),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 32,
              getTitlesWidget: (val, meta) {
                final idx = val.toInt();
                if (idx < 0 || idx >= rows.length) return const SizedBox.shrink();
                final raw = rows[idx][chart.xKey]?.toString() ?? '';
                return SideTitleWidget(
                  meta: meta,
                  space: 6,
                  child: Text(
                    _shortLabel(raw, max: 8),
                    style: const TextStyle(color: ChativeColors.textSecondary, fontSize: 10),
                  ),
                );
              },
            ),
          ),
        ),
        barGroups: List.generate(rows.length, (idx) {
          final row = rows[idx];
          return BarChartGroupData(
            x: idx,
            barsSpace: 4,
            barRods: List.generate(chart.yKeys.length, (yIdx) {
              final val = _toDouble(row[chart.yKeys[yIdx]]);
              final color = ChativeColors.chartPalette[yIdx % ChativeColors.chartPalette.length];
              return BarChartRodData(
                toY: val,
                color: color,
                width: chart.yKeys.length > 1 ? 10 : 16,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(5)),
              );
            }),
          );
        }),
      ),
    );
  }

  Widget _buildLineChart(List<Map<String, dynamic>> rows, {bool isArea = false}) {
    double maxY = 0;
    for (final row in rows) {
      for (final yk in chart.yKeys) {
        maxY = math.max(maxY, _toDouble(row[yk]));
      }
    }
    if (maxY <= 0) maxY = 10;

    return LineChart(
      LineChartData(
        minY: 0,
        maxY: maxY * 1.15,
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          getDrawingHorizontalLine: (_) => const FlLine(
            color: ChativeColors.borderSubtle,
            strokeWidth: 1,
          ),
        ),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(),
          rightTitles: const AxisTitles(),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 44,
              getTitlesWidget: (val, meta) => Text(
                _formatCompact(val),
                style: const TextStyle(color: ChativeColors.textMuted, fontSize: 10),
              ),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              interval: math.max(1, (rows.length / 4).ceilToDouble()),
              reservedSize: 30,
              getTitlesWidget: (val, meta) {
                final idx = val.toInt();
                if (idx < 0 || idx >= rows.length) return const SizedBox.shrink();
                final raw = rows[idx][chart.xKey]?.toString() ?? '';
                return SideTitleWidget(
                  meta: meta,
                  space: 6,
                  child: Text(
                    _shortLabel(raw, max: 8),
                    style: const TextStyle(color: ChativeColors.textSecondary, fontSize: 10),
                  ),
                );
              },
            ),
          ),
        ),
        lineBarsData: List.generate(chart.yKeys.length, (yIdx) {
          final color = ChativeColors.chartPalette[yIdx % ChativeColors.chartPalette.length];
          return LineChartBarData(
            isCurved: true,
            color: color,
            barWidth: 2.5,
            dotData: const FlDotData(show: true),
            belowBarData: BarAreaData(
              show: isArea || chart.yKeys.length == 1,
              color: color.withValues(alpha: 0.14),
            ),
            spots: List.generate(rows.length, (idx) {
              return FlSpot(idx.toDouble(), _toDouble(rows[idx][chart.yKeys[yIdx]]));
            }),
          );
        }),
      ),
    );
  }

  Widget _buildPieChart(List<Map<String, dynamic>> rows) {
    final yKey = chart.yKeys.first;
    final total = rows.fold<double>(0, (acc, r) => acc + _toDouble(r[yKey]).abs());
    if (total <= 0) return const SizedBox.shrink();

    return Row(
      children: [
        Expanded(
          child: PieChart(
            PieChartData(
              sectionsSpace: 2,
              centerSpaceRadius: 32,
              sections: List.generate(rows.length, (idx) {
                final val = _toDouble(rows[idx][yKey]).abs();
                final pct = (val / total) * 100;
                return PieChartSectionData(
                  value: val,
                  color: ChativeColors.chartPalette[idx % ChativeColors.chartPalette.length],
                  radius: 48,
                  title: pct >= 7 ? '${pct.toStringAsFixed(0)}%' : '',
                  titleStyle: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                );
              }),
            ),
          ),
        ),
        const SizedBox(width: 10),
        SizedBox(
          width: 120,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: List.generate(rows.length, (idx) {
                final label = rows[idx][chart.xKey]?.toString() ?? '';
                final color = ChativeColors.chartPalette[idx % ChativeColors.chartPalette.length];
                return Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          _shortLabel(label, max: 14),
                          style: const TextStyle(fontSize: 11, color: ChativeColors.textSecondary),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ),
          ),
        ),
      ],
    );
  }
}
