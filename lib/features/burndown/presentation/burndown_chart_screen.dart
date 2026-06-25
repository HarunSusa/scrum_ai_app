import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class BurndownChartScreen extends StatefulWidget {
  final String sprintId;
  final String sprintName;

  const BurndownChartScreen({
    super.key,
    required this.sprintId,
    required this.sprintName,
  });

  @override
  State<BurndownChartScreen> createState() => _BurndownChartScreenState();
}

class _BurndownChartScreenState extends State<BurndownChartScreen> {
  final _supabase = Supabase.instance.client;
  bool _isLoading = true;

  List<FlSpot> _idealLine = [];
  List<FlSpot> _actualLine = [];
  double _maxStoryPoints = 0;
  int _sprintDurationDays = 1;

  @override
  void initState() {
    super.initState();
    _ucitajPodatkeIzBaze();
  }

  Future<void> _ucitajPodatkeIzBaze() async {
    try {
      setState(() => _isLoading = true);

      // 1. Čitamo start_date i end_date sprinta da znamo koliko dana traje (X osa)
      final sprintRes = await _supabase
          .from('sprints')
          .select('start_date, end_date')
          .eq('id', widget.sprintId)
          .single();

      if (sprintRes['start_date'] == null || sprintRes['end_date'] == null) {
        throw 'Sprint nema definisan datum početka ili kraja u bazi.';
      }

      DateTime startDate = DateTime.parse(sprintRes['start_date']);
      DateTime endDate = DateTime.parse(sprintRes['end_date']);
      _sprintDurationDays = endDate.difference(startDate).inDays;
      if (_sprintDurationDays <= 0) _sprintDurationDays = 1;

      // 2. Pozivamo RPC funkciju koju smo maloprije napravili u Supabase-u
      final List<dynamic> burndownData = await _supabase
          .rpc('get_sprint_burndown_data', params: {'target_sprint_id': widget.sprintId});

      if (burndownData.isEmpty) {
        setState(() {
          _maxStoryPoints = 0;
          _idealLine = [const FlSpot(0, 0)];
          _actualLine = [const FlSpot(0, 0)];
          _isLoading = false;
        });
        return;
      }

      // Prvi element (Dan 0) nam daje ukupan broj bodova na sprintu (Y osa vrh)
      _maxStoryPoints = (burndownData.first['remaining_points'] as num).toDouble();
      if (_maxStoryPoints <= 0) _maxStoryPoints = 10; // Fallback visina ako nema bodova

      // 3. Računamo Idealnu Liniju (od vrha do nule)
      _idealLine = List.generate(_sprintDurationDays + 1, (dan) {
        double preostaloIdeala = _maxStoryPoints - (dan * (_maxStoryPoints / _sprintDurationDays));
        if (preostaloIdeala < 0) preostaloIdeala = 0;
        return FlSpot(dan.toDouble(), double.parse(preostaloIdeala.toStringAsFixed(1)));
      });

      // 4. Mapiramo Stvarnu Liniju iz odgovora baze
      _actualLine = burndownData.map((element) {
        int dan = element['day_number'] as int;
        double preostaliBodovi = (element['remaining_points'] as num).toDouble();
        return FlSpot(dan.toDouble(), preostaliBodovi);
      }).toList();

      setState(() => _isLoading = false);
    } catch (e) {
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Greška: $e'), backgroundColor: Colors.red),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC), // Slate 50 čistija pozadina
      appBar: AppBar(
        title: Column(
          children: [
            const Text('Burndown Chart', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
            Text(widget.sprintName, style: const TextStyle(fontSize: 12, color: Color(0xFF64748B))),
          ],
        ),
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xFF0F172A),
        elevation: 1,
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _ucitajPodatkeIzBaze,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: Color(0xFF6366F1)))
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  _buildLegendCard(),
                  const SizedBox(height: 20),
                  _buildChartContainer(),
                  const SizedBox(height: 20),
                  _buildStatusMessage(),
                ],
              ),
            ),
    );
  }

  Widget _buildLegendCard() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          Row(
            children: [
              Container(width: 16, height: 4, color: const Color(0xFF6366F1)),
              const SizedBox(width: 8),
              const Text('Stvarni napredak', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: Color(0xFF334155))),
            ],
          ),
          Row(
            children: [
              Container(width: 12, height: 2, color: const Color(0xFF94A3B8)),
              const SizedBox(width: 4),
              Container(width: 12, height: 2, color: const Color(0xFF94A3B8)),
              const SizedBox(width: 8),
              const Text('Idealni trend', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: Color(0xFF334155))),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildChartContainer() {
    return Container(
      height: 350,
      padding: const EdgeInsets.only(right: 24, top: 20, bottom: 10, left: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 10, offset: const Offset(0, 4)),
        ],
      ),
      child: LineChart(
        LineChartData(
          gridData: FlGridData(
            show: true,
            drawVerticalLine: true,
            horizontalInterval: _maxStoryPoints / 5 <= 0 ? 1 : _maxStoryPoints / 5,
            verticalInterval: _sprintDurationDays / 5 <= 0 ? 1 : _sprintDurationDays / 5,
            getDrawingHorizontalLine: (v) => FlLine(color: const Color(0xFFE2E8F0), strokeWidth: 1),
            getDrawingVerticalLine: (v) => FlLine(color: const Color(0xFFE2E8F0), strokeWidth: 1),
          ),
          titlesData: FlTitlesData(
            show: true,
            rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 30,
                interval: _sprintDurationDays > 14 ? 3 : 1,
                getTitlesWidget: (value, meta) {
                  if (value > _sprintDurationDays) return const SizedBox();
                  return Padding(
                    padding: const EdgeInsets.only(top: 8.0),
                    child: Text(
                      'D${value.toInt()}',
                      style: const TextStyle(color: Color(0xFF64748B), fontSize: 11, fontWeight: FontWeight.w500),
                    ),
                  );
                },
              ),
            ),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                interval: _maxStoryPoints / 5 <= 0 ? 1 : _maxStoryPoints / 5,
                reservedSize: 38,
                getTitlesWidget: (value, meta) {
                  return Text(
                    '${value.toInt()} SP',
                    style: const TextStyle(color: Color(0xFF64748B), fontSize: 10, fontWeight: FontWeight.w500),
                  );
                },
              ),
            ),
          ),
          borderData: FlBorderData(
            show: true,
            border: Border.all(color: const Color(0xFFCBD5E1), width: 1),
          ),
          minX: 0,
          maxX: _sprintDurationDays.toDouble(),
          minY: 0,
          maxY: _maxStoryPoints,
          lineBarsData: [
            // Idealna iscrtkana linija
            LineChartBarData(
              spots: _idealLine,
              isCurved: false,
              color: const Color(0xFF94A3B8).withOpacity(0.6),
              barWidth: 2,
              dotData: const FlDotData(show: false),
              dashArray: [5, 5],
            ),
            // Stvarna linija
            LineChartBarData(
              spots: _actualLine,
              isCurved: true,
              curveSmoothness: 0.15,
              color: const Color(0xFF6366F1),
              barWidth: 4,
              isStrokeCapRound: true,
              dotData: const FlDotData(show: true),
              belowBarData: BarAreaData(
                show: true,
                color: const Color(0xFF6366F1).withOpacity(0.05),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusMessage() {
    if (_actualLine.isEmpty || _idealLine.isEmpty || _actualLine.length > _idealLine.length) {
      return const SizedBox();
    }

    int zadnjiDanIdx = _actualLine.length - 1;
    double stvarniBodovi = _actualLine[zadnjiDanIdx].y;
    double idealniBodovi = _idealLine[zadnjiDanIdx].y;
    bool timJeBrzi = stvarniBodovi <= idealniBodovi;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: timJeBrzi ? const Color(0xFFDCFCE7) : const Color(0xFFFEF3C7),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(
            timJeBrzi ? Icons.check_circle_outline_rounded : Icons.error_outline_rounded,
            color: timJeBrzi ? const Color(0xFF15803D) : const Color(0xFFB45309),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              timJeBrzi 
                ? 'Sjajno! Tim je ispred idealnog trenda i preostalo je manje zadataka od predviđenog.'
                : 'Uočen je blagi zaostatak. Preostalo je više bodova nego što je idealno planirano za ovaj dan.',
              style: TextStyle(
                fontSize: 13.5, 
                fontWeight: FontWeight.w500, 
                color: timJeBrzi ? const Color(0xFF166534) : const Color(0xFF92400E)
              ),
            ),
          ),
        ],
      ),
    );
  }
}