import 'package:flutter/material.dart';
import 'package:printing/printing.dart';

import 'core.dart';
import 'pdf_service.dart';

export 'pdf_service.dart' show quoteNumberLabel;

// ===========================================================================
// Lista de orçamentos
// ===========================================================================
class QuotesScreen extends StatefulWidget {
  const QuotesScreen({super.key});

  @override
  State<QuotesScreen> createState() => _QuotesScreenState();
}

class _QuotesScreenState extends State<QuotesScreen> {
  List<Map<String, dynamic>> _rows = [];
  bool _loading = true;
  String? _error;
  String _q = '';
  late final LiveTables _live;

  @override
  void initState() {
    super.initState();
    _load();
    _live = LiveTables(['ck_quotes'], _load);
  }

  @override
  void dispose() {
    _live.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final data = await db.from('ck_quotes').select().order('created_at', ascending: false);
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
    return _rows.where((r) {
      return str(r['client_name']).toLowerCase().contains(q) ||
          str(r['description']).toLowerCase().contains(q) ||
          quoteNumberLabel(r).contains(q);
    }).toList();
  }

  Future<void> _new() async {
    final saved = await Navigator.push<Map<String, dynamic>?>(
      context,
      MaterialPageRoute(builder: (_) => const QuoteFormScreen()),
    );
    await _load();
    if (saved != null && mounted) {
      await Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => QuoteDetailScreen(quoteId: saved['id'].toString())),
      );
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final list = _filtered;
    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _new,
        icon: const Icon(Icons.add),
        label: const Text('Novo orçamento'),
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
                        decoration: deco('Pesquisar por cliente ou número', icon: Icons.search),
                        onChanged: (v) => setState(() => _q = v),
                      ),
                      const SizedBox(height: 12),
                      if (list.isEmpty)
                        EmptyState(
                          icon: Icons.request_quote_outlined,
                          title: _rows.isEmpty ? 'Nenhum orçamento criado' : 'Nenhum resultado',
                          subtitle: _rows.isEmpty
                              ? 'Toque em "Novo orçamento" para criar o primeiro.'
                              : 'Tente pesquisar por outro nome ou número.',
                        ),
                      for (final r in list)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: AppCard(
                            onTap: () async {
                              await Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => QuoteDetailScreen(quoteId: r['id'].toString()),
                                ),
                              );
                              _load();
                            },
                            child: Row(
                              children: [
                                CircleAvatar(
                                  backgroundColor: orange.withAlpha(35),
                                  child: const Icon(Icons.picture_as_pdf, color: orange),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Nº ${quoteNumberLabel(r)}  •  ${str(r['client_name'])}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(fontWeight: FontWeight.w600),
                                      ),
                                      Text(
                                        str(r['description']).split('\n').first,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(color: Colors.black54, fontSize: 13),
                                      ),
                                      Text(
                                        parseDate(r['created_at']) == null
                                            ? ''
                                            : fmtDate(parseDate(r['created_at'])!),
                                        style: const TextStyle(color: Colors.black45, fontSize: 12),
                                      ),
                                    ],
                                  ),
                                ),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text(
                                      formatBrl(centsOf(r, 'total_cents')),
                                      style: const TextStyle(fontWeight: FontWeight.bold, color: navy),
                                    ),
                                    if (r['labor_only'] == true)
                                      const StatusChip('Mão de obra', orange),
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
// Detalhes do orçamento (sempre carrega do banco pelo id)
// ===========================================================================
class QuoteDetailScreen extends StatefulWidget {
  final String quoteId;
  const QuoteDetailScreen({super.key, required this.quoteId});

  @override
  State<QuoteDetailScreen> createState() => _QuoteDetailScreenState();
}

class _QuoteDetailScreenState extends State<QuoteDetailScreen> {
  Map<String, dynamic>? _q;
  bool _loading = true;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final q = await db.from('ck_quotes').select().eq('id', widget.quoteId).maybeSingle();
      if (!mounted) return;
      setState(() {
        _q = q;
        _error = q == null ? 'Orçamento não encontrado. Ele pode ter sido excluído.' : null;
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
      MaterialPageRoute(builder: (_) => QuoteFormScreen(quote: _q)),
    );
    _load();
  }

