import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'core.dart';

const paymentMethods = [
  'Dinheiro',
  'Pix',
  'Cartão de débito',
  'Cartão de crédito',
  'Transferência',
  'Boleto',
  'Outro',
];

// ===========================================================================
// Financeiro
// ===========================================================================
class FinanceScreen extends StatefulWidget {
  const FinanceScreen({super.key});

  @override
  State<FinanceScreen> createState() => _FinanceScreenState();
}

class _FinanceScreenState extends State<FinanceScreen> {
  List<Map<String, dynamic>> _all = [];
  List<Map<String, dynamic>> _clients = [];
  bool _loading = true;
  String? _error;
  late DateTimeRange _range;
  String? _clientId;
  int _kind = 0; // 0 todos, 1 entradas, 2 saídas
  late final LiveTables _live;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _range = DateTimeRange(
      start: DateTime(now.year, now.month, 1),
      end: DateTime(now.year, now.month + 1, 0),
    );
    _load();
    _live = LiveTables(['ck_payments', 'ck_clients'], _load);
  }

  @override
  void dispose() {
    _live.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final pays = await db.from('ck_payments').select().order('created_at', ascending: false);
      final clients = await loadClientsLite();
      if (!mounted) return;
      setState(() {
        _all = List<Map<String, dynamic>>.from(pays);
        _clients = clients;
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

  List<Map<String, dynamic>> get _inScope {
    final start = dayOnly(_range.start);
    final end = dayOnly(_range.end);
    return _all.where((p) {
      final d = dayOnly(payDate(p));
      if (d.isBefore(start) || d.isAfter(end)) return false;
      if (_clientId != null && p['client_id']?.toString() != _clientId) return false;
      return true;
    }).toList();
  }

  int _sum(List<Map<String, dynamic>> l, bool Function(Map<String, dynamic>) f) =>
      l.where(f).fold<int>(0, (a, p) => a + centsOf(p, 'amount_cents'));

  String _clientName(Map<String, dynamic> p) {
    final id = p['client_id']?.toString();
    if (id == null) return '';
    final m = _clients.where((c) => c['id'].toString() == id);
    return m.isEmpty ? '' : str(m.first['name']);
  }

  Future<void> _pickRange() async {
    final r = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      initialDateRange: _range,
      locale: const Locale('pt', 'BR'),
    );
    if (r != null) setState(() => _range = r);
  }

  Future<void> _edit([Map<String, dynamic>? p]) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => PaymentFormScreen(payment: p)),
    );
    _load();
  }

  Widget _sumCard(String label, int cents, Color color, IconData icon) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: color),
              const SizedBox(width: 6),
              Expanded(child: Text(label, style: const TextStyle(color: Colors.black54, fontSize: 13))),
            ],
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              formatBrl(cents),
              style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold, color: color),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scope = _inScope;
    final entradas = _sum(scope, (p) => isIncome(p) && isPaid(p));
    final saidas = _sum(scope, (p) => !isIncome(p) && isPaid(p));
    final aReceber = _sum(scope, (p) => isIncome(p) && !isPaid(p));
    final aPagar = _sum(scope, (p) => !isIncome(p) && !isPaid(p));
    final saldo = entradas - saidas;

    final list = scope.where((p) {
      if (_kind == 1) return isIncome(p);
      if (_kind == 2) return !isIncome(p);
      return true;
    }).toList()
      ..sort((a, b) => payDate(b).compareTo(payDate(a)));

    final rangeLabel =
        '${DateFormat('dd/MM/yy').format(_range.start)} a ${DateFormat('dd/MM/yy').format(_range.end)}';

    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _edit(),
        icon: const Icon(Icons.add),
        label: const Text('Lançamento'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? ErrorState(message: _error!, onRetry: () {
                  setState(() => _loading = true);
                  _load();
                })
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: _pickRange,
                              icon: const Icon(Icons.date_range),
                              label: Text(rangeLabel),
                            ),
                          ),
                          const SizedBox(width: 8),
                          IconButton(
                            tooltip: 'Mês atual',
                            icon: const Icon(Icons.today),
                            onPressed: () {
                              final n = DateTime.now();
                              setState(() => _range = DateTimeRange(
                                    start: DateTime(n.year, n.month, 1),
                                    end: DateTime(n.year, n.month + 1, 0),
                                  ));
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      DropdownButtonFormField<String?>(
                        value: _clients.any((c) => c['id'].toString() == _clientId) ? _clientId : null,
                        isExpanded: true,
                        decoration: deco('Filtrar por cliente', icon: Icons.filter_alt_outlined),
                        items: [
                          const DropdownMenuItem<String?>(value: null, child: Text('Todos os clientes')),
                          for (final c in _clients)
                            DropdownMenuItem<String?>(
                              value: c['id'].toString(),
                              child: Text(str(c['name']), overflow: TextOverflow.ellipsis),
                            ),
                        ],
                        onChanged: (v) => setState(() => _clientId = v),
                      ),
                      const SizedBox(height: 14),
                      AppCard(
                        color: navy,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Saldo do período', style: TextStyle(color: Colors.white70)),
                            const SizedBox(height: 4),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                formatBrl(saldo),
                                style: TextStyle(
                                  fontSize: 30,
                                  fontWeight: FontWeight.bold,
                                  color: saldo < 0 ? const Color(0xFFFF8A80) : Colors.white,
                                ),
                              ),
                            ),
                            const Text('Entradas pagas menos saídas pagas',
                                style: TextStyle(color: Colors.white54, fontSize: 12)),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(child: _sumCard('Entradas', entradas, green, Icons.arrow_downward)),
                          const SizedBox(width: 10),
                          Expanded(child: _sumCard('Saídas', saidas, red, Icons.arrow_upward)),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(child: _sumCard('A receber (pendente)', aReceber, orange, Icons.schedule)),
                          const SizedBox(width: 10),
                          Expanded(child: _sumCard('A pagar (pendente)', aPagar, Colors.blueGrey, Icons.schedule)),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Wrap(
                        spacing: 8,
                        children: [
                          for (final e in {0: 'Todos', 1: 'Entradas', 2: 'Saídas'}.entries)
                            ChoiceChip(
                              label: Text(e.value),
                              selected: _kind == e.key,
                              onSelected: (_) => setState(() => _kind = e.key),
                            ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      if (list.isEmpty)
                        const EmptyState(
                          icon: Icons.account_balance_wallet_outlined,
                          title: 'Nenhum lançamento no período',
                          subtitle: 'Toque em "Lançamento" para registrar um recebimento ou pagamento.',
                        ),
                      for (final p in list)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: AppCard(
                            onTap: () => _edit(p),
                            child: Row(
                              children: [
                                CircleAvatar(
                                  backgroundColor: (isIncome(p) ? green : red).withAlpha(30),
                                  child: Icon(
                                    isIncome(p) ? Icons.arrow_downward : Icons.arrow_upward,
                                    color: isIncome(p) ? green : red,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(str(p['description']),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(fontWeight: FontWeight.w600)),
                                      Text(
                                        [
                                          fmtDate(payDate(p)),
                                          if (_clientName(p).isNotEmpty) _clientName(p),
                                          if (str(p['method']).isNotEmpty) str(p['method']),
                                        ].join(' • '),
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(color: Colors.black54, fontSize: 12),
                                      ),
                                    ],
                                  ),
                                ),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text(
                                      '${isIncome(p) ? '+' : '-'} ${formatBrl(centsOf(p, 'amount_cents'))}',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        color: isIncome(p) ? green : red,
                                      ),
                                    ),
                                    if (!isPaid(p)) const StatusChip('Pendente', orange),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
    );
  }
}

// ===========================================================================
// Formulário de lançamento (recebimento / pagamento)
// ===========================================================================
class PaymentFormScreen extends StatefulWidget {
  final Map<String, dynamic>? payment;
  const PaymentFormScreen({super.key, this.payment});

  @override
  State<PaymentFormScreen> createState() => _PaymentFormScreenState();
}

class _PaymentFormScreenState extends State<PaymentFormScreen> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _desc;
  late final TextEditingController _amount;
  late final TextEditingController _notes;
  List<Map<String, dynamic>> _clients = [];
  String? _clientId;
  String _kind = 'entrada';
  String _status = 'pago';
  String? _method;
  late DateTime _date;
  bool _loading = true;
  bool _saving = false;
  String? _loadError;

  bool get _editing => widget.payment != null;

  @override
  void initState() {
    super.initState();
    final p = widget.payment;
    _desc = TextEditingController(text: str(p?['description']));
    _amount = TextEditingController(
      text: p == null ? '' : centsToInput(centsOf(p, 'amount_cents')),
    );
    _notes = TextEditingController(text: str(p?['notes']));
    _clientId = p?['client_id']?.toString();
    _kind = p == null ? 'entrada' : (isIncome(p) ? 'entrada' : 'saida');
    _status = p == null ? 'pago' : (isPaid(p) ? 'pago' : 'pendente');
    final m = str(p?['method']);
    _method = paymentMethods.contains(m) ? m : null;
    _date = dayOnly(p == null ? DateTime.now() : payDate(p));
    _loadClients();
  }

  @override
  void dispose() {
    _desc.dispose();
    _amount.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _loadClients() async {
    try {
      final c = await loadClientsLite();
      if (!mounted) return;
      setState(() {
        _clients = c;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadError = friendlyError(e);
        _loading = false;
      });
    }
  }

  Future<void> _pickDate() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      locale: const Locale('pt', 'BR'),
    );
    if (d != null) setState(() => _date = d);
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      final cents = parseBrlToCents(_amount.text)!;
      final paid = _status == 'pago';
      final payload = <String, dynamic>{
        'description': _desc.text.trim(),
        'amount_cents': cents,
        'kind': _kind,
        'status': _status,
        'paid_at': paid ? isoDate(_date) : null,
        'due_date': paid ? null : isoDate(_date),
        'method': _method,
        'client_id': _clientId,
        'notes': _notes.text.trim().isEmpty ? null : _notes.text.trim(),
      };
      if (_editing) {
        await db.from('ck_payments').update(payload).eq('id', widget.payment!['id']);
      } else {
        payload['created_by'] = db.auth.currentUser?.id;
        await db.from('ck_payments').insert(payload);
      }
      if (!mounted) return;
      showMsg(context, 'Lançamento salvo!');
      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        showMsg(context, friendlyError(e), error: true);
        setState(() => _saving = false);
      }
    }
  }

  Future<void> _delete() async {
    final ok = await confirmDelete(context, 'lançamento');
    if (!ok) return;
    try {
      await db.from('ck_payments').delete().eq('id', widget.payment!['id']);
      if (!mounted) return;
      showMsg(context, 'Lançamento excluído.');
      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) showMsg(context, friendlyError(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_editing ? 'Editar lançamento' : 'Novo lançamento'),
        actions: [
          if (_editing)
            IconButton(icon: const Icon(Icons.delete_outline), tooltip: 'Excluir', onPressed: _delete),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _loadError != null
              ? ErrorState(message: _loadError!, onRetry: () {
                  setState(() {
                    _loading = true;
                    _loadError = null;
                  });
                  _loadClients();
                })
              : Form(
                  key: _form,
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      SegmentedButton<String>(
                        showSelectedIcon: false,
                        segments: const [
                          ButtonSegment(value: 'entrada', label: Text('Recebimento'), icon: Icon(Icons.arrow_downward)),
                          ButtonSegment(value: 'saida', label: Text('Pagamento'), icon: Icon(Icons.arrow_upward)),
                        ],
                        selected: {_kind},
                        onSelectionChanged: (s) => setState(() => _kind = s.first),
                      ),
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: _desc,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: deco('Descrição *', icon: Icons.description_outlined),
                        validator: (v) => (v ?? '').trim().isEmpty ? 'Informe a descrição' : null,
                      ),
                      const SizedBox(height: 14),
                      MoneyField(controller: _amount),
                      const SizedBox(height: 14),
                      SegmentedButton<String>(
                        showSelectedIcon: false,
                        segments: [
                          ButtonSegment(value: 'pago', label: Text(_kind == 'entrada' ? 'Recebido' : 'Pago')),
                          const ButtonSegment(value: 'pendente', label: Text('Pendente')),
                        ],
                        selected: {_status},
                        onSelectionChanged: (s) => setState(() => _status = s.first),
                      ),
                      const SizedBox(height: 14),
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 16)),
                        onPressed: _pickDate,
                        icon: const Icon(Icons.calendar_today),
                        label: Text(
                          '${_status == 'pago' ? 'Data do pagamento' : 'Vencimento'}: ${fmtDate(_date)}',
                        ),
                      ),
                      const SizedBox(height: 14),
                      clientDropdown(
                        clients: _clients,
                        value: _clientId,
                        onChanged: (v) => setState(() => _clientId = v),
                        required: false,
                        label: 'Cliente (opcional)',
                      ),
                      if (_clientId != null)
                        Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton(
                            onPressed: () => setState(() => _clientId = null),
                            child: const Text('Remover cliente'),
                          ),
                        ),
                      const SizedBox(height: 14),
                      DropdownButtonFormField<String>(
                        value: _method,
                        isExpanded: true,
                        decoration: deco('Forma de pagamento', icon: Icons.credit_card),
                        items: [
                          for (final m in paymentMethods) DropdownMenuItem(value: m, child: Text(m)),
                        ],
                        onChanged: (v) => setState(() => _method = v),
                      ),
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: _notes,
                        minLines: 3,
                        maxLines: 5,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: deco('Observações', icon: Icons.notes),
                      ),
                      const SizedBox(height: 24),
                      SizedBox(
                        height: 52,
                        child: FilledButton.icon(
                          onPressed: _saving ? null : _save,
                          icon: _saving
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                )
                              : const Icon(Icons.save),
                          label: const Text('Salvar lançamento'),
                        ),
                      ),
                    ],
                  ),
                ),
    );
  }
}
