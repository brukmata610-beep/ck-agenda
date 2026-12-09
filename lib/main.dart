class RecordsPage extends StatefulWidget {
  final String table;
  final String title;
  final List<String> fields;

  const RecordsPage({
    super.key,
    required this.table,
    required this.title,
    required this.fields,
  });

  @override
  State<RecordsPage> createState() => _RecordsPageState();
}

class _RecordsPageState extends State<RecordsPage> {
  List<Map<String, dynamic>> rows = [];
  bool loading = true;
  String? error;

  @override
  void initState() {
    super.initState();
    fetch();
  }

  Future<void> fetch() async {
    if (mounted) {
      setState(() {
        loading = true;
        error = null;
      });
    }

    try {
      final data = await db
          .from(widget.table)
          .select()
          .order('created_at', ascending: false);

      rows = List<Map<String, dynamic>>.from(data);
    } catch (e) {
      error = 'Erro ao carregar: $e';
    }

    if (mounted) setState(() => loading = false);
  }

  String fieldLabel(String f) => {
    'title': 'Serviço',
    'client_name': 'Cliente',
    'scheduled_at': 'Data e hora',
    'status': 'Status',
    'name': 'Nome',
    'phone': 'Telefone',
    'address': 'Endereço',
    'notes': 'Observações',
    'description': 'Descrição dos serviços',
    'total_cents': 'Valor do orçamento',
    'labor_only': 'Somente mão de obra',
  }[f] ?? f;

  String fieldValue(String field, dynamic value) {
    if (value == null || value.toString().isEmpty) return '-';

    if (field == 'total_cents') return formatBrl(value);

    if (field == 'labor_only') {
      return value == true ? 'Sim' : 'Não';
    }

    if (field == 'scheduled_at') {
      final date = DateTime.tryParse(value.toString());
      if (date != null) {
        return '${date.day.toString().padLeft(2, '0')}/'
            '${date.month.toString().padLeft(2, '0')}/'
            '${date.year} ${date.hour.toString().padLeft(2, '0')}:'
            '${date.minute.toString().padLeft(2, '0')}';
      }
    }

    return value.toString();
  }