  Future<void> _delete() async {
    final ok = await confirmDelete(context, 'orçamento');
    if (!ok) return;
    try {
      await db.from('ck_quotes').delete().eq('id', widget.quoteId);
      if (!mounted) return;
      showMsg(context, 'Orçamento excluído.');
      Navigator.pop(context);
    } catch (e) {
      if (mounted) showMsg(context, friendlyError(e), error: true);
    }
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() => _busy = true);
    try {
      await action();
    } catch (e) {
      if (mounted) showMsg(context, 'Não foi possível gerar o PDF: ${friendlyError(e)}', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _view() => _run(() async {
        final bytes = await buildQuotePdf(_q!);
        if (!mounted) return;
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => Scaffold(
              appBar: AppBar(title: Text('Orçamento Nº ${quoteNumberLabel(_q!)}')),
              body: PdfPreview(
                build: (_) async => bytes,
                canChangePageFormat: false,
                canChangeOrientation: false,
                canDebug: false,
                pdfFileName: quoteFileName(_q!),
              ),
            ),
          ),
        );
      });

  Future<void> _share() => _run(() async {
        final bytes = await buildQuotePdf(_q!);
        if (!mounted) return;
        await shareQuotePdf(context, _q!, bytes);
      });

  Future<void> _save() => _run(() async {
        final bytes = await buildQuotePdf(_q!);
        await saveQuotePdf(_q!, bytes);
      });

