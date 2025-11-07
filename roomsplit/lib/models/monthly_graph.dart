import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

class MonthlyOverviewChart extends StatelessWidget {
  final List<double> monthlyValues;

  const MonthlyOverviewChart({super.key, required this.monthlyValues})
    : assert(monthlyValues.length == 4, 'Exactly 4 monthly values required');

  // Helper to get month name for a given offset from current month
  String getMonthName(int offset) {
    final now = DateTime.now();
    final targetDate = DateTime(
      now.year,
      now.month - (3 - offset),
    ); // 0 = 3 months ago, 3 = current month
    return DateFormat.MMM('de_DE').format(targetDate); // e.g., März, April, ...
  }

  @override
  Widget build(BuildContext context) {
    // Convert values to FlSpots: 0 = oldest month, 3 = current
    final spots = List.generate(
      monthlyValues.length,
      (index) => FlSpot(index.toDouble(), monthlyValues[index]),
    );

    return SizedBox(
      height: 200,
      child: LineChart(
        LineChartData(
          titlesData: FlTitlesData(
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                getTitlesWidget: (value, _) {
                  if (value.toInt() >= 0 && value.toInt() <= 3) {
                    return Text(getMonthName(value.toInt()));
                  }
                  return const SizedBox.shrink();
                },
              ),
            ),
            leftTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
            rightTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                interval: 100,
                reservedSize: 50, // enough space for full text
                getTitlesWidget: (value, _) {
                  return SizedBox(
                    width: 40,
                    child: Text(
                      '${value.toInt()}€',
                      textAlign: TextAlign.right,
                    ),
                  );
                },
              ),
            ),
            topTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: false,
              ), // <--- Add this to hide top labels
            ),
          ),
          gridData: FlGridData(show: true),
          borderData: FlBorderData(show: false),
          lineBarsData: [
            LineChartBarData(
              isCurved: true,
              color: Colors.blue,
              belowBarData: BarAreaData(
                show: true,
                // ignore: deprecated_member_use
                color: Colors.blue.withOpacity(0.5),
              ),
              spots: spots,
              dotData: FlDotData(show: true),
              barWidth: 1,
            ),
          ],
        ),
      ),
    );
  }
}
