import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'agenda_screen.dart';
import 'core.dart';
import 'finance_screen.dart';
import 'quotes_screen.dart';

// ===========================================================================
// Lista de clientes
// ===========================================================================
class ClientsScreen extends StatefulWidget {
  const ClientsScreen({super.key});

  @override
  State<ClientsScreen> createState() => _ClientsScreenState();
}

class _ClientsScreenState extends State<ClientsScreen> {
  List<Map<String, dynamic>> _rows = [];
  bool _loading = true;
  String? _error;
  String _q = '';
  late final LiveTables _live;

  @override
  void initState() {
    super.initState();
    _load();
    _live = LiveTables(['ck_clients'], _load);
  }

  @override
  void dispose() {
    _live.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final data = await db.from('ck_clients').select().order('name');
      if (!mounted) return;
      setState(() {
        _rows = List<Map<String, dynamic>>.from(data);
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

  List<Map<String, dynamic>> get _filtered {
    final q = _q.trim().toLowerCase();
    if (q.isEmpty) return _rows;
    final qd = onlyDigits(q);
    return _rows.where((r) {
      if (str(r['name']).toLowerCase().contains(q)) return true;
      if (qd.isNotEmpty &&
          (onlyDigits(r['phone']?.toString()).contains(qd) ||
              onlyDigits(r['whatsapp']?.toString()).contains(qd))) {
        return true;
      }
      return false;
    }).toList();
  }

  Future<void> _new() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const ClientFormScreen()),
    );
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final list = _filtered;
    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _new,
        icon: const Icon(Icons.person_add),
        label: const Text('Novo cliente'),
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
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
                    children: [
                      TextField(
                        decoration: deco(
                          'Pesquisar por nome ou telefone',
                          icon: Icons.search,
                        ),
                        onChanged: (v) => setState(() => _q = v),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        '${list.length} cliente(s)',
                        style: const TextStyle(color: Colors.black54),
                      ),
                      const SizedBox(height: 8),
                      if (list.isEmpty)
                        EmptyState(
                          icon: Icons.people_outline,
                          title: _rows.isEmpty
                              ? 'Nenhum cliente cadastrado'
                              : 'Nenhum resultado',
                          subtitle: _rows.isEmpty
                              ? 'Toque em "Novo cliente" para cadastrar o primeiro.'
                              : 'Tente pesquisar por outro nome ou telefone.',
                        ),
                      for (final c in list)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: AppCard(
                            onTap: () async {
                              await Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) =>
                                      ClientDetailScreen(clientId: c['id'].toString()),
                                ),
                              );
                              _load();
                            },
                            child: Row(
                              children: [
                                CircleAvatar(
                                  backgroundColor: navy,
                                  child: Text(
                                    str(c['name']).isEmpty
                                        ? '?'
                                        : str(c['name'])[0].toUpperCase(),
                                    style: const TextStyle(color: Colors.white),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        str(c['name']),
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 16,
                                        ),
                                      ),
                                      if (str(c['phone']).isNotEmpty)
                                        Text(
                                          str(c['phone']),
                                          style: const TextStyle(
                                            color: Colors.black54,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                                const Icon(Icons.chevron_right),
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
// Formulário de cliente (cadastrar / editar)
// ===========================================================================
class ClientFormScreen extends StatefulWidget {
  final Map<String, dynamic>? client;
  const ClientFormScreen({super.key, this.client});

  @override
  State<ClientFormScreen> createState() => _ClientFormScreenState();
}

class _ClientFormScreenState extends State<ClientFormScreen> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _phone;
  late final TextEditingController _whats;
  late final TextEditingController _doc;
  late final TextEditingController _address;
  late final TextEditingController _notes;
  bool _saving = false;

  bool get _editing => widget.client != null;

  @override
  void initState() {
    super.initState();
    final c = widget.client;
    _name = TextEditingController(text: str(c?['name']));
    _phone = TextEditingController(text: str(c?['phone']));
    _whats = TextEditingController(text: str(c?['whatsapp']));
    _doc = TextEditingController(text: str(c?['document']));
    _address = TextEditingController(text: str(c?['address']));
    _notes = TextEditingController(text: str(c?['notes']));
  }

  @override
  void dispose() {
    for (final c in [_name, _phone, _whats, _doc, _address, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _nullIfEmpty(String s) => s.trim().isEmpty ? null : s.trim();

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      final editingId = widget.client?['id']?.toString();
      final others = await db
          .from('ck_clients')
          .select('id,name,phone,whatsapp,document');
      final phoneD = onlyDigits(_phone.text);
      final docD = onlyDigits(_doc.text);
      for (final r in List<Map<String, dynamic>>.from(others)) {
        if (r['id'].toString() == editingId) continue;
        if (phoneD.isNotEmpty && onlyDigits(r['phone']?.toString()) == phoneD) {
          throw 'Já existe um cliente com este telefone (${str(r['name'])}).';
        }
        if (docD.isNotEmpty && onlyDigits(r['document']?.toString()) == docD) {
          throw 'Já existe um cliente com este CPF/CNPJ (${str(r['name'])}).';
        }
      }

      final payload = <String, dynamic>{
        'name': _name.text.trim(),
        'phone': _nullIfEmpty(_phone.text),
        'whatsapp': _nullIfEmpty(_whats.text),
        'document': _nullIfEmpty(_doc.text),
        'address': _nullIfEmpty(_address.text),
        'notes': _nullIfEmpty(_notes.text),
      };

      if (_editing) {
        await db.from('ck_clients').update(payload).eq('id', editingId!);
      } else {
        payload['created_by'] = db.auth.currentUser?.id;
        await db.from('ck_clients').insert(payload);
      }
      if (!mounted) return;
      showMsg(context, _editing ? 'Cliente atualizado!' : 'Cliente cadastrado!');
      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        showMsg(context, friendlyError(e), error: true);
        setState(() => _saving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_editing ? 'Editar cliente' : 'Novo cliente')),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              decoration: deco('Nome *', icon: Icons.person_outline),
              validator: (v) => (v ?? '').trim().length < 2
                  ? 'Informe o nome do cliente'
                  : null,
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _phone,
              keyboardType: TextInputType.phone,
              inputFormatters: [PhoneFormatter()],
              decoration: deco('Telefone', icon: Icons.phone_outlined, hint: '(44) 99999-9999'),
              validator: (v) {
                final d = onlyDigits(v);
                if (d.isNotEmpty && d.length < 10) return 'Telefone incompleto';
                return null;
              },
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _whats,
              keyboardType: TextInputType.phone,
              inputFormatters: [PhoneFormatter()],
              decoration: deco('WhatsApp', icon: Icons.chat_outlined, hint: '(44) 99999-9999'),
              validator: (v) {
                final d = onlyDigits(v);
                if (d.isNotEmpty && d.length < 10) return 'WhatsApp incompleto';
                return null;
              },
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _doc,
              keyboardType: TextInputType.number,
              inputFormatters: [DocFormatter()],
              decoration: deco('CPF ou CNPJ (opcional)', icon: Icons.badge_outlined),
              validator: validateDoc,
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _address,
              textCapitalization: TextCapitalization.sentences,
              decoration: deco('Endereço', icon: Icons.location_on_outlined),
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
                label: Text(_editing ? 'Salvar alterações' : 'Cadastrar cliente'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ===========================================================================
// Detalhes do cliente (serviços, orçamentos e pagamentos relacionados)
// ===========================================================================
class ClientDetailScreen extends StatefulWidget {
  final String clientId;
  const ClientDetailScreen({super.key, required this.clientId});

  @override
  State<ClientDetailScreen> createState() => _ClientDetailScreenState();
}

class _ClientDetailScreenState extends State<ClientDetailScreen> {
  Map<String, dynamic>? _client;
  List<Map<String, dynamic>> _services = [];
  List<Map<String, dynamic>> _quotes = [];
  List<Map<String, dynamic>> _payments = [];
  bool _loading = true;
  String? _error;
  late final LiveTables _live;

  @override
  void initState() {
    super.initState();
    _load();
    _live = LiveTables(
      ['ck_clients', 'ck_services', 'ck_quotes', 'ck_payments'],
      _load,
    );
  }

  @override
  void dispose() {
    _live.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final c = await db
          .from('ck_clients')
          .select()
          .eq('id', widget.clientId)
          .maybeSingle();
      if (c == null) {
        if (mounted) Navigator.pop(context);
        return;
      }
      final name = str(c['name']);
      final services = List<Map<String, dynamic>>.from(
        await db.from('ck_services').select().order('scheduled_at', ascending: false),
      );
      final quotes = List<Map<String, dynamic>>.from(
        await db.from('ck_quotes').select().order('created_at', ascending: false),
      );
      final payments = List<Map<String, dynamic>>.from(
        await db.from('ck_payments').select().order('created_at', ascending: false),
      );
      bool mine(Map<String, dynamic> r) =>
          r['client_id']?.toString() == widget.clientId ||
          (r['client_id'] == null && str(r['client_name']) == name);
      if (!mounted) return;
      setState(() {
        _client = c;
        _services = services.where(mine).toList();
        _quotes = quotes.where(mine).toList();
        _payments = payments
            .where((p) => p['client_id']?.toString() == widget.clientId)
            .toList();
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

  Future<void> _edit() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => ClientFormScreen(client: _client)),
    );
    _load();
  }

  Future<void> _delete() async {
    final ok = await confirmDelete(context, 'cliente');
    if (!ok) return;
    try {
      await db.from('ck_clients').delete().eq('id', widget.clientId);
      if (!mounted) return;
      showMsg(context, 'Cliente excluído.');
      Navigator.pop(context);
    } catch (e) {
      if (mounted) showMsg(context, friendlyError(e), error: true);
    }
  }

  Widget _info(IconData icon, String label, String value) {
    if (value.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: orange),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: const TextStyle(fontSize: 12, color: Colors.black54)),
                Text(value, style: const TextStyle(fontSize: 15)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionTitle(String t, int n) => Padding(
        padding: const EdgeInsets.only(top: 20, bottom: 8),
        child: Text(
          '$t ($n)',
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: navy),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final c = _client;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Cliente'),
        actions: [
          if (c != null) ...[
            IconButton(icon: const Icon(Icons.edit), tooltip: 'Editar', onPressed: _edit),
            IconButton(icon: const Icon(Icons.delete_outline), tooltip: 'Excluir', onPressed: _delete),
          ],
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null || c == null
              ? ErrorState(message: _error ?? 'Cliente não encontrado.', onRetry: () {
                  setState(() => _loading = true);
                  _load();
                })
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    AppCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            str(c['name']),
                            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: navy),
                          ),
                          const SizedBox(height: 12),
                          _info(Icons.phone_outlined, 'Telefone', str(c['phone'])),
                          _info(Icons.chat_outlined, 'WhatsApp', str(c['whatsapp'])),
                          _info(Icons.badge_outlined, 'CPF/CNPJ', str(c['document'])),
                          _info(Icons.location_on_outlined, 'Endereço', str(c['address'])),
                          _info(Icons.notes, 'Observações', str(c['notes'])),
                          _info(
                            Icons.event_available_outlined,
                            'Cadastrado em',
                            parseDate(c['created_at']) == null
                                ? ''
                                : fmtDate(parseDate(c['created_at'])!),
                          ),
                          Row(
                            children: [
                              if (str(c['phone']).isNotEmpty)
                                Expanded(
                                  child: OutlinedButton.icon(
                                    onPressed: () => openExternal(
                                      context,
                                      Uri.parse('tel:${onlyDigits(str(c['phone']))}'),
                                    ),
                                    icon: const Icon(Icons.call),
                                    label: const Text('Ligar'),
                                  ),
                                ),
                              if (str(c['phone']).isNotEmpty &&
                                  (str(c['whatsapp']).isNotEmpty || str(c['phone']).isNotEmpty))
                                const SizedBox(width: 10),
                              if (str(c['whatsapp']).isNotEmpty || str(c['phone']).isNotEmpty)
                                Expanded(
                                  child: FilledButton.icon(
                                    style: FilledButton.styleFrom(backgroundColor: green),
                                    onPressed: () => openExternal(
                                      context,
                                      waUri(str(c['whatsapp']).isNotEmpty
                                          ? str(c['whatsapp'])
                                          : str(c['phone'])),
                                    ),
                                    icon: const Icon(Icons.chat),
                                    label: const Text('WhatsApp'),
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    _sectionTitle('Serviços', _services.length),
                    if (_services.isEmpty)
                      const Text('Nenhum serviço agendado ou realizado.', style: TextStyle(color: Colors.black54)),
                    for (final s in _services)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: AppCard(
                          onTap: () async {
                            await Navigator.push(
                              context,
                              MaterialPageRoute(builder: (_) => ServiceFormScreen(service: s)),
                            );
                            _load();
                          },
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(str(s['title']), style: const TextStyle(fontWeight: FontWeight.w600)),
                                    Text(
                                      serviceDate(s) == null ? 'Sem data' : fmtDateTime(serviceDate(s)!),
                                      style: const TextStyle(color: Colors.black54, fontSize: 13),
                                    ),
                                  ],
                                ),
                              ),
                              StatusChip(str(s['status']), statusColor(str(s['status']))),
                            ],
                          ),
                        ),
                      ),
                    _sectionTitle('Orçamentos', _quotes.length),
                    if (_quotes.isEmpty)
                      const Text('Nenhum orçamento para este cliente.', style: TextStyle(color: Colors.black54)),
                    for (final q in _quotes)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: AppCard(
                          onTap: () async {
                            await Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => QuoteDetailScreen(quoteId: q['id'].toString()),
                              ),
                            );
                            _load();
                          },
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('Orçamento Nº ${quoteNumberLabel(q)}',
                                        style: const TextStyle(fontWeight: FontWeight.w600)),
                                    Text(
                                      parseDate(q['created_at']) == null
                                          ? ''
                                          : fmtDate(parseDate(q['created_at'])!),
                                      style: const TextStyle(color: Colors.black54, fontSize: 13),
                                    ),
                                  ],
                                ),
                              ),
                              Text(formatBrl(centsOf(q, 'total_cents')),
                                  style: const TextStyle(fontWeight: FontWeight.bold, color: navy)),
                            ],
                          ),
                        ),
                      ),
                    _sectionTitle('Pagamentos', _payments.length),
                    if (_payments.isEmpty)
                      const Text('Nenhum lançamento financeiro para este cliente.', style: TextStyle(color: Colors.black54)),
                    for (final p in _payments)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: AppCard(
                          onTap: () async {
                            await Navigator.push(
                              context,
                              MaterialPageRoute(builder: (_) => PaymentFormScreen(payment: p)),
                            );
                            _load();
                          },
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(str(p['description']), style: const TextStyle(fontWeight: FontWeight.w600)),
                                    Text(
                                      '${fmtDate(payDate(p))}${isPaid(p) ? '' : ' • Pendente'}',
                                      style: const TextStyle(color: Colors.black54, fontSize: 13),
                                    ),
                                  ],
                                ),
                              ),
                              Text(
                                '${isIncome(p) ? '+' : '-'} ${formatBrl(centsOf(p, 'amount_cents'))}',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: isIncome(p) ? green : red,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    const SizedBox(height: 24),
                  ],
                ),
    );
  }
}
