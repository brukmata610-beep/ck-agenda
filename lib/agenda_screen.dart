import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'core.dart';

// ===========================================================================
// Agenda: dia / semana / mês / histórico
// ===========================================================================
class AgendaScreen extends StatefulWidget {
  const AgendaScreen({super.key});

  @override
  State<AgendaScreen> createState() => _AgendaScreenState();
}

class _AgendaScreenState extends State<AgendaScreen> {
  List<Map<String, dynamic>> _all = [];
  bool _loading = true;
  String? _error;
  int _mode = 0; // 0 dia, 1 semana, 2 mês, 3 histórico
  DateTime _focus = dayOnly(DateTime.now());
  late final LiveTables _live;

  @override
  void initState() {
    super.initState();
    _load();
    _live = LiveTables(['ck_services', 'ck_clients'], _load);
  }

  @override
  void dispose() {
    _live.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final data = await db.from('ck_services').select().order('scheduled_at');
      if (!mounted) return;
      setState(() {
        _all = List<Map<String, dynamic>>.from(data);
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

  List<Map<String, dynamic>> _on(DateTime day) {
    final d = dayOnly(day);
    final list = _all.where((s) {
      final dt = serviceDate(s);
      return dt != null && dayOnly(dt) == d;
    }).toList();
    list.sort((a, b) => serviceDate(a)!.compareTo(serviceDate(b)!));
    return list;
  }

  DateTime get _weekStart =>
      _focus.subtract(Duration(days: _focus.weekday - 1));

  void _shift(int dir) {
    setState(() {
      if (_mode == 0) {
        _focus = _focus.add(Duration(days: dir));
      } else if (_mode == 1) {
        _focus = _focus.add(Duration(days: 7 * dir));
      } else {
        _focus = DateTime(_focus.year, _focus.month + dir, 1);
      }
    });
  }

  String get _label {
    if (_mode == 0) return fmtLong(_focus);
    if (_mode == 1) {
      final end = _weekStart.add(const Duration(days: 6));
      return '${DateFormat('dd MMM', 'pt_BR').format(_weekStart)} - ${DateFormat('dd MMM', 'pt_BR').format(end)}';
    }
    return DateFormat('MMMM yyyy', 'pt_BR').format(_focus);
  }

  Future<void> _new({DateTime? date}) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => ServiceFormScreen(initialDate: date ?? _focus)),
    );
    _load();
  }