  @override
  Widget build(BuildContext context) {
    final q = _q;
    return Scaffold(
      appBar: AppBar(
        title: Text(q == null ? 'Orçamento' : 'Orçamento Nº ${quoteNumberLabel(q)}'),
        actions: [
          if (q != null) ...[
            IconButton(icon: const Icon(Icons.edit), tooltip: 'Editar', onPressed: _edit),
            IconButton(icon: const Icon(Icons.delete_outline), tooltip: 'Excluir', onPressed: _delete),
          ],
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : q == null
              ? ErrorState(message: _error ?? 'Erro ao abrir o orçamento.', onRetry: () {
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
                          const Text('Cliente', style: TextStyle(color: Colors.black54, fontSize: 12)),
                          Text(
                            str(q['client_name']),
                            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: navy),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: _kv(
                                  'Data',
                                  parseDate(q['created_at']) == null ? '-' : fmtDate(parseDate(q['created_at'])!),
                                ),
                              ),
                              Expanded(child: _kv('Validade', fmtDate(quoteValidUntil(q)))),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    AppCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Serviços', style: TextStyle(fontWeight: FontWeight.bold, color: navy)),
                          const SizedBox(height: 8),
                          for (final l in str(q['description'])
                              .split('\n')
                              .map((e) => e.trim())
                              .where((e) => e.isNotEmpty))
                            Padding(
                              padding: const EdgeInsets.only(bottom: 6),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Icon(Icons.check_circle, size: 18, color: orange),
                                  const SizedBox(width: 8),
                                  Expanded(child: Text(l)),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    AppCard(
                      color: navy,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Valor total', style: TextStyle(color: Colors.white70)),
                          Text(
                            formatBrl(centsOf(q, 'total_cents')),
                            style: const TextStyle(fontSize: 30, fontWeight: FontWeight.bold, color: Colors.white),
                          ),
                          if (q['labor_only'] == true)
                            const Padding(
                              padding: EdgeInsets.only(top: 6),
                              child: Text(
                                'Somente mão de obra',
                                style: TextStyle(color: orange, fontWeight: FontWeight.bold),
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (str(q['notes']).isNotEmpty) ...[
                      const SizedBox(height: 12),
                      AppCard(child: _kv('Observações', str(q['notes']))),
                    ],
                    const SizedBox(height: 20),
                    if (_busy) const LinearProgressIndicator(),
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 50,
                      child: FilledButton.icon(
                        onPressed: _busy ? null : _view,
                        icon: const Icon(Icons.picture_as_pdf),
                        label: const Text('Visualizar PDF'),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _busy ? null : _share,
                            icon: const Icon(Icons.share),
                            label: const Text('Compartilhar'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: FilledButton.icon(
                            style: FilledButton.styleFrom(backgroundColor: green),
                            onPressed: _busy ? null : _share,
                            icon: const Icon(Icons.chat),
                            label: const Text('WhatsApp'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed: _busy ? null : _save,
                      icon: const Icon(Icons.download),
                      label: const Text('Salvar no celular'),
                    ),
                    const Padding(
                      padding: EdgeInsets.only(top: 10),
                      child: Text(
                        'WhatsApp: na tela que abrir, escolha o WhatsApp e o contato. '
                        'Salvar no celular: escolha "Salvar como PDF".',
                        style: TextStyle(color: Colors.black45, fontSize: 12),
                      ),
                    ),
                  ],
                ),
    );
  }

  Widget _kv(String k, String v) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(k, style: const TextStyle(color: Colors.black54, fontSize: 12)),
          Text(v, style: const TextStyle(fontSize: 15)),
        ],
      );
}

// ===========================================================================
// Formulário de orçamento (criar / editar)
// ===========================================================================
class QuoteFormScreen extends StatefulWidget {
  final Map<String, dynamic>? quote;
  const QuoteFormScreen({super.key, this.quote});

  @override
  State<QuoteFormScreen> createState() => _QuoteFormScreenState();
}

class _QuoteFormScreenState extends State<QuoteFormScreen> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _desc;
  late final TextEditingController _total;
  late final TextEditingController _notes;
  List<Map<String, dynamic>> _clients = [];
  String? _clientId;
  String _legacyClientName = '';
  bool _laborOnly = false;
  late DateTime _validUntil;
  bool _loading = true;
  bool _saving = false;
  String? _loadError;

  bool get _editing => widget.quote != null;

  @override
  void initState() {
    super.initState();
    final q = widget.quote;
    _desc = TextEditingController(text: str(q?['description']));
    _total = TextEditingController(
      text: q == null ? '' : centsToInput(centsOf(q, 'total_cents')),
    );
    _notes = TextEditingController(text: str(q?['notes']));
    _clientId = q?['client_id']?.toString();
    _legacyClientName = (q != null && _clientId == null) ? str(q['client_name']) : '';
    _laborOnly = q?['labor_only'] == true;
    _validUntil = dayOnly(q == null ? DateTime.now().add(const Duration(days: 15)) : quoteValidUntil(q));
    _loadClients();
  }

  @override
  void dispose() {
    _desc.dispose();
    _total.dispose();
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

  Future<void> _pickValid() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _validUntil,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      locale: const Locale('pt', 'BR'),
    );
    if (d != null) setState(() => _validUntil = d);
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    if (_clientId == null && _legacyClientName.isEmpty) {
      showMsg(context, 'Selecione o cliente.', error: true);
      return;
    }
    setState(() => _saving = true);
    try {
      var name = _legacyClientName;
      if (_clientId != null) {
        name = str(_clients.firstWhere((c) => c['id'].toString() == _clientId)['name']);
      }
      final payload = <String, dynamic>{
        'client_id': _clientId,
        'client_name': name,
        'description': _desc.text.trim(),
        'total_cents': parseBrlToCents(_total.text)!,
        'labor_only': _laborOnly,
        'notes': _notes.text.trim().isEmpty ? null : _notes.text.trim(),
        'valid_until': isoDate(_validUntil),
      };
      Map<String, dynamic> saved;
      if (_editing) {
        saved = await db
            .from('ck_quotes')
            .update(payload)
            .eq('id', widget.quote!['id'])
            .select()
            .single();
      } else {
        payload['created_by'] = db.auth.currentUser?.id;
        saved = await db.from('ck_quotes').insert(payload).select().single();
      }
      if (!mounted) return;
      showMsg(context, _editing ? 'Orçamento atualizado!' : 'Orçamento salvo!');
      Navigator.pop(context, saved);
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
      appBar: AppBar(title: Text(_editing ? 'Editar orçamento' : 'Novo orçamento')),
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
                        onChanged: (v) => setState(() {
                          _clientId = v;
                          _legacyClientName = '';
                        }),
                        required: _legacyClientName.isEmpty,
                      ),
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: _desc,
                        minLines: 5,
                        maxLines: 12,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: deco(
                          'Serviços (um item por linha) *',
                          hint: 'Troca de tomadas\nInstalação de chuveiro\nRevisão do quadro',
                        ),
                        validator: (v) => (v ?? '').trim().isEmpty ? 'Descreva os serviços' : null,
                      ),
                      const SizedBox(height: 14),
                      MoneyField(controller: _total, label: 'Valor total (R\$)'),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        value: _laborOnly,
                        activeColor: orange,
                        title: const Text('Somente mão de obra'),
                        subtitle: const Text('Materiais não incluídos no valor'),
                        onChanged: (v) => setState(() => _laborOnly = v),
                      ),
                      const SizedBox(height: 6),
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 16)),
                        onPressed: _pickValid,
                        icon: const Icon(Icons.event),
                        label: Text('Válido até ${fmtDate(_validUntil)}'),
                      ),
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: _notes,
                        minLines: 3,
                        maxLines: 6,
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
                          label: Text(_editing ? 'Salvar alterações' : 'Salvar orçamento'),
                        ),
                      ),
                    ],
                  ),
                ),
    );
  }
}