  Future<void> showDetails(Map<String, dynamic> row) async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            const Icon(Icons.description, color: orange),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                widget.title == 'Orçamentos'
                    ? 'Detalhes do orçamento'
                    : 'Detalhes',
              ),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final field in widget.fields)
                if (row[field] != null) ...[
                  Text(
                    fieldLabel(field),
                    style: const TextStyle(
                      color: Colors.black54,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    fieldValue(field, row[field]),
                    style: TextStyle(
                      fontSize: field == 'total_cents' ? 20 : 15,
                      fontWeight: field == 'total_cents'
                          ? FontWeight.bold
                          : FontWeight.w500,
                      color: field == 'total_cents' ? navy : Colors.black87,
                    ),
                  ),
                  const SizedBox(height: 14),
                ],
              if (row['created_at'] != null) ...[
                const Divider(),
                const Text(
                  'Criado em',
                  style: TextStyle(color: Colors.black54, fontSize: 12),
                ),
                Text(
                  DateTime.tryParse(row['created_at'].toString())
                          ?.toLocal()
                          .toString()
                          .substring(0, 16) ??
                      row['created_at'].toString(),
                ),
              ],
            ],
          ),
        ),
        actions: [
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: navy),
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Fechar'),
          ),
        ],
      ),
    );
  }

  Future<void> add() async {
    final ctrls = {
      for (final f in widget.fields)
        if (f != 'labor_only') f: TextEditingController(),
    };

    bool laborOnly = false;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, refresh) => AlertDialog(
          title: Text('Novo registro · ${widget.title}'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final f in widget.fields.where((f) => f != 'labor_only'))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: TextField(
                      controller: ctrls[f],
                      keyboardType: f == 'total_cents'
                          ? const TextInputType.numberWithOptions(
                              decimal: true,
                            )
                          : TextInputType.text,
                      maxLines: f == 'description' || f == 'notes' ? 4 : 1,
                      decoration: InputDecoration(
                        labelText: f == 'total_cents'
                            ? 'Valor do orçamento (R\$)'
                            : fieldLabel(f),
                        hintText: f == 'total_cents'
                            ? 'Ex.: 1.500,00'
                            : null,
                        prefixIcon: f == 'total_cents'
                            ? const Icon(Icons.attach_money)
                            : null,
                        border: const OutlineInputBorder(),
                      ),
                    ),
                  ),
                if (widget.fields.contains('labor_only'))
                  CheckboxListTile(
                    value: laborOnly,
                    onChanged: (v) => refresh(() {
                      laborOnly = v ?? false;
                    }),
                    title: const Text('Somente mão de obra'),
                    contentPadding: EdgeInsets.zero,
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: navy),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Salvar'),
            ),
          ],
        ),
      ),
    );

    if (ok != true) {
      for (final controller in ctrls.values) {
        controller.dispose();
      }
      return;
    }

    try {
      final payload = <String, dynamic>{};

      for (final f in widget.fields) {
        if (f == 'labor_only') {
          payload[f] = laborOnly;
          continue;
        }

        final value = ctrls[f]!.text.trim();

        if (value.isEmpty) continue;

        if (f == 'total_cents') {
          final cents = parseBrlToCents(value);

          if (cents == null) {
            throw Exception(
              'Digite um valor válido em reais. Ex.: 1.500,00',
            );
          }

          payload[f] = cents;
        } else if (f == 'scheduled_at') {
          payload[f] = DateTime.tryParse(value)?.toIso8601String() ??
              DateTime.now().toIso8601String();
        } else {
          payload[f] = value;
        }
      }

      if (widget.table == 'ck_quotes' &&
          (payload['total_cents'] == null ||
              payload['client_name'] == null ||
              payload['description'] == null)) {
        throw Exception(
          'Preencha cliente, descrição e valor do orçamento.',
        );
      }

      await db.from(widget.table).insert(payload);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Registro salvo com sucesso!'),
          ),
        );
      }

      await fetch();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Não foi possível salvar: ${e.toString().replaceFirst('Exception: ', '')}',
            ),
          ),
        );
      }
    } finally {
      for (final controller in ctrls.values) {
        controller.dispose();
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: loading
        ? const Center(child: CircularProgressIndicator())
        : error != null
            ? Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.error_outline,
                      color: Colors.red,
                      size: 40,
                    ),
                    const SizedBox(height: 8),
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(
                        error!,
                        textAlign: TextAlign.center,
                      ),
                    ),
                    FilledButton(
                      onPressed: fetch,
                      child: const Text('Tentar novamente'),
                    ),
                  ],
                ),
              )
            : RefreshIndicator(
                onRefresh: fetch,
                child: ListView(
                  padding: const EdgeInsets.all(12),
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            widget.title,
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                              color: navy,
                            ),
                          ),
                        ),
                        IconButton(
                          onPressed: add,
                          icon: const Icon(
                            Icons.add_circle,
                            color: orange,
                            size: 30,
                          ),
                        ),
                      ],
                    ),
                    if (rows.isEmpty)
                      const Padding(
                        padding: EdgeInsets.all(24),
                        child: Text(
                          'Nenhum registro cadastrado. Toque em + para adicionar.',
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ...rows.map(
                      (r) => Card(
                        margin: const EdgeInsets.only(bottom: 10),
                        child: ListTile(
                          onTap: () => showDetails(r),
                          leading: CircleAvatar(
                            backgroundColor: orange.withOpacity(0.15),
                            child: Icon(
                              widget.table == 'ck_clients'
                                  ? Icons.person
                                  : widget.table == 'ck_quotes'
                                      ? Icons.picture_as_pdf
                                      : Icons.event,
                              color: orange,
                            ),
                          ),
                          title: Text(
                            (r['title'] ??
                                    r['name'] ??
                                    r['client_name'] ??
                                    r['description'] ??
                                    'Registro')
                                .toString(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: Text(
                            widget.fields
                                .where((f) => r[f] != null)
                                .map(
                                  (f) =>
                                      '${fieldLabel(f)}: ${fieldValue(f, r[f])}',
                                )
                                .join('\n'),
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                          ),
                          trailing: const Icon(Icons.chevron_right),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
    floatingActionButton: FloatingActionButton(
      backgroundColor: orange,
      foregroundColor: Colors.white,
      onPressed: add,
      child: const Icon(Icons.add),
    ),
  );
}

class FinancePage extends StatefulWidget {
  const FinancePage({super.key});

  @override
  State<FinancePage> createState() => _FinancePageState();
}

class _FinancePageState extends State<FinancePage> {
  List<Map<String, dynamic>> payments = [];
  bool loading = true;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final data = await db
          .from('ck_payments')
          .select()
          .order('created_at', ascending: false);

      if (mounted) {
        setState(() {
          payments = List<Map<String, dynamic>>.from(data);
          loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final total = payments.fold<int>(
      0,
      (sum, p) => sum + ((p['amount_cents'] ?? 0) as num).round(),
    );

    return RefreshIndicator(
      onRefresh: load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'Financeiro',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
            ),
          ),
          Card(
            child: ListTile(
              title: const Text('Total registrado'),
              subtitle: Text(formatBrl(total)),
            ),
          ),
          const Text(
            'Lançamentos',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          if (loading)
            const Center(child: CircularProgressIndicator()),
          ...payments.map(
            (p) => Card(
              child: ListTile(
                title: Text(
                  p['description']?.toString() ?? 'Pagamento',
                ),
                subtitle: Text(p['paid_at']?.toString() ?? ''),
                trailing: Text(
                  formatBrl(p['amount_cents'] ?? 0),
                ),
              ),
            ),
          ),
          if (!loading && payments.isEmpty)
            const Text('Nenhum pagamento cadastrado.'),
        ],
      ),
    );
  }
}