  Future<void> _open(Map<String, dynamic> s) async {
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => _ServiceSheet(service: s),
    );
    _load();
  }

  Widget _card(Map<String, dynamic> s, {bool showDate = false}) {
    final dt = serviceDate(s);
    final status = str(s['status']);
    final color = statusColor(status);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AppCard(
        onTap: () => _open(s),
        padding: EdgeInsets.zero,
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                width: 6,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: const BorderRadius.horizontal(left: Radius.circular(16)),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      dt == null ? '--:--' : fmtTime(dt),
                      style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: navy),
                    ),
                    if (showDate && dt != null)
                      Text(DateFormat('dd/MM/yy').format(dt),
                          style: const TextStyle(fontSize: 11, color: Colors.black54)),
                  ],
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(str(s['title']),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
                      const SizedBox(height: 2),
                      Text(str(s['client_name']),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Colors.black54)),
                      if (str(s['address']).isNotEmpty)
                        Text(str(s['address']),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: Colors.black45, fontSize: 12)),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(10),
                child: Align(
                  alignment: Alignment.center,
                  child: StatusChip(status, color),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _dayHeader(DateTime d) => Padding(
        padding: const EdgeInsets.only(top: 6, bottom: 8),
        child: Text(
          fmtLong(d),
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: dayOnly(d) == dayOnly(DateTime.now()) ? orange : navy,
          ),
        ),
      );

  Widget _empty(String text) => EmptyState(
        icon: Icons.event_available,
        title: text,
        subtitle: 'Toque em "Agendar" para cadastrar um compromisso.',
      );

  List<Widget> _body() {
    if (_mode == 0) {
      final list = _on(_focus);
      return list.isEmpty ? [_empty('Nenhum compromisso neste dia')] : list.map(_card).toList();
    }
    if (_mode == 1) {
      final out = <Widget>[];
      for (var i = 0; i < 7; i++) {
        final d = _weekStart.add(Duration(days: i));
        final list = _on(d);
        if (list.isEmpty) continue;
        out.add(_dayHeader(d));
        out.addAll(list.map(_card));
      }
      return out.isEmpty ? [_empty('Nenhum compromisso nesta semana')] : out;
    }
    if (_mode == 2) {
      final list = _on(_focus);
      return [
        _monthGrid(),
        const SizedBox(height: 12),
        _dayHeader(_focus),
        if (list.isEmpty)
          const Padding(
            padding: EdgeInsets.all(16),
            child: Center(child: Text('Nenhum compromisso neste dia.', style: TextStyle(color: Colors.black54))),
          ),
        ...list.map(_card),
      ];
    }
    final sorted = [..._all];
    sorted.sort((a, b) {
      final da = serviceDate(a);
      final dbb = serviceDate(b);
      if (da == null && dbb == null) return 0;
      if (da == null) return 1;
      if (dbb == null) return -1;
      return dbb.compareTo(da);
    });
    return sorted.isEmpty
        ? [_empty('Nenhum compromisso cadastrado')]
        : sorted.map((s) => _card(s, showDate: true)).toList();
  }

  Widget _monthGrid() {
    final first = DateTime(_focus.year, _focus.month, 1);
    final days = DateTime(_focus.year, _focus.month + 1, 0).day;
    final blanks = first.weekday - 1;
    final cells = <Widget>[];
    for (final w in ['S', 'T', 'Q', 'Q', 'S', 'S', 'D']) {
      cells.add(Center(
        child: Text(w, style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.black45)),
      ));
    }
    for (var i = 0; i < blanks; i++) {
      cells.add(const SizedBox.shrink());
    }
    final today = dayOnly(DateTime.now());
    for (var d = 1; d <= days; d++) {
      final date = DateTime(_focus.year, _focus.month, d);
      final selected = date == dayOnly(_focus);
      final has = _on(date).any((s) => str(s['status']) != 'Cancelado');
      cells.add(
        InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () => setState(() => _focus = date),
          child: Container(
            margin: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              color: selected ? navy : null,
              borderRadius: BorderRadius.circular(10),
              border: date == today && !selected ? Border.all(color: orange, width: 2) : null,
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text('$d',
                    style: TextStyle(
                      color: selected ? Colors.white : Colors.black87,
                      fontWeight: FontWeight.w600,
                    )),
                const SizedBox(height: 2),
                Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: has ? (selected ? orange : orange) : Colors.transparent,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }
    return AppCard(
      padding: const EdgeInsets.all(8),
      child: GridView.count(
        crossAxisCount: 7,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        childAspectRatio: 1.05,
        children: cells,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _new,
        icon: const Icon(Icons.add),
        label: const Text('Agendar'),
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
                      SegmentedButton<int>(
                        showSelectedIcon: false,
                        segments: const [
                          ButtonSegment(value: 0, label: Text('Dia')),
                          ButtonSegment(value: 1, label: Text('Semana')),
                          ButtonSegment(value: 2, label: Text('Mês')),
                          ButtonSegment(value: 3, label: Text('Histórico')),
                        ],
                        selected: {_mode},
                        onSelectionChanged: (s) => setState(() {
                          _mode = s.first;
                          if (_mode == 2) _focus = dayOnly(_focus);
                        }),
                      ),
                      const SizedBox(height: 10),
                      if (_mode != 3)
                        Row(
                          children: [
                            IconButton(onPressed: () => _shift(-1), icon: const Icon(Icons.chevron_left)),
                            Expanded(
                              child: Text(
                                _label,
                                textAlign: TextAlign.center,
                                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: navy),
                              ),
                            ),
                            IconButton(onPressed: () => _shift(1), icon: const Icon(Icons.chevron_right)),
                            TextButton(
                              onPressed: () => setState(() => _focus = dayOnly(DateTime.now())),
                              child: const Text('Hoje'),
                            ),
                          ],
                        ),
                      const SizedBox(height: 6),
                      ..._body(),
                    ],
                  ),
                ),
    );
  }
}

