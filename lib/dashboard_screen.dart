import 'package:flutter/material.dart';

import 'agenda_screen.dart';
import 'clients_screen.dart';
import 'core.dart';
import 'quotes_screen.dart';

class DashboardScreen extends StatefulWidget {
  final void Function(int) onGoTo;
  const DashboardScreen({super.key, required this.onGoTo});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  bool _loading = true;
  String? _error;
  String _name = '';
  int _clients = 0;
  int _quotes = 0;
  List<Map<String, dynamic>> _today = [];
  List<Map<String, dynamic>> _upcoming = [];
  int _received = 0;
  int _out = 0;
  int _pending = 0;
  late final LiveTables _live;

  @override
  void initState() {
    super.initState();
    _load();
    _live = LiveTables(['ck_clients', 'ck_services', 'ck_payments', 'ck_quotes'], _load);
  }

  @override
  void dispose() {
    _live.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final uid = db.auth.currentUser?.id;
      final clients = await db.from('ck_clients').select('id');
      final quotes = await db.from('ck_quotes').select('id');
      final services = List<Map<String, dynamic>>.from(await db.from('ck_services').select());
      final payments = List<Map<String, dynamic>>.from(await db.from('ck_payments').select());
      var name = '';
      if (uid != null) {
        final p = await db.from('ck_profiles').select('full_name').eq('id', uid).maybeSingle();
        name = str(p?['full_name']);
      }

      final now = DateTime.now();
      final todayStart = dayOnly(now);
      final tomorrow = todayStart.add(const Duration(days: 1));
      bool active(Map<String, dynamic> s) {
        final st = str(s['status']);
        return st != 'Cancelado';
      }

      final today = services.where((s) {
        final d = serviceDate(s);
        return d != null && !d.isBefore(todayStart) && d.isBefore(tomorrow) && active(s);
      }).toList()
        ..sort((a, b) => serviceDate(a)!.compareTo(serviceDate(b)!));

      final upcoming = services.where((s) {
        final d = serviceDate(s);
        final st = str(s['status']);
        return d != null && d.isAfter(now) && st != 'Cancelado' && st != 'Concluído';
      }).toList()
        ..sort((a, b) => serviceDate(a)!.compareTo(serviceDate(b)!));

      final monthStart = DateTime(now.year, now.month, 1);
      final monthEnd = DateTime(now.year, now.month + 1, 1);
      bool inMonth(Map<String, dynamic> p) {
        final d = payDate(p);
        return !d.isBefore(monthStart) && d.isBefore(monthEnd);
      }

      var received = 0, out = 0, pending = 0;
      for (final p in payments) {
        final c = centsOf(p, 'amount_cents');
        if (isPaid(p) && inMonth(p)) {
          if (isIncome(p)) {
            received += c;
          } else {
            out += c;
          }
        }
        if (!isPaid(p) && isIncome(p)) pending += c;
      }

      if (!mounted) return;
      setState(() {
        _name = name;
        _clients = (clients as List).length;
        _quotes = (quotes as List).length;
        _today = today;
        _upcoming = upcoming.take(5).toList();
        _received = received;
        _out = out;
        _pending = pending;
        _error = null;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = friendlyError(e);
        _loading = false;
      });
    }
  }

  String get _greeting {
    final h = DateTime.now().hour;
    final g = h < 12 ? 'Bom dia' : (h < 18 ? 'Boa tarde' : 'Boa noite');
    final first = _name.trim().split(' ').first;
    return first.isEmpty ? g : '$g, $first!';
  }

  Widget _stat(IconData icon, String label, String value, Color color, {int? goTo}) {
    return AppCard(
      onTap: goTo == null ? null : () => widget.onGoTo(goTo),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 18,
            backgroundColor: color.withAlpha(30),
            child: Icon(icon, size: 20, color: color),
          ),
          const SizedBox(height: 10),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: color),
            ),
          ),
          const SizedBox(height: 2),
          Text(label, style: const TextStyle(color: Colors.black54, fontSize: 13)),
        ],
      ),
    );
  }

  Widget _pair(Widget a, Widget b) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(children: [Expanded(child: a), const SizedBox(width: 10), Expanded(child: b)]),
      );

  Widget _shortcut(IconData icon, String label, VoidCallback onTap) {
    return Expanded(
      child: AppCard(
        onTap: onTap,
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
        child: Column(
          children: [
            CircleAvatar(
              backgroundColor: orange,
              child: Icon(icon, color: Colors.white),
            ),
            const SizedBox(height: 8),
            Text(label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }

  Future<void> _push(Widget w) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => w));
    _load();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return ErrorState(message: _error!, onRetry: () {
        setState(() => _loading = true);
        _load();
      });
    }
    final saldo = _received - _out;
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: navy,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_greeting,
                    style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold)),
                const SizedBox(height: 4),
                Text(fmtLong(DateTime.now()), style: const TextStyle(color: Colors.white70)),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              _shortcut(Icons.person_add, 'Cadastrar\ncliente', () => _push(const ClientFormScreen())),
              const SizedBox(width: 10),
              _shortcut(Icons.event_available, 'Agendar\nserviço', () => _push(const ServiceFormScreen())),
              const SizedBox(width: 10),
              _shortcut(Icons.request_quote, 'Criar\norçamento', () => _push(const QuoteFormScreen())),
            ],
          ),
          const SizedBox(height: 14),
          _pair(
            _stat(Icons.people, 'Clientes cadastrados', '$_clients', navy, goTo: 2),
            _stat(Icons.today, 'Serviços hoje', '${_today.length}', orange, goTo: 1),
          ),
          _pair(
            _stat(Icons.request_quote, 'Orçamentos criados', '$_quotes', navy, goTo: 4),
            _stat(Icons.schedule, 'Total pendente', formatBrl(_pending), orange, goTo: 3),
          ),
          _pair(
            _stat(Icons.arrow_downward, 'Recebido no mês', formatBrl(_received), green, goTo: 3),
            _stat(Icons.arrow_upward, 'Saídas no mês', formatBrl(_out), red, goTo: 3),
          ),
          AppCard(
            onTap: () => widget.onGoTo(3),
            child: Row(
              children: [
                const Icon(Icons.account_balance_wallet, color: navy),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text('Saldo do mês', style: TextStyle(fontWeight: FontWeight.w600)),
                ),
                Text(
                  formatBrl(saldo),
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: saldo < 0 ? red : green,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          const Text('Hoje',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: navy)),
          const SizedBox(height: 8),
          if (_today.isEmpty)
            const Text('Nenhum serviço agendado para hoje.', style: TextStyle(color: Colors.black54)),
          for (final s in _today) _serviceTile(s),
          const SizedBox(height: 16),
          const Text('Próximos compromissos',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: navy)),
          const SizedBox(height: 8),
          if (_upcoming.isEmpty)
            const Text('Nenhum compromisso futuro.', style: TextStyle(color: Colors.black54)),
          for (final s in _upcoming) _serviceTile(s, showDate: true),
          const SizedBox(height: 16),
        ],
      ),
    );
  }

  Widget _serviceTile(Map<String, dynamic> s, {bool showDate = false}) {
    final d = serviceDate(s);
    final st = str(s['status']);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: AppCard(
        onTap: () => widget.onGoTo(1),
        child: Row(
          children: [
            Column(
              children: [
                Text(d == null ? '--:--' : fmtTime(d),
                    style: const TextStyle(fontWeight: FontWeight.bold, color: navy, fontSize: 16)),
                if (showDate && d != null)
                  Text('${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}',
                      style: const TextStyle(fontSize: 12, color: Colors.black54)),
              ],
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(str(s['title']),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                  Text(str(s['client_name']),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.black54, fontSize: 13)),
                ],
              ),
            ),
            StatusChip(st, statusColor(st)),
          ],
        ),
      ),
    );
  }
}