// ===========================================================================
// Detalhes rápidos do compromisso: mudar status, editar, excluir
// ===========================================================================
class _ServiceSheet extends StatefulWidget {
  final Map<String, dynamic> service;
  const _ServiceSheet({required this.service});

  @override
  State<_ServiceSheet> createState() => _ServiceSheetState();
}

class _ServiceSheetState extends State<_ServiceSheet> {
  late String _status = str(widget.service['status']);
  bool _busy = false;

  Future<void> _setStatus(String s) async {
    setState(() => _busy = true);
    try {
      await db.from('ck_services').update({'status': s}).eq('id', widget.service['id']);
      if (!mounted) return;
      setState(() {
        _status = s;
        _busy = false;
      });
      showMsg(context, 'Status alterado para "$s".');
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      showMsg(context, friendlyError(e), error: true);
    }
  }

  Future<void> _delete() async {
    final ok = await confirmDelete(context, 'compromisso');
    if (!ok) return;
    try {
      await db.from('ck_services').delete().eq('id', widget.service['id']);
      if (!mounted) return;
      Navigator.pop(context);
      showMsg(context, 'Compromisso excluído.');
    } catch (e) {
      if (mounted) showMsg(context, friendlyError(e), error: true);
    }
  }

  Future<void> _edit() async {
    Navigator.pop(context);
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => ServiceFormScreen(service: widget.service)),
    );
  }

  Widget _line(IconData i, String t) => t.isEmpty
      ? const SizedBox.shrink()
      : Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(i, size: 18, color: orange),
              const SizedBox(width: 10),
              Expanded(child: Text(t)),
            ],
          ),
        );

  @override
  Widget build(BuildContext context) {
    final s = widget.service;
    final dt = serviceDate(s);
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(str(s['title']),
                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: navy)),
            const SizedBox(height: 12),
            _line(Icons.person_outline, str(s['client_name'])),
            _line(Icons.schedule, dt == null ? 'Sem data definida' : fmtDateTime(dt)),
            _line(Icons.location_on_outlined, str(s['address'])),
            _line(Icons.notes, str(s['notes'])),
            const SizedBox(height: 8),
            const Text('Alterar status', style: TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final st in serviceStatuses)
                  ChoiceChip(
                    label: Text(st),
                    selected: _status == st,
                    selectedColor: statusColor(st).withAlpha(60),
                    onSelected: _busy ? null : (_) => _setStatus(st),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _edit,
                    icon: const Icon(Icons.edit),
                    label: const Text('Editar'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(foregroundColor: red),
                    onPressed: _delete,
                    icon: const Icon(Icons.delete_outline),
                    label: const Text('Excluir'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ===========================================================================
// Formulário de compromisso
// ===========================================================================
class ServiceFormScreen extends StatefulWidget {
  final Map<String, dynamic>? service;
  final DateTime? initialDate;
  const ServiceFormScreen({super.key, this.service, this.initialDate});

  @override
  State<ServiceFormScreen> createState() => _ServiceFormScreenState();
}

class _ServiceFormScreenState extends State<ServiceFormScreen> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _title;
  late final TextEditingController _address;
  late final TextEditingController _notes;
  List<Map<String, dynamic>> _clients = [];
  String? _clientId;
  String _legacyClientName = '';
  late DateTime _date;
  late TimeOfDay _time;
  String _status = 'Agendado';
  bool _loading = true;
  bool _saving = false;
  String? _loadError;

  bool get _editing => widget.service != null;

  @override
  void initState() {
    super.initState();
    final s = widget.service;
    _title = TextEditingController(text: str(s?['title']));
    _address = TextEditingController(text: str(s?['address']));
    _notes = TextEditingController(text: str(s?['notes']));
    final dt = s == null ? null : serviceDate(s);
    final base = dt ?? widget.initialDate ?? DateTime.now();
    _date = dayOnly(base);
    _time = dt != null
        ? TimeOfDay(hour: dt.hour, minute: dt.minute)
        : const TimeOfDay(hour: 8, minute: 0);
    _clientId = s?['client_id']?.toString();
    _legacyClientName = _clientId == null ? str(s?['client_name']) : '';
    final st = str(s?['status']);
    if (st.isNotEmpty) _status = st;
    _loadClients();
  }

  @override
  void dispose() {
    _title.dispose();
    _address.dispose();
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

  void _onClient(String? id) {
    setState(() {
      _clientId = id;
      _legacyClientName = '';
    });
    final c = _clients.where((c) => c['id'].toString() == id).toList();
    if (c.isNotEmpty && _address.text.trim().isEmpty) {
      _address.text = str(c.first['address']);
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

  Future<void> _pickTime() async {
    final t = await showTimePicker(context: context, initialTime: _time);
    if (t != null) setState(() => _time = t);
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    if (_clientId == null && _legacyClientName.isEmpty) {
      showMsg(context, 'Selecione o cliente.', error: true);
      return;
    }
    setState(() => _saving = true);
    try {
      String name = _legacyClientName;
      if (_clientId != null) {
        final c = _clients.firstWhere((c) => c['id'].toString() == _clientId);
        name = str(c['name']);
      }
      final when = DateTime(_date.year, _date.month, _date.day, _time.hour, _time.minute);
      final payload = <String, dynamic>{
        'title': _title.text.trim(),
        'client_id': _clientId,
        'client_name': name,
        'scheduled_at': when.toUtc().toIso8601String(),
        'status': _status,
        'address': _address.text.trim().isEmpty ? null : _address.text.trim(),
        'notes': _notes.text.trim().isEmpty ? null : _notes.text.trim(),
      };
      if (_editing) {
        await db.from('ck_services').update(payload).eq('id', widget.service!['id']);
      } else {
        payload['created_by'] = db.auth.currentUser?.id;
        await db.from('ck_services').insert(payload);
      }
      if (!mounted) return;
      showMsg(context, _editing ? 'Compromisso atualizado!' : 'Compromisso agendado!');
      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        showMsg(context, friendlyError(e), error: true);
        setState(() => _saving = false);
      }
    }
  }

  Future<void> _delete() async {
    final ok = await confirmDelete(context, 'compromisso');
    if (!ok) return;
    try {
      await db.from('ck_services').delete().eq('id', widget.service!['id']);
      if (!mounted) return;
      showMsg(context, 'Compromisso excluído.');
      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) showMsg(context, friendlyError(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final statuses = [...serviceStatuses];
    if (!statuses.contains(_status)) statuses.add(_status);
    return Scaffold(
      appBar: AppBar(
        title: Text(_editing ? 'Editar compromisso' : 'Novo compromisso'),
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
                      if (_legacyClientName.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Text(
                            'Cliente atual: $_legacyClientName (não vinculado a um cadastro). Selecione um cliente abaixo para vincular.',
                            style: const TextStyle(color: Colors.black54),
                          ),
                        ),
                      clientDropdown(
                        clients: _clients,
                        value: _clientId,
                        onChanged: _onClient,
                        required: _legacyClientName.isEmpty,
                      ),
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: _title,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: deco('Descrição do serviço *', icon: Icons.build_outlined),
                        validator: (v) => (v ?? '').trim().isEmpty ? 'Informe o serviço' : null,
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(vertical: 16),
                              ),
                              onPressed: _pickDate,
                              icon: const Icon(Icons.calendar_today),
                              label: Text(fmtDate(_date)),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(vertical: 16),
                              ),
                              onPressed: _pickTime,
                              icon: const Icon(Icons.access_time),
                              label: Text(_time.format(context)),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: _address,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: deco('Endereço do atendimento', icon: Icons.location_on_outlined),
                      ),
                      const SizedBox(height: 14),
                      DropdownButtonFormField<String>(
                        value: _status,
                        decoration: deco('Status', icon: Icons.flag_outlined),
                        items: [
                          for (final s in statuses) DropdownMenuItem(value: s, child: Text(s)),
                        ],
                        onChanged: (v) => setState(() => _status = v ?? _status),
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
                          label: Text(_editing ? 'Salvar alterações' : 'Agendar serviço'),
                        ),
                      ),
                    ],
                  ),
                ),
    );
  }
}
